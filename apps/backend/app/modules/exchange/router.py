"""Crypto-to-crypto exchange.

No exchange provider (DEX aggregator or licensed partner) is integrated. Outside DEMO every endpoint answers
``503 NOT_CONFIGURED``. In DEMO, quotes are computed from market prices with a 0.5 % fee (same formula as the legacy
app) and stored as ``simulated`` — they never move funds and never appear as blockchain transactions.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta
from decimal import ROUND_DOWN, Decimal

from fastapi import APIRouter, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import select

from app.core.config import AppMode
from app.core.deps import DbDep, IdempotencyKeyDep, ModeDep, UserDep
from app.core.errors import Conflict, NotConfigured, NotFound, ProviderUnavailable, ValidationFailed
from app.core.idempotency import run_idempotent
from app.db.models import Asset, ExchangeQuote, QuoteStatus
from app.db.types import utcnow
from app.domain.amounts import AmountError, from_base_units, to_base_units
from app.integrations.market_data import live_provider, synthetic_provider
from app.modules.assets.router import load_asset

router = APIRouter(prefix="/exchange", tags=["exchange"])

FEE_BPS = 50
QUOTE_TTL = timedelta(seconds=30)


class QuoteIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    from_asset_id: str
    to_asset_id: str
    amount: str = Field(pattern=r"^\d{1,30}(\.\d{1,18})?$")


class QuoteOut(BaseModel):
    id: uuid.UUID
    simulated: bool
    provider: str
    from_asset_id: str
    to_asset_id: str
    amount_in: str
    amount_out: str
    fee: str
    rate: str
    status: str
    expires_at: datetime


def _quote_out(q: ExchangeQuote, src: Asset, dst: Asset) -> QuoteOut:
    return QuoteOut(
        id=q.id,
        simulated=q.simulated,
        provider=q.provider,
        from_asset_id=q.from_asset_id,
        to_asset_id=q.to_asset_id,
        amount_in=from_base_units(q.amount_in, src.decimals),
        amount_out=from_base_units(q.amount_out, dst.decimals),
        fee=from_base_units(q.fee, src.decimals),
        rate=format(q.rate.normalize(), "f"),
        status=q.status,
        expires_at=q.expires_at,
    )


def _require_demo(mode: AppMode) -> None:
    if mode is not AppMode.DEMO:
        raise NotConfigured("No exchange provider is configured", details={"integration": "exchange"})


@router.post("/quotes", response_model=QuoteOut, status_code=201)
async def create_quote(body: QuoteIn, user: UserDep, mode: ModeDep, db: DbDep) -> QuoteOut:
    _require_demo(mode)
    if body.from_asset_id == body.to_asset_id:
        raise ValidationFailed("Choose two different assets", code="SAME_ASSET")
    src = await load_asset(db, body.from_asset_id, mode)
    dst = await load_asset(db, body.to_asset_id, mode)
    try:
        give = to_base_units(body.amount, src.decimals)
    except AmountError as exc:
        raise ValidationFailed("Invalid amount", code="INVALID_AMOUNT") from exc
    if give <= 0:
        raise ValidationFailed("Amount must be positive", code="INVALID_AMOUNT")
    try:
        snapshot = await live_provider().prices()
    except ProviderUnavailable:
        snapshot = await synthetic_provider().prices()
    p_src = snapshot.quotes.get(src.coingecko_id or "")
    p_dst = snapshot.quotes.get(dst.coingecko_id or "")
    if not p_src or not p_dst or not p_dst.prices.get("usd"):
        raise ProviderUnavailable("No price for this pair")
    rate = p_src.prices["usd"] / p_dst.prices["usd"]
    fee = give * FEE_BPS // 10_000
    value = Decimal(give - fee) / (Decimal(10) ** src.decimals) * rate
    receive = int((value * (Decimal(10) ** dst.decimals)).to_integral_value(rounding=ROUND_DOWN))
    if receive <= 0:
        raise ValidationFailed("Amount too small", code="TOO_SMALL")
    quote = ExchangeQuote(
        user_id=user.id,
        mode=mode.value,
        provider="demo",
        simulated=True,
        from_asset_id=src.id,
        to_asset_id=dst.id,
        amount_in=give,
        amount_out=receive,
        fee=fee,
        rate=rate.quantize(Decimal("0.000000000001")),
        expires_at=utcnow() + QUOTE_TTL,
    )
    db.add(quote)
    await db.commit()
    return _quote_out(quote, src, dst)


@router.post("/quotes/{quote_id}/execute", response_model=QuoteOut)
async def execute_quote(
    quote_id: uuid.UUID, request: Request, user: UserDep, mode: ModeDep, db: DbDep, key: IdempotencyKeyDep
) -> JSONResponse:
    """DEMO: marks the quote executed; the device applies it to its simulated ledger."""
    _require_demo(mode)

    async def handler() -> tuple[int, QuoteOut]:
        quote = await db.scalar(
            select(ExchangeQuote)
            .where(ExchangeQuote.id == quote_id, ExchangeQuote.user_id == user.id, ExchangeQuote.mode == mode.value)
            .with_for_update()  # parallel requests with different keys must not execute one quote twice
        )
        if quote is None:
            raise NotFound("Quote not found")
        if quote.status != QuoteStatus.QUOTED:
            raise Conflict("Quote already used", code="QUOTE_USED")
        if quote.expires_at <= utcnow():
            quote.status = QuoteStatus.EXPIRED
            await db.commit()
            raise Conflict("Quote expired", code="QUOTE_EXPIRED")
        quote.status = QuoteStatus.EXECUTED
        quote.executed_at = utcnow()
        await db.commit()
        src, dst = await db.get(Asset, quote.from_asset_id), await db.get(Asset, quote.to_asset_id)
        assert src is not None and dst is not None
        return 200, _quote_out(quote, src, dst)

    return await run_idempotent(
        db, scope=f"user:{user.id}", key=key, request=request, payload={"quote_id": str(quote_id)}, handler=handler
    )
