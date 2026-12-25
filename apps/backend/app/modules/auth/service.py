"""Account registration, login, refresh-token rotation and session management."""

from __future__ import annotations

import uuid
from datetime import timedelta

from fastapi import Request
from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import Settings
from app.core.errors import Conflict, NotFound, Unauthorized
from app.core.rate_limit import clear_attempts, client_ip, register_login_attempt
from app.core.security import (
    create_access_token,
    hash_password_async,
    hash_token,
    new_opaque_token,
    password_needs_rehash,
    verify_password_async,
)
from app.db.models import AuthSession, Device, NotificationPreference, UsedRefreshToken, User, UserStatus
from app.db.types import utcnow
from app.modules.audit.service import audit
from app.modules.auth.schemas import DeviceInfo, LoginRequest, RegisterRequest, SessionOut, TokenPair, UserOut
from app.modules.notifications.service import notify


async def _issue_session(
    db: AsyncSession, settings: Settings, user: User, device_info: DeviceInfo | None, request: Request
) -> TokenPair:
    device: Device | None = None
    if device_info is not None:
        device = Device(
            user_id=user.id, platform=device_info.platform, name=device_info.name, app_version=device_info.app_version
        )
        db.add(device)
        await db.flush()
    refresh = new_opaque_token("mvx_rt_")
    now = utcnow()
    session = AuthSession(
        user_id=user.id,
        device_id=device.id if device else None,
        refresh_token_hash=hash_token(refresh),
        expires_at=now + timedelta(days=settings.refresh_token_ttl_days),
        last_used_at=now,
        ip=client_ip(request, settings),
        user_agent=(request.headers.get("user-agent") or "")[:256] or None,
    )
    db.add(session)
    await db.flush()
    access, access_exp = create_access_token(settings, user.id, session.id, user.role)
    return TokenPair(
        access_token=access,
        access_token_expires_at=access_exp,
        refresh_token=refresh,
        refresh_token_expires_at=session.expires_at,
        session_id=session.id,
        user=UserOut.model_validate(user),
    )


async def register(db: AsyncSession, settings: Settings, body: RegisterRequest, request: Request) -> TokenPair:
    email = body.email.lower()
    if await db.scalar(select(User.id).where(User.email == email)):
        raise Conflict("An account with this e-mail already exists", code="EMAIL_TAKEN")
    user = User(email=email, password_hash=await hash_password_async(body.password), display_name=body.display_name)
    db.add(user)
    try:
        await db.flush()
    except IntegrityError as exc:
        await db.rollback()
        raise Conflict("An account with this e-mail already exists", code="EMAIL_TAKEN") from exc
    db.add(NotificationPreference(user_id=user.id))
    tokens = await _issue_session(db, settings, user, body.device, request)
    audit(db, "auth.register", request=request, actor_id=user.id, target_type="user", target_id=user.id)
    await db.commit()
    return tokens


async def login(db: AsyncSession, settings: Settings, body: LoginRequest, request: Request) -> TokenPair:
    email = body.email.lower()
    attempts = await register_login_attempt(settings, email, client_ip(request, settings))
    user = await db.scalar(select(User).where(User.email == email))
    valid = await verify_password_async(body.password, user.password_hash if user else None)
    if not user or not valid or user.status != UserStatus.ACTIVE:
        audit(
            db,
            "auth.login",
            request=request,
            actor_type="anonymous",
            actor_id=user.id if user else None,
            outcome="failure",
            details={"reason": "invalid_credentials" if not valid else "inactive"},
        )
        await db.commit()
        raise Unauthorized("E-mail or password is incorrect", code="INVALID_CREDENTIALS")
    if password_needs_rehash(user.password_hash):
        user.password_hash = await hash_password_async(body.password)
    await clear_attempts(attempts)
    user.last_login_at = utcnow()
    tokens = await _issue_session(db, settings, user, body.device, request)
    audit(db, "auth.login", request=request, actor_id=user.id, target_type="session", target_id=tokens.session_id)
    await notify(
        db,
        user.id,
        kind="security.login",
        title="New sign-in",
        body=f"Signed in on {body.device.platform if body.device else 'an unknown device'}.",
        dedupe_key=f"login:{tokens.session_id}",
    )
    await db.commit()
    return tokens


