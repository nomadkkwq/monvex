"""Append-only audit trail. Callers add the event to their unit of work; failures to authenticate commit it directly.

Never put secrets or full request bodies in ``details`` — they are redacted by the logger but stored as-is here.
"""

from __future__ import annotations

from typing import Any

from fastapi import Request
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.core.logging import redact
from app.core.rate_limit import client_ip
from app.db.models import AuditEvent


def audit(
    db: AsyncSession,
    action: str,
    *,
    request: Request | None = None,
    actor_type: str = "user",
    actor_id: object | None = None,
    target_type: str | None = None,
    target_id: object | None = None,
    outcome: str = "success",
    details: dict[str, Any] | None = None,
) -> AuditEvent:
    event = AuditEvent(
        action=action,
        actor_type=actor_type,
        actor_id=str(actor_id) if actor_id is not None else None,
        target_type=target_type,
        target_id=str(target_id) if target_id is not None else None,
        outcome=outcome,
        details=redact(details) if details else None,
    )
    if request is not None:
        event.request_id = getattr(request.state, "request_id", None)
        event.ip = client_ip(request, get_settings().trust_proxy_headers)
        event.user_agent = (request.headers.get("user-agent") or "")[:256] or None
    db.add(event)
    return event
