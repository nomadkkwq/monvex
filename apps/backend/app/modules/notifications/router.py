from __future__ import annotations

import uuid
from datetime import datetime
from typing import Any, Literal

from fastapi import APIRouter, Query, Response, status
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import func, select, update

from app.core.deps import DbDep, UserDep
from app.core.errors import NotFound
from app.core.pagination import Page, apply_cursor, clamp_limit, encode_cursor
from app.db.models import AuthSession, Device, Notification, NotificationPreference
from app.db.types import utcnow

router = APIRouter(prefix="/notifications", tags=["notifications"])


class NotificationOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    kind: str
    title: str
    body: str
    data: dict[str, Any] | None
    mode: str | None
    created_at: datetime
    read_at: datetime | None


class UnreadCount(BaseModel):
    unread: int


class Preferences(BaseModel):
    model_config = ConfigDict(from_attributes=True, extra="forbid")

    transactions: bool = True
    payment_requests: bool = True
    security: bool = Field(default=True, description="Security notifications cannot be turned off")
    product_updates: bool = False


class PushTokenIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    platform: Literal["ios", "android"]
    token: str = Field(min_length=8, max_length=512)


class PushTokenOut(BaseModel):
    stored: bool
    delivery_status: Literal["NOT_CONFIGURED"] = "NOT_CONFIGURED"


@router.get("", response_model=Page[NotificationOut])
async def list_notifications(
    user: UserDep,
    db: DbDep,
    cursor: str | None = None,
    limit: int | None = Query(default=None, ge=1, le=100),
    unread_only: bool = False,
) -> Page[NotificationOut]:
    size = clamp_limit(limit)
    query = select(Notification).where(Notification.user_id == user.id)
    if unread_only:
        query = query.where(Notification.read_at.is_(None))
    rows = list((await db.scalars(apply_cursor(query, Notification.created_at, Notification.id, cursor, size))).all())
    next_cursor = encode_cursor(rows[size - 1].created_at, rows[size - 1].id) if len(rows) > size else None
    return Page(items=[NotificationOut.model_validate(n) for n in rows[:size]], next_cursor=next_cursor)


@router.get("/unread-count", response_model=UnreadCount)
async def unread_count(user: UserDep, db: DbDep) -> UnreadCount:
    count = await db.scalar(
        select(func.count())
        .select_from(Notification)
        .where(Notification.user_id == user.id, Notification.read_at.is_(None))
    )
    return UnreadCount(unread=int(count or 0))


@router.post("/{notification_id}/read", status_code=status.HTTP_204_NO_CONTENT)
async def mark_read(notification_id: uuid.UUID, user: UserDep, db: DbDep) -> Response:
    note = await db.scalar(
        select(Notification).where(Notification.id == notification_id, Notification.user_id == user.id)
    )
    if note is None:
        raise NotFound("Notification not found")
    if note.read_at is None:
        note.read_at = utcnow()
        await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/read-all", status_code=status.HTTP_204_NO_CONTENT)
async def mark_all_read(user: UserDep, db: DbDep) -> Response:
    await db.execute(
        update(Notification)
        .where(Notification.user_id == user.id, Notification.read_at.is_(None))
        .values(read_at=utcnow())
    )
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/preferences", response_model=Preferences)
async def get_preferences(user: UserDep, db: DbDep) -> Preferences:
    prefs = await db.get(NotificationPreference, user.id)
    return Preferences.model_validate(prefs) if prefs else Preferences()


@router.put("/preferences", response_model=Preferences)
async def put_preferences(body: Preferences, user: UserDep, db: DbDep) -> Preferences:
    prefs = await db.get(NotificationPreference, user.id)
    if prefs is None:
        prefs = NotificationPreference(user_id=user.id)
        db.add(prefs)
    prefs.transactions = body.transactions
    prefs.payment_requests = body.payment_requests
    prefs.security = True
    prefs.product_updates = body.product_updates
    await db.commit()
    return Preferences.model_validate(prefs)


@router.put("/push-token", response_model=PushTokenOut)
async def register_push_token(body: PushTokenIn, user: UserDep, db: DbDep) -> PushTokenOut:
    """Store the APNs/FCM token on the current device.

    Delivery stays NOT_CONFIGURED until a push provider is set up."""
    session = await db.get(AuthSession, user.session_id)
    device = await db.get(Device, session.device_id) if session and session.device_id else None
    if device is None:
        device = Device(user_id=user.id, platform=body.platform)
        db.add(device)
        await db.flush()
        if session is not None:
            session.device_id = device.id
    device.push_token = body.token
    device.last_seen_at = utcnow()
    await db.commit()
    return PushTokenOut(stored=True)
