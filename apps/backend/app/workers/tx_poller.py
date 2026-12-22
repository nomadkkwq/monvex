"""Background verification of pending transactions and payment requests.

Runs inside the API process when ``MONVEX_TX_POLLER_ENABLED=true`` (single instance). For several API instances run
it as a separate process (``python -m app.workers.tx_poller``) so only one poller hits the chain providers.
"""

from __future__ import annotations

import asyncio
import contextlib
import logging
import time
from datetime import timedelta

from sqlalchemy import delete, or_, select

from app.core.config import AppMode, get_settings
from app.db.models import (
    AuthSession,
    IdempotencyRecord,
    PaymentRequest,
    PaymentRequestStatus,
    TransactionRecord,
    TxStatus,
    UsedRefreshToken,
)
from app.db.session import init_engine, session_factory
from app.db.types import utcnow
from app.integrations.blockchain.gateway import ChainGateway, get_gateway
from app.modules.payment_requests.service import expire_if_needed, verify_payment_request
from app.modules.transactions.service import verify_transaction

log = logging.getLogger("monvex.poller")
BATCH = 50
CLEANUP_EVERY_SECONDS = 3600


async def run_once(gateway: ChainGateway, min_age: timedelta = timedelta(seconds=15)) -> dict[str, int]:
    counts = {"transactions": 0, "payment_requests": 0, "expired": 0}
    cutoff = utcnow() - min_age
    async with session_factory()() as db:
        txs = (
            await db.scalars(
                select(TransactionRecord)
                .where(
                    TransactionRecord.status.in_([TxStatus.PENDING, TxStatus.DROPPED]),
                    TransactionRecord.mode != AppMode.DEMO.value,
                    or_(TransactionRecord.last_checked_at.is_(None), TransactionRecord.last_checked_at < cutoff),
                )
                .order_by(TransactionRecord.last_checked_at.asc().nulls_first())
                .limit(BATCH)
            )
        ).all()
        for tx in txs:
            await verify_transaction(db, gateway, tx)
            counts["transactions"] += 1

        # Two separate queues: open requests that nobody pays must not keep submitted payments waiting.
        overdue = (
            await db.scalars(
                select(PaymentRequest)
                .where(PaymentRequest.status == PaymentRequestStatus.OPEN, PaymentRequest.expires_at <= utcnow())
                .limit(BATCH)
            )
        ).all()
        for pr in overdue:
            counts["expired"] += expire_if_needed(db, pr)
        await db.commit()

        submitted = (
            await db.scalars(
                select(PaymentRequest)
                .where(
                    PaymentRequest.status == PaymentRequestStatus.PENDING_VERIFICATION,
                    PaymentRequest.mode != AppMode.DEMO.value,
                )
                .order_by(PaymentRequest.updated_at)
                .limit(BATCH)
            )
        ).all()
        for pr in submitted:
            await verify_payment_request(db, gateway, pr)
            pr.updated_at = utcnow()  # goes to the back of the queue
            await db.commit()
            counts["payment_requests"] += 1
    return counts


async def cleanup() -> None:
    """Deletes records that have outlived their purpose."""
    now = utcnow()
    async with session_factory()() as db:
        await db.execute(delete(IdempotencyRecord).where(IdempotencyRecord.expires_at <= now))
        ended = select(AuthSession.id).where(AuthSession.expires_at <= now)
        await db.execute(delete(UsedRefreshToken).where(UsedRefreshToken.session_id.in_(ended)))
        await db.commit()


async def poll_forever(interval_seconds: int) -> None:
    gateway = get_gateway()
    cleaned_at: float | None = None
    while True:
        try:
            if cleaned_at is None or time.monotonic() - cleaned_at > CLEANUP_EVERY_SECONDS:
                await cleanup()
                cleaned_at = time.monotonic()
            counts = await run_once(gateway)
            if any(counts.values()):
                log.info("poller pass", extra=counts)
        except Exception:
            log.exception("poller pass failed")
        await asyncio.sleep(interval_seconds)


@contextlib.asynccontextmanager
async def poller_task(interval_seconds: int):  # type: ignore[no-untyped-def]
    task = asyncio.create_task(poll_forever(interval_seconds), name="tx-poller")
    try:
        yield task
    finally:
        task.cancel()
        with contextlib.suppress(asyncio.CancelledError):
            await task


def main() -> None:
    from app.core.logging import configure_logging

    configure_logging()
    settings = get_settings()
    init_engine(settings)
    asyncio.run(poll_forever(settings.tx_poller_interval_seconds))


if __name__ == "__main__":
    main()
