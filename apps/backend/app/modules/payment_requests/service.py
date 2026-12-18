"""Payment requests ("pay me X of asset Y to address Z") and their on-chain settlement.

``paid`` is reached only through :func:`verify_payment_request`, which reads the chain and checks that a successful
transaction with enough confirmations moved at least the requested amount of the right asset to the request's
address. DEMO requests can only become ``simulated_paid``.
"""

from __future__ import annotations

import secrets
import uuid
from datetime import timedelta
from typing import Any

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import AppMode, Settings
from app.core.errors import Conflict, NotFound, ValidationFailed
from app.db.models import Asset, Merchant, PaymentRequest, PaymentRequestEvent, PaymentRequestStatus
from app.db.types import utcnow
from app.domain.addresses import check_address, same_address
from app.domain.amounts import AmountError, from_base_units, to_base_units
from app.domain.payment_uri import build_payment_link
from app.domain.status import check_pr_transition
from app.integrations.blockchain.base import ChainError
from app.integrations.blockchain.gateway import ChainGateway
from app.modules.assets.router import load_asset
from app.modules.notifications.service import notify
from app.modules.payment_requests.schemas import PaymentRequestCreate, PaymentRequestOut, PublicPaymentRequestOut

PR = PaymentRequestStatus


def _public_id() -> str:
    return "pr_" + secrets.token_urlsafe(12)


def _transition(
    db: AsyncSession, pr: PaymentRequest, new: str, source: str, details: dict[str, Any] | None = None
) -> None:
    check_pr_transition(pr.status, new, source)
    db.add(
        PaymentRequestEvent(
            payment_request_id=pr.id, from_status=pr.status, to_status=new, source=source, details=details
        )
    )
    pr.status = new


def expire_if_needed(db: AsyncSession, pr: PaymentRequest) -> bool:
    if pr.status in (PR.OPEN, PR.PENDING_VERIFICATION) and pr.expires_at <= utcnow() and pr.pending_tx_hash is None:
        _transition(db, pr, PR.EXPIRED, "system")
        return True
    return False


def to_out(pr: PaymentRequest, asset: Asset) -> PaymentRequestOut:
    amount = from_base_units(pr.amount, asset.decimals)
    return PaymentRequestOut(
        id=pr.id,
        public_id=pr.public_id,
        mode=pr.mode,
        network_id=pr.network_id,
        asset_id=pr.asset_id,
        symbol=asset.symbol,
        receive_address=pr.receive_address,
        amount=str(pr.amount),
        amount_display=amount,
        memo=pr.memo,
        external_reference=pr.external_reference,
        status=pr.status,
        simulated=pr.mode == AppMode.DEMO,
        expires_at=pr.expires_at,
        paid_at=pr.paid_at,
        paid_tx_hash=pr.paid_tx_hash,
        pending_tx_hash=pr.pending_tx_hash,
        merchant_id=pr.merchant_id,
        payment_link=build_payment_link(pr.asset_id, pr.receive_address, amount, pr.public_id),
        created_at=pr.created_at,
    )


def to_public(pr: PaymentRequest, asset: Asset, merchant_name: str | None) -> PublicPaymentRequestOut:
    amount = from_base_units(pr.amount, asset.decimals)
    return PublicPaymentRequestOut(
        public_id=pr.public_id,
        mode=pr.mode,
        network_id=pr.network_id,
        network_name=asset.network.name,
        asset_id=pr.asset_id,
        symbol=asset.symbol,
        decimals=asset.decimals,
        receive_address=pr.receive_address,
        amount=str(pr.amount),
        amount_display=amount,
        memo=pr.memo,
        merchant_name=merchant_name,
        status=pr.status,
        simulated=pr.mode == AppMode.DEMO,
        expires_at=pr.expires_at,
        paid_at=pr.paid_at,
        payment_link=build_payment_link(pr.asset_id, pr.receive_address, amount, pr.public_id),
        explorer_url=asset.network.explorer_tx_url.format(hash=pr.paid_tx_hash) if pr.paid_tx_hash else None,
    )


async def create(
    db: AsyncSession,
    settings: Settings,
    user_id: uuid.UUID,
    mode: AppMode,
    body: PaymentRequestCreate,
    merchant: Merchant | None = None,
) -> PaymentRequestOut:
    asset = await load_asset(db, body.asset_id, mode)
    check = check_address(asset.network.chain, body.receive_address, mainnet=asset.network.tier == "mainnet")
    if not check.ok or check.address is None:
        raise ValidationFailed(
            "Receive address is not valid for this network", code="INVALID_ADDRESS", details={"reason": check.error}
        )
    try:
        amount = to_base_units(body.amount, asset.decimals)
    except AmountError as exc:
        raise ValidationFailed("Invalid amount", code="INVALID_AMOUNT", details={"reason": str(exc)}) from exc
    if amount <= 0:
        raise ValidationFailed("Amount must be positive", code="INVALID_AMOUNT")
    ttl = min(body.expires_in_seconds, settings.payment_request_max_ttl_seconds)
    pr = PaymentRequest(
        public_id=_public_id(),
        user_id=user_id,
        merchant_id=merchant.id if merchant else None,
        mode=mode.value,
        network_id=asset.network_id,
        asset_id=asset.id,
        receive_address=check.address,
        amount=amount,
        memo=body.memo,
        external_reference=body.external_reference,
        status=PR.OPEN,
        expires_at=utcnow() + timedelta(seconds=ttl),
    )
    db.add(pr)
    await db.flush()
    db.add(
        PaymentRequestEvent(
            payment_request_id=pr.id,
            from_status=None,
            to_status=PR.OPEN,
            source="merchant_api" if merchant else "client",
        )
    )
    await db.commit()
    return to_out(pr, asset)


