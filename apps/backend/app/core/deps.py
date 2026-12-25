"""Shared FastAPI dependencies: settings, DB session, current user, app mode."""

from __future__ import annotations

import uuid
from dataclasses import dataclass
from typing import Annotated

from fastapi import Depends, Header, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import AppMode, Settings, get_settings
from app.core.errors import Forbidden, ModeDisabled, Unauthorized, ValidationFailed
from app.core.modes import is_mode_available
from app.core.security import decode_access_token
from app.db.models import AuthSession, User, UserRole, UserStatus
from app.db.session import get_db
from app.db.types import utcnow

SettingsDep = Annotated[Settings, Depends(get_settings)]
DbDep = Annotated[AsyncSession, Depends(get_db)]

_bearer = HTTPBearer(auto_error=False, description="Access token from /v1/auth/login or /v1/auth/refresh")


@dataclass(frozen=True, slots=True)
class CurrentUser:
    user: User
    session_id: uuid.UUID

    @property
    def id(self) -> uuid.UUID:
        return self.user.id

    @property
    def is_admin(self) -> bool:
        return self.user.role == UserRole.ADMIN


async def current_user(
    request: Request,
    db: DbDep,
    settings: SettingsDep,
    credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
) -> CurrentUser:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise Unauthorized()
    claims = decode_access_token(settings, credentials.credentials)
    row = (
        await db.execute(
            select(User, AuthSession)
            .join(AuthSession, AuthSession.user_id == User.id)
            .where(User.id == claims.user_id, AuthSession.id == claims.session_id)
        )
    ).first()
    if row is None:
        raise Unauthorized("Session not found")
    user, session = row
    # Revoking a session (logout, password change, reuse detection) invalidates its access tokens immediately.
    if session.revoked_at is not None or session.expires_at <= utcnow():
        raise Unauthorized("Session revoked")
    if user.status != UserStatus.ACTIVE:
        raise Unauthorized("Account disabled")
    request.state.user_id = str(user.id)
    return CurrentUser(user=user, session_id=session.id)


UserDep = Annotated[CurrentUser, Depends(current_user)]


async def admin_user(user: UserDep) -> CurrentUser:
    if not user.is_admin:
        raise Forbidden("Administrator role required")
    return user


AdminDep = Annotated[CurrentUser, Depends(admin_user)]


async def app_mode(
    settings: SettingsDep,
    x_app_mode: Annotated[str | None, Header(alias="X-App-Mode", description="DEMO | TESTNET | PRODUCTION")] = None,
) -> AppMode:
    """Every financial request declares its environment. Defaults to TESTNET; PRODUCTION is refused while blocked."""
    raw = (x_app_mode or AppMode.TESTNET.value).strip().upper()
    try:
        mode = AppMode(raw)
    except ValueError as exc:
        raise ValidationFailed("Unknown X-App-Mode", details={"allowed": [m.value for m in AppMode]}) from exc
    if not is_mode_available(mode, settings):
        raise ModeDisabled(details={"mode": mode.value})
    return mode


ModeDep = Annotated[AppMode, Depends(app_mode)]


def idempotency_key(
    key: Annotated[
        str | None, Header(alias="Idempotency-Key", description="UUID; required for money-related POSTs")
    ] = None,
) -> str:
    if not key:
        raise ValidationFailed("Idempotency-Key header is required", code="IDEMPOTENCY_KEY_REQUIRED")
    key = key.strip()
    if not (8 <= len(key) <= 64) or not all(c.isalnum() or c in "-_" for c in key):
        raise ValidationFailed("Idempotency-Key must be 8-64 characters [A-Za-z0-9-_]", code="IDEMPOTENCY_KEY_INVALID")
    return key


IdempotencyKeyDep = Annotated[str, Depends(idempotency_key)]
