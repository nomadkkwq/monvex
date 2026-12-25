"""Idempotent execution of money-related POST requests.

A client retrying a request (timeout, flaky network, double tap) with the same ``Idempotency-Key`` gets the original
response instead of creating a second payment request, exchange or transaction record. Reusing a key with a different
body is rejected (``409 IDEMPOTENCY_KEY_REUSED``). Keys live for 24 hours.
"""

from __future__ import annotations

import hashlib
import json
from collections.abc import Awaitable, Callable
from datetime import timedelta
from typing import Any

from fastapi import Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from sqlalchemy import delete, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import IdempotencyInProgress, IdempotencyKeyReused
from app.db.models import IdempotencyRecord
from app.db.types import utcnow

TTL = timedelta(hours=24)


def request_fingerprint(method: str, path: str, payload: Any) -> str:
    if isinstance(payload, BaseModel):
        payload = payload.model_dump(mode="json")
    canonical = json.dumps(payload, sort_keys=True, separators=(",", ":"), default=str)
    return hashlib.sha256(f"{method.upper()} {path}\n{canonical}".encode()).hexdigest()


async def run_idempotent(
    db: AsyncSession,
    *,
    scope: str,
    key: str,
    request: Request,
    payload: Any,
    handler: Callable[[], Awaitable[tuple[int, BaseModel]]],
) -> JSONResponse:
    fingerprint = request_fingerprint(request.method, request.url.path, payload)
    now = utcnow()

    existing = await db.scalar(
        select(IdempotencyRecord).where(IdempotencyRecord.scope == scope, IdempotencyRecord.key == key)
    )
    if existing is not None and existing.expires_at <= now:
        await db.delete(existing)
        await db.commit()
        existing = None
    if existing is not None:
        if existing.request_hash != fingerprint:
            raise IdempotencyKeyReused()
        if existing.state != "completed":
            raise IdempotencyInProgress()
        return JSONResponse(
            existing.response_body, status_code=existing.response_status or 200, headers={"Idempotent-Replayed": "true"}
        )

    record = IdempotencyRecord(
        scope=scope,
        key=key,
        method=request.method,
        path=request.url.path,
        request_hash=fingerprint,
        state="in_progress",
        expires_at=now + TTL,
    )
    db.add(record)
    try:
        await db.commit()
    except IntegrityError as exc:
        await db.rollback()
        raise IdempotencyInProgress() from exc
    record_id = record.id  # read now: a rollback below expires ORM state

    try:
        status, model = await handler()
    except Exception:
        await db.rollback()
        # Release the key so the client can retry after fixing the problem.
        await db.execute(delete(IdempotencyRecord).where(IdempotencyRecord.id == record_id))
        await db.commit()
        raise

    body = model.model_dump(mode="json")
    await db.execute(
        update(IdempotencyRecord)
        .where(IdempotencyRecord.id == record_id)
        .values(state="completed", response_status=status, response_body=body)
    )
    await db.commit()
    return JSONResponse(body, status_code=status)