async def refresh(db: AsyncSession, settings: Settings, refresh_token: str, request: Request) -> TokenPair:
    token_hash = hash_token(refresh_token)
    # The row stays locked until commit: of two simultaneous refreshes with one token only the first finds it here.
    session = await db.scalar(
        select(AuthSession).where(AuthSession.refresh_token_hash == token_hash).with_for_update(of=AuthSession)
    )
    now = utcnow()
    if session is None:
        used = await db.get(UsedRefreshToken, token_hash)
        session = await db.get(AuthSession, used.session_id, with_for_update={"of": AuthSession}) if used else None
        if used is None or session is None:
            raise Unauthorized("Refresh token is invalid", code="INVALID_REFRESH_TOKEN")
        if now - used.created_at < timedelta(seconds=settings.refresh_retry_seconds):
            # The answer was probably lost on the way. The token it carried is retired, so if this is a thief, the
            # owner's next refresh is a reuse and ends the session.
            return await _rotate(db, settings, session)
        # A token that had already been exchanged came back: someone holds a copy. Kill the session.
        if session.revoked_at is None:
            session.revoked_at = now
            session.revoke_reason = "refresh_reuse"
        audit(
            db,
            "auth.refresh_reuse_detected",
            request=request,
            actor_id=session.user_id,
            outcome="failure",
            target_type="session",
            target_id=session.id,
        )
        await notify(
            db,
            session.user_id,
            kind="security.session_revoked",
            title="Session revoked",
            body="A refresh token was reused. The session was signed out for safety.",
            dedupe_key=f"reuse:{session.id}",
        )
        await db.commit()
        raise Unauthorized("Refresh token was already used", code="REFRESH_TOKEN_REUSED")
    return await _rotate(db, settings, session)


async def _rotate(db: AsyncSession, settings: Settings, session: AuthSession) -> TokenPair:
    now = utcnow()
    if session.revoked_at is not None or session.expires_at <= now:
        raise Unauthorized("Session expired", code="SESSION_EXPIRED")
    user = await db.get(User, session.user_id)
    if user is None or user.status != UserStatus.ACTIVE:
        raise Unauthorized("Account disabled")

    new_refresh = new_opaque_token("mvx_rt_")
    db.add(UsedRefreshToken(token_hash=session.refresh_token_hash, session_id=session.id))
    session.refresh_token_hash = hash_token(new_refresh)
    session.last_used_at = now
    access, access_exp = create_access_token(settings, user.id, session.id, user.role)
    await db.commit()
    return TokenPair(
        access_token=access,
        access_token_expires_at=access_exp,
        refresh_token=new_refresh,
        refresh_token_expires_at=session.expires_at,
        session_id=session.id,
        user=UserOut.model_validate(user),
    )


async def revoke_session(
    db: AsyncSession, user_id: uuid.UUID, session_id: uuid.UUID, reason: str, request: Request
) -> None:
    session = await db.scalar(select(AuthSession).where(AuthSession.id == session_id, AuthSession.user_id == user_id))
    if session is None:
        raise NotFound("Session not found")
    if session.revoked_at is None:
        session.revoked_at = utcnow()
        session.revoke_reason = reason
        if session.device is not None:
            session.device.push_token = None  # a signed-out phone must not receive this account's notifications
    audit(
        db,
        "auth.session_revoked",
        request=request,
        actor_id=user_id,
        target_type="session",
        target_id=session_id,
        details={"reason": reason},
    )
    await db.commit()


async def revoke_all_sessions(
    db: AsyncSession, user_id: uuid.UUID, reason: str, *, except_session: uuid.UUID | None = None
) -> None:
    stmt = (
        update(AuthSession)
        .where(AuthSession.user_id == user_id, AuthSession.revoked_at.is_(None))
        .values(revoked_at=utcnow(), revoke_reason=reason)
    )
    if except_session is not None:
        stmt = stmt.where(AuthSession.id != except_session)
    await db.execute(stmt)


async def list_sessions(db: AsyncSession, user_id: uuid.UUID, current: uuid.UUID) -> list[SessionOut]:
    now = utcnow()
    rows = (
        await db.scalars(
            select(AuthSession)
            .where(AuthSession.user_id == user_id, AuthSession.revoked_at.is_(None), AuthSession.expires_at > now)
            .order_by(AuthSession.created_at.desc())
        )
    ).all()
    return [
        SessionOut(
            id=s.id,
            platform=s.device.platform if s.device else None,
            device_name=s.device.name if s.device else None,
            created_at=s.created_at,
            last_used_at=s.last_used_at,
            expires_at=s.expires_at,
            current=s.id == current,
        )
        for s in rows
    ]
