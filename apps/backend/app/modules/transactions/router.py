from __future__ import annotations

import uuid

from fastapi import APIRouter, Depends, Query, Request, status
from fastapi.responses import JSONResponse
from sqlalchemy import select

from app.core.deps import DbDep, IdempotencyKeyDep, ModeDep, UserDep
from app.core.idempotency import run_idempotent
from app.core.pagination import Page, apply_cursor, clamp_limit, encode_cursor
from app.core.rate_limit import rate_limit
from app.db.models import Asset, TransactionEvent, TransactionRecord
from app.integrations.blockchain.gateway import ChainGateway, get_gateway
from app.modules.transactions import service
from app.modules.transactions.schemas import TransactionCreate, TransactionOut

router = APIRouter(prefix="/transactions", tags=["transactions"])


@router.post(
    "",
    response_model=TransactionOut,
    status_code=status.HTTP_201_CREATED,
    responses={200: {"description": "Idempotent replay of an earlier identical request"}},
)
async def report_transaction(
    body: TransactionCreate, request: Request, user: UserDep, mode: ModeDep, db: DbDep, key: IdempotencyKeyDep
) -> JSONResponse:
    """Record a transaction signed and broadcast by the device. Status starts as ``pending`` (``simulated`` in DEMO)
    and only becomes ``confirmed`` after the server has verified it on-chain."""

    async def handler() -> tuple[int, TransactionOut]:
        return 201, await service.create_transaction(db, user.id, mode, body)

    return await run_idempotent(
        db,
        scope=f"user:{user.id}",
        key=key,
        request=request,
        payload={"mode": mode.value, **body.model_dump()},
        handler=handler,
    )


@router.get("", response_model=Page[TransactionOut])
async def list_transactions(
    user: UserDep,
    mode: ModeDep,
    db: DbDep,
    cursor: str | None = None,
    limit: int | None = Query(default=None, ge=1, le=100),
    asset_id: str | None = None,
    status: str | None = None,
) -> Page[TransactionOut]:
    size = clamp_limit(limit)
    query = select(TransactionRecord).where(TransactionRecord.user_id == user.id, TransactionRecord.mode == mode.value)
    if asset_id:
        query = query.where(TransactionRecord.asset_id == asset_id)
    if status:
        query = query.where(TransactionRecord.status == status)
    rows = list(
        (await db.scalars(apply_cursor(query, TransactionRecord.created_at, TransactionRecord.id, cursor, size))).all()
    )
    assets = {a.id: a for a in (await db.scalars(select(Asset))).all()}
    next_cursor = encode_cursor(rows[size - 1].created_at, rows[size - 1].id) if len(rows) > size else None
    return Page(items=[service.to_out(t, assets[t.asset_id]) for t in rows[:size]], next_cursor=next_cursor)


@router.get("/{transaction_id}", response_model=TransactionOut)
async def get_transaction(transaction_id: uuid.UUID, user: UserDep, mode: ModeDep, db: DbDep) -> TransactionOut:
    tx = await service.get_owned(db, user.id, transaction_id, mode)
    asset = await db.get(Asset, tx.asset_id)
    assert asset is not None
    events = list(
        (
            await db.scalars(
                select(TransactionEvent).where(TransactionEvent.transaction_id == tx.id).order_by(TransactionEvent.id)
            )
        ).all()
    )
    return service.to_out(tx, asset, events)


@router.post(
    "/{transaction_id}/verify", response_model=TransactionOut, dependencies=[Depends(rate_limit("tx.verify", 30))]
)
async def verify_now(
    transaction_id: uuid.UUID, user: UserDep, mode: ModeDep, db: DbDep, gateway: ChainGateway = Depends(get_gateway)
) -> TransactionOut:
    """Re-check the transaction on-chain now (the background poller also does this periodically)."""
    tx = await service.get_owned(db, user.id, transaction_id, mode)
    tx = await service.verify_transaction(db, gateway, tx)
    asset = await db.get(Asset, tx.asset_id)
    assert asset is not None
    return service.to_out(tx, asset)
