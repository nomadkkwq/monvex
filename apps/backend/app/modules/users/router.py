"""Profile and account security (``/me``)."""

from __future__ import annotations

from datetime import datetime
from typing import Literal

from fastapi import APIRouter, Depends, Query, Request, Response, status
from pydantic import BaseModel, ConfigDict, Field, ValidationError, field_validator
from sqlalchemy import select, update

from app.core.deps import DbDep, UserDep
from app.core.errors import Unauthorized, ValidationFailed
from app.core.rate_limit import rate_limit
from app.core.security import hash_password_async, verify_password_async
from app.db.models import AuditEvent, Device, UserStatus
from app.db.types import utcnow
from app.domain.catalog import SUPPORTED_FIATS
from app.modules.audit.service import audit
from app.modules.auth.schemas import RegisterRequest, UserOut
from app.modules.auth.service import revoke_all_sessions
from app.modules.notifications.service import notify

router = APIRouter(prefix="/me", tags=["profile"])

Locale = Literal["en", "ru", "zh", "ar"]
Fiat = Literal["USD", "EUR", "AED", "CNY", "KZT"]
assert set(Fiat.__args__) == set(SUPPORTED_FIATS)  # type: ignore[attr-defined]  # keep in sync with the catalogue


class ProfilePatch(BaseModel):
    model_config = ConfigDict(extra="forbid")

    display_name: str | None = Field(default=None, max_length=80)
    locale: Locale | None = None
    fiat_currency: Fiat | None = None

    @field_validator("locale", "fiat_currency")
    @classmethod
    def _not_null(cls, value: str | None) -> str:
        if value is None:  # leaving the field out keeps the current value; null would clear a required column
            raise ValueError("must not be null")
        return value


class PasswordChange(BaseModel):
    model_config = ConfigDict(extra="forbid")

    current_password: str = Field(min_length=1, max_length=128)
    new_password: str = Field(min_length=10, max_length=128)


class AccountDeletion(BaseModel):
    model_config = ConfigDict(extra="forbid")

    password: str = Field(min_length=1, max_length=128)
    confirm: Literal["DELETE"]


class SecurityEventOut(BaseModel):
    action: str
    outcome: str
    created_at: datetime
    ip: str | None
    user_agent: str | None


@router.get("", response_model=UserOut)
async def get_me(user: UserDep) -> UserOut:
    return UserOut.model_validate(user.user)


@router.patch("", response_model=UserOut)
async def patch_me(body: ProfilePatch, user: UserDep, request: Request, db: DbDep) -> UserOut:
    changes = body.model_dump(exclude_unset=True)
    for field, value in changes.items():
        setattr(user.user, field, value)
    audit(
        db,
        "profile.updated",
        request=request,
        actor_id=user.id,
        target_type="user",
        target_id=user.id,
        details={"fields": sorted(changes)},
    )
    await db.commit()
    return UserOut.model_validate(user.user)


@router.post("/password", status_code=status.HTTP_204_NO_CONTENT, dependencies=[Depends(rate_limit("me.password", 5))])
async def change_password(body: PasswordChange, user: UserDep, request: Request, db: DbDep) -> Response:
    if not await verify_password_async(body.current_password, user.user.password_hash):
        audit(db, "auth.password_change", request=request, actor_id=user.id, outcome="failure")
        await db.commit()
        raise Unauthorized("Current password is incorrect", code="INVALID_CREDENTIALS")
    try:  # same strength rules as registration
        RegisterRequest.model_validate({"email": "check@example.com", "password": body.new_password})
    except ValidationError as exc:
        raise ValidationFailed("New password is too weak", code="WEAK_PASSWORD") from exc
    user.user.password_hash = await hash_password_async(body.new_password)
    await revoke_all_sessions(db, user.id, "password_changed", except_session=user.session_id)
    audit(db, "auth.password_change", request=request, actor_id=user.id)
    await notify(
        db,
        user.id,
        kind="security.password_changed",
        title="Password changed",
        body="Your password was changed. Other sessions were signed out.",
    )
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.delete("", status_code=status.HTTP_204_NO_CONTENT, dependencies=[Depends(rate_limit("me.delete", 5))])
async def delete_me(body: AccountDeletion, user: UserDep, request: Request, db: DbDep) -> Response:
    """Deletes the MONVEX account (soft delete + e-mail anonymisation). Wallets on devices are not affected:
    the recovery phrase never left the device."""
    if not await verify_password_async(body.password, user.user.password_hash):
        audit(db, "auth.account_deletion", request=request, actor_id=user.id, outcome="failure")
        await db.commit()
        raise Unauthorized("Password is incorrect", code="INVALID_CREDENTIALS")
    user.user.status = UserStatus.DELETED
    user.user.deleted_at = utcnow()
    user.user.email = f"deleted+{user.id.hex}@invalid.monvex"
    user.user.display_name = None
    await revoke_all_sessions(db, user.id, "account_deleted")
    await db.execute(update(Device).where(Device.user_id == user.id).values(push_token=None))
    audit(db, "account.deleted", request=request, actor_id=user.id, target_type="user", target_id=user.id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/security-events", response_model=list[SecurityEventOut])
async def security_events(
    user: UserDep, db: DbDep, limit: int = Query(default=50, ge=1, le=200)
) -> list[SecurityEventOut]:
    rows = (
        await db.scalars(
            select(AuditEvent)
            .where(AuditEvent.actor_id == str(user.id), AuditEvent.action.like("auth.%"))
            .order_by(AuditEvent.created_at.desc())
            .limit(limit)
        )
    ).all()
    return [
        SecurityEventOut(action=e.action, outcome=e.outcome, created_at=e.created_at, ip=e.ip, user_agent=e.user_agent)
        for e in rows
    ]
