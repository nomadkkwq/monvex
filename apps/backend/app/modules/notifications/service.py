"""In-app notifications. Push delivery (APNs/FCM) is NOT_CONFIGURED; notifications are stored and served by the API."""

from __future__ import annotations

import uuid
from typing import Any

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.models import Notification, NotificationPreference

_PREFERENCE_FOR_KIND = {
    "transaction": "transactions",
    "payment_request": "payment_requests",
    "security": "security",
}


async def notify(
    db: AsyncSession,
    user_id: uuid.UUID,
    *,
    kind: str,
    title: str,
    body: str,
    data: dict[str, Any] | None = None,
    mode: str | None = None,
    dedupe_key: str | None = None,
) -> Notification | None:
    """Add a notification to the current unit of work unless the user muted the category or it already exists."""
    category = _PREFERENCE_FOR_KIND.get(kind.split(".", 1)[0])
    if category and not kind.startswith("security."):
        prefs = await db.get(NotificationPreference, user_id)
        if prefs is not None and not getattr(prefs, category):
            return None
    if dedupe_key and await db.scalar(
        select(Notification.id).where(Notification.user_id == user_id, Notification.dedupe_key == dedupe_key)
    ):
        return None
    note = Notification(
        user_id=user_id, kind=kind, title=title[:120], body=body[:500], data=data, mode=mode, dedupe_key=dedupe_key
    )
    await db.flush()
    try:
        async with db.begin_nested():
            db.add(note)
    except IntegrityError:
        # A parallel request added the same notification first. Only this insert is undone, not the caller's work.
        return None
    return note
