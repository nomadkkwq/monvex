from __future__ import annotations

import uuid

from fastapi import APIRouter, Depends, Query, Request, Response, status
from fastapi.responses import JSONResponse
from sqlalchemy import select

from app.core.deps import DbDep, IdempotencyKeyDep, ModeDep, SettingsDep, UserDep
from app.core.idempotency import run_idempotent
from app.core.pagination import Page, apply_cursor, clamp_limit, encode_cursor
from app.core.rate_limit import rate_limit
from app.db.models import Asset, Merchant, PaymentRequest
from app.integrations.blockchain.gateway import ChainGateway, get_gateway
from app.modules.payment_requests import service
from app.modules.payment_requests.schemas import (
    PaymentRequestCreate,
    PaymentRequestOut,
    PaymentSubmit,
    PublicPaymentRequestOut,
)

router = APIRouter(prefix="/payment-requests", tags=["payment requests"])
public_router = APIRouter(prefix="/public/payment-requests", tags=["payment requests (public)"])


@router.post("", response_model=PaymentRequestOut, status_code=status.HTTP_201_CREATED)
async def create_payment_request(
    body: PaymentRequestCreate,
    request: Request,
    user: UserDep,
    mode: ModeDep,
    db: DbDep,
    settings: SettingsDep,
    key: IdempotencyKeyDep,
) -> JSONResponse:
    async def handler() -> tuple[int, PaymentRequestOut]:
        return 201, await service.create(db, settings, user.id, mode, body)

    return await run_idempotent(
        db,
        scope=f"user:{user.id}",
        key=key,
        request=request,
        payload={"mode": mode.value, **body.model_dump()},
        handler=handler,
    )


@router.get("", response_model=Page[PaymentRequestOut])
async def list_payment_requests(
    user: UserDep,
    mode: ModeDep,
    db: DbDep,
    cursor: str | None = None,
    limit: int | None = Query(default=None, ge=1, le=100),
    status_filter: str | None = Query(default=None, alias="status"),
) -> Page[PaymentRequestOut]:
    size = clamp_limit(limit)
    query = select(PaymentRequest).where(PaymentRequest.user_id == user.id, PaymentRequest.mode == mode.value)
    if status_filter:
        query = query.where(PaymentRequest.status == status_filter)
    rows = list(
        (await db.scalars(apply_cursor(query, PaymentRequest.created_at, PaymentRequest.id, cursor, size))).all()
    )
    expired = [await service.expire_overdue(db, pr) for pr in rows]
    if any(expired):
        await db.commit()
    assets = {a.id: a for a in (await db.scalars(select(Asset))).all()}
    next_cursor = encode_cursor(rows[size - 1].created_at, rows[size - 1].id) if len(rows) > size else None
    return Page(items=[service.to_out(pr, assets[pr.asset_id]) for pr in rows[:size]], next_cursor=next_cursor)


@router.get("/{request_id}", response_model=PaymentRequestOut)
async def get_payment_request(request_id: uuid.UUID, user: UserDep, db: DbDep) -> PaymentRequestOut:
    pr = await service.get_owned(db, user.id, request_id)
    asset = await db.get(Asset, pr.asset_id)
    assert asset is not None
    return service.to_out(pr, asset)


@router.post("/{request_id}/cancel", status_code=status.HTTP_204_NO_CONTENT)
async def cancel_payment_request(request_id: uuid.UUID, user: UserDep, db: DbDep) -> Response:
    pr = await service.get_owned(db, user.id, request_id)
    await service.cancel(db, pr)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post(
    "/{request_id}/verify", response_model=PaymentRequestOut, dependencies=[Depends(rate_limit("pr.verify", 30))]
)
async def verify_payment_request(
    request_id: uuid.UUID, user: UserDep, db: DbDep, gateway: ChainGateway = Depends(get_gateway)
) -> PaymentRequestOut:
    pr = await service.get_owned(db, user.id, request_id)
    pr = await service.verify_payment_request(db, gateway, pr)
    asset = await db.get(Asset, pr.asset_id)
    assert asset is not None
    return service.to_out(pr, asset)


async def _public(db: DbDep, pr: PaymentRequest) -> PublicPaymentRequestOut:
    asset = await db.get(Asset, pr.asset_id)
    assert asset is not None
    merchant = await db.get(Merchant, pr.merchant_id) if pr.merchant_id else None
    return service.to_public(pr, asset, merchant.name if merchant else None)


@public_router.get(
    "/{public_id}", response_model=PublicPaymentRequestOut, dependencies=[Depends(rate_limit("pr.public", 120))]
)
async def get_public_payment_request(public_id: str, db: DbDep) -> PublicPaymentRequestOut:
    """Public view for the payer (web payment page, app scanner). No authentication."""
    return await _public(db, await service.get_public(db, public_id))


@public_router.post(
    "/{public_id}/payments", response_model=PublicPaymentRequestOut, dependencies=[Depends(rate_limit("pr.submit", 10))]
)
async def submit_payment(
    public_id: str, body: PaymentSubmit, db: DbDep, gateway: ChainGateway = Depends(get_gateway)
) -> PublicPaymentRequestOut:
    """Payer submits the hash of the transaction they broadcast. The server verifies it on-chain; the request only
    becomes ``paid`` after verification with the network's required confirmations."""
    pr = await service.submit_payment(db, gateway, await service.get_public(db, public_id), body.tx_hash)
    return await _public(db, pr)