async def get_owned(db: AsyncSession, user_id: uuid.UUID, pr_id: uuid.UUID) -> PaymentRequest:
    pr = await db.scalar(select(PaymentRequest).where(PaymentRequest.id == pr_id, PaymentRequest.user_id == user_id))
    if pr is None:
        raise NotFound("Payment request not found")
    if expire_if_needed(db, pr):
        await db.commit()
    return pr


async def get_public(db: AsyncSession, public_id: str) -> PaymentRequest:
    pr = await db.scalar(select(PaymentRequest).where(PaymentRequest.public_id == public_id))
    if pr is None:
        raise NotFound("Payment request not found")
    if expire_if_needed(db, pr):
        await db.commit()
    return pr


async def cancel(db: AsyncSession, pr: PaymentRequest) -> None:
    if pr.status != PR.OPEN:
        raise Conflict("Only open requests can be cancelled", code="INVALID_STATE")
    _transition(db, pr, PR.CANCELLED, "client")
    await db.commit()


def attach_pending_tx(db: AsyncSession, pr: PaymentRequest, tx_hash: str, source: str) -> None:
    if pr.status == PR.OPEN:
        _transition(db, pr, PR.PENDING_VERIFICATION, source, {"tx_hash": tx_hash})
    pr.pending_tx_hash = tx_hash


async def submit_payment(db: AsyncSession, gateway: ChainGateway, pr: PaymentRequest, tx_hash: str) -> PaymentRequest:
    """A payer (or the app) says "I paid with this transaction". Verified against the chain, never trusted."""
    from app.modules.transactions.service import normalize_hash

    if pr.mode == AppMode.DEMO:
        if pr.status != PR.OPEN:
            raise Conflict("Payment request is not open", code="INVALID_STATE")
        _transition(db, pr, PR.SIMULATED_PAID, "demo", {"note": "DEMO — no blockchain transaction"})
        pr.paid_at = utcnow()
        await db.commit()
        return pr
    if pr.status not in (PR.OPEN, PR.PENDING_VERIFICATION):
        raise Conflict("Payment request is not open", code="INVALID_STATE")
    asset = await db.get(Asset, pr.asset_id)
    assert asset is not None
    attach_pending_tx(db, pr, normalize_hash(asset.network.chain, tx_hash), "payer")
    await db.commit()
    return await verify_payment_request(db, gateway, pr)


async def verify_payment_request(db: AsyncSession, gateway: ChainGateway, pr: PaymentRequest) -> PaymentRequest:
    if pr.status != PR.PENDING_VERIFICATION or not pr.pending_tx_hash:
        return pr
    asset = await db.get(Asset, pr.asset_id)
    assert asset is not None
    chain = asset.network.chain
    try:
        chain_tx = await gateway.client(pr.network_id).get_transaction(pr.pending_tx_hash)
    except ChainError:
        return pr
    if chain_tx.state in ("not_found", "failed"):
        if chain_tx.state == "failed" or utcnow() > pr.expires_at:
            # Wrong/failed transaction: reopen so the payer can try again (or let it expire).
            db.add(
                PaymentRequestEvent(
                    payment_request_id=pr.id,
                    from_status=pr.status,
                    to_status=PR.OPEN,
                    source="chain_verifier",
                    details={"rejected_tx": pr.pending_tx_hash, "reason": chain_tx.state},
                )
            )
            check_pr_transition(pr.status, PR.OPEN, "chain_verifier")
            pr.status = PR.OPEN
            pr.pending_tx_hash = None
            expire_if_needed(db, pr)
            await db.commit()
        return pr
    if chain_tx.state != "success" or chain_tx.confirmations < asset.network.required_confirmations:
        return pr
    contract = asset.contract_address if asset.kind != "native" else None
    paid = sum(
        t.amount
        for t in chain_tx.transfers
        if same_address(chain, t.to_address, pr.receive_address)
        and (
            (t.contract is None and contract is None)
            or (t.contract is not None and contract is not None and same_address(chain, t.contract, contract))
        )
    )
    if paid >= pr.amount:
        _transition(
            db,
            pr,
            PR.PAID,
            "chain_verifier",
            {"tx_hash": pr.pending_tx_hash, "paid": str(paid), "confirmations": chain_tx.confirmations},
        )
        pr.paid_tx_hash = pr.pending_tx_hash
        pr.paid_at = utcnow()
        await notify(
            db,
            pr.user_id,
            kind="payment_request.paid",
            title="Payment received",
            body=f"{from_base_units(pr.amount, asset.decimals)} {asset.symbol} received and verified.",
            data={"payment_request_id": str(pr.id)},
            mode=pr.mode,
            dedupe_key=f"pr-paid:{pr.id}",
        )
    else:
        db.add(
            PaymentRequestEvent(
                payment_request_id=pr.id,
                from_status=pr.status,
                to_status=PR.OPEN,
                source="chain_verifier",
                details={
                    "rejected_tx": pr.pending_tx_hash,
                    "reason": "amount_or_recipient_mismatch",
                    "paid": str(paid),
                },
            )
        )
        check_pr_transition(pr.status, PR.OPEN, "chain_verifier")
        pr.status = PR.OPEN
        pr.pending_tx_hash = None
    await db.commit()
    return pr
