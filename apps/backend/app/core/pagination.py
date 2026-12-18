"""Keyset (cursor) pagination ordered by ``created_at DESC, id DESC``.

Cursors are opaque to clients (base64url of ``<iso timestamp>|<id>``) and stable under concurrent inserts, unlike
offset pagination.
"""

from __future__ import annotations

import base64
import uuid
from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field
from sqlalchemy import Select, and_, or_
from sqlalchemy.orm import InstrumentedAttribute

from app.core.errors import ValidationFailed

DEFAULT_LIMIT = 25
MAX_LIMIT = 100


class Page[T](BaseModel):
    items: list[T]
    next_cursor: str | None = Field(default=None, description="Pass as ?cursor= to get the next page")


def encode_cursor(created_at: datetime, row_id: uuid.UUID | int) -> str:
    raw = f"{created_at.isoformat()}|{row_id}".encode()
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


def decode_cursor(cursor: str) -> tuple[datetime, str]:
    try:
        padded = cursor + "=" * (-len(cursor) % 4)
        created, row_id = base64.urlsafe_b64decode(padded.encode()).decode().split("|", 1)
        return datetime.fromisoformat(created), row_id
    except (ValueError, UnicodeDecodeError) as exc:
        raise ValidationFailed("Invalid cursor", code="INVALID_CURSOR") from exc


def apply_cursor(
    query: Select[Any],
    created_col: InstrumentedAttribute[datetime],
    id_col: InstrumentedAttribute[Any],
    cursor: str | None,
    limit: int,
    id_type: type = uuid.UUID,
) -> Select[Any]:
    if cursor:
        created, raw_id = decode_cursor(cursor)
        row_id: Any = id_type(raw_id)
        query = query.where(or_(created_col < created, and_(created_col == created, id_col < row_id)))
    return query.order_by(created_col.desc(), id_col.desc()).limit(limit + 1)


def clamp_limit(limit: int | None) -> int:
    if limit is None:
        return DEFAULT_LIMIT
    return max(1, min(MAX_LIMIT, limit))
