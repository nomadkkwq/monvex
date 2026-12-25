"""Administration. Every endpoint requires the ``admin`` role; every change is audited."""

from __future__ import annotations

import uuid
from datetime import datetime
from typing import Any, Literal

from fastapi import APIRouter, Query, Request
from pydantic import BaseModel, ConfigDict
from sqlalchemy import func, select

from app.core.deps import AdminDep, DbDep
from app.core.errors import Conflict, NotFound
from app.core.pagination import Page, apply_cursor, clamp_limit, encode_cursor
from app.db.models import AuditEvent, PaymentRequest, TransactionRecord, User, UserStatus
from app.modules.audit.service import audit
from app.modules.auth.schemas import UserOut
from app.modules.auth.service import revoke_all_sessions

router = APIRouter(prefix="/admin", tags=["administration"])


class AdminUserOut(UserOut):
    status: str
    last_login_at: datetime | None


class UserStatusPatch(BaseModel):
    model_config = ConfigDict(extra="forbid")

    status: Literal["active", "disabled"]


class AuditEventOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    created_at: datetime
    actor_type: str
    actor_id: str | None
    action: str
    outcome: str
    target_type: str | None
    target_id: str | None
    request_id: str | None
    ip: str | None
    details: dict[str, Any] | None


class StatsOut(BaseModel):
    users: int
    transactions_by_status: dict[str, int]
    payment_requests_by_status: dict[str, int]


@router.get("/users", response_model=Page[AdminUserOut])
async def list_users(
    admin: AdminDep,
    db: DbDep,
    cursor: str | None = None,
    limit: int | None = Query(default=None, ge=1, le=100),
    email: str | None = None,
) -> Page[AdminUserOut]:
    size = clamp_limit(limit)
    query = select(User)
    if email:
        query = query.where(User.email.contains(email.lower(), autoescape=True))
    rows = list((await db.scalars(apply_cursor(query, User.created_at, User.id, cursor, size))).all())
    next_cursor = encode_cursor(rows[size - 1].created_at, rows[size - 1].id) if len(rows) > size else None
    return Page(
        items=[AdminUserOut.model_validate(u, from_attributes=True) for u in rows[:size]], next_cursor=next_cursor
    )


@router.patch("/users/{user_id}", response_model=AdminUserOut)
async def set_user_status(
    user_id: uuid.UUID, body: UserStatusPatch, admin: AdminDep, request: Request, db: DbDep
) -> AdminUserOut:
    user = await db.get(User, user_id)
    if user is None or user.status == UserStatus.DELETED:
        raise NotFound("User not found")
    if user.id == admin.id:
        raise Conflict("Administrators cannot change their own status", code="SELF_CHANGE")
    previous = user.status
    user.status = body.status
    if body.status == UserStatus.DISABLED.value:
        await revoke_all_sessions(db, user.id, "disabled_by_admin")
    audit(
        db,
        "admin.user_status",
        request=request,
        actor_type="admin",
        actor_id=admin.id,
        target_type="user",
        target_id=user.id,
        details={"from": previous, "to": body.status},
    )
    await db.commit()
    return AdminUserOut.model_validate(user, from_attributes=True)


@router.get("/audit-events", response_model=Page[AuditEventOut])
async def audit_events(
    admin: AdminDep,
    db: DbDep,
    cursor: str | None = None,
    limit: int | None = Query(default=None, ge=1, le=100),
    action: str | None = None,
    actor_id: str | None = None,
) -> Page[AuditEventOut]:
    size = clamp_limit(limit)
    query = select(AuditEvent)
    if action:
        query = query.where(AuditEvent.action == action)
    if actor_id:
        query = query.where(AuditEvent.actor_id == actor_id)
    rows = list(
        (await db.scalars(apply_cursor(query, AuditEvent.created_at, AuditEvent.id, cursor, size, id_type=int))).all()
    )
    next_cursor = encode_cursor(rows[size - 1].created_at, rows[size - 1].id) if len(rows) > size else None
    return Page(items=[AuditEventOut.model_validate(e) for e in rows[:size]], next_cursor=next_cursor)


@router.get("/stats", response_model=StatsOut)
async def stats(admin: AdminDep, db: DbDep) -> StatsOut:
    users = await db.scalar(select(func.count()).select_from(User).where(User.status != UserStatus.DELETED))
    tx_rows = (
        await db.execute(select(TransactionRecord.status, func.count()).group_by(TransactionRecord.status))
    ).all()
    pr_rows = (await db.execute(select(PaymentRequest.status, func.count()).group_by(PaymentRequest.status))).all()
    return StatsOut(
        users=int(users or 0),
        transactions_by_status={s: int(c) for s, c in tx_rows},
        payment_requests_by_status={s: int(c) for s, c in pr_rows},
    )
