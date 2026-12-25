"""Wallet metadata: labels and public addresses. Never phrases, never keys."""

from __future__ import annotations

import re
import uuid
from datetime import datetime, timedelta

from fastapi import APIRouter, Request, Response, status
from pydantic import BaseModel, ConfigDict, Field, field_validator
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.deps import DbDep, UserDep
from app.core.errors import Conflict, NotFound, ValidationFailed
from app.db.models import AddressChallenge, Network, User, Wallet, WalletAddress
from app.db.types import utcnow
from app.domain.addresses import check_address
from app.modules.audit.service import audit
from app.modules.wallets.ownership import build_challenge_message, verify_ownership

router = APIRouter(prefix="/wallets", tags=["wallets"])

MAX_WALLETS = 10
MAX_ADDRESSES_PER_WALLET = 20
CHALLENGE_TTL = timedelta(minutes=10)
_PATH = re.compile(r"^m(/\d{1,10}'?){1,6}$")


class AddressIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    network_id: str = Field(max_length=40)
    address: str = Field(min_length=10, max_length=100)
    derivation_path: str | None = Field(default=None, max_length=40)

    @field_validator("derivation_path")
    @classmethod
    def _path(cls, value: str | None) -> str | None:
        if value is not None and not _PATH.match(value):
            raise ValueError("derivation path must look like m/44'/60'/0'/0/0")
        return value


class WalletCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    label: str = Field(min_length=1, max_length=64)
    addresses: list[AddressIn] = Field(default_factory=list, max_length=MAX_ADDRESSES_PER_WALLET)


class WalletPatch(BaseModel):
    model_config = ConfigDict(extra="forbid")

    label: str = Field(min_length=1, max_length=64)


class AddressOut(BaseModel):
    id: uuid.UUID
    network_id: str
    address: str
    derivation_path: str | None
    verified: bool
    verified_at: datetime | None


class WalletOut(BaseModel):
    id: uuid.UUID
    label: str
    created_at: datetime
    addresses: list[AddressOut]


class ChallengeIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    network_id: str
    address: str


class ChallengeOut(BaseModel):
    id: uuid.UUID
    message: str
    expires_at: datetime
    signature_scheme: str


class ChallengeVerify(BaseModel):
    model_config = ConfigDict(extra="forbid")

    signature: str = Field(min_length=130, max_length=132, description="65-byte r||s||v hex")


class VerifyOut(BaseModel):
    verified: bool
    addresses_updated: int


def _wallet_out(w: Wallet) -> WalletOut:
    return WalletOut(
        id=w.id,
        label=w.label,
        created_at=w.created_at,
        addresses=[
            AddressOut(
                id=a.id,
                network_id=a.network_id,
                address=a.address,
                derivation_path=a.derivation_path,
                verified=a.verified_at is not None,
                verified_at=a.verified_at,
            )
            for a in sorted(w.addresses, key=lambda a: a.created_at)
        ],
    )


async def _normalize(db: AsyncSession, network_id: str, address: str) -> tuple[Network, str]:
    network = await db.get(Network, network_id)
    if network is None or not network.enabled:
        raise ValidationFailed("Unknown network", code="UNKNOWN_NETWORK", details={"network_id": network_id})
    check = check_address(network.chain, address, mainnet=network.tier == "mainnet")
    if not check.ok or check.address is None:
        raise ValidationFailed(
            "Invalid address for this network",
            code="INVALID_ADDRESS",
            details={"network_id": network_id, "reason": check.error},
        )
    return network, check.address


async def _owned_wallet(db: AsyncSession, user_id: uuid.UUID, wallet_id: uuid.UUID, *, lock: bool = False) -> Wallet:
    query = select(Wallet).where(Wallet.id == wallet_id, Wallet.user_id == user_id, Wallet.archived_at.is_(None))
    wallet = await db.scalar(query.with_for_update() if lock else query)
    if wallet is None:
        raise NotFound("Wallet not found")
    return wallet


async def _commit_addresses(db: AsyncSession) -> None:
    try:
        await db.commit()
    except IntegrityError as exc:  # a parallel request registered the same address first
        await db.rollback()
        raise Conflict("Address already registered", code="ADDRESS_EXISTS") from exc


async def _add_address(db: AsyncSession, user_id: uuid.UUID, wallet: Wallet, item: AddressIn) -> None:
    network, address = await _normalize(db, item.network_id, item.address)
    exists = await db.scalar(
        select(WalletAddress.id).where(
            WalletAddress.user_id == user_id, WalletAddress.network_id == network.id, WalletAddress.address == address
        )
    )
    if exists or any(a.network_id == network.id and a.address == address for a in wallet.addresses):
        raise Conflict("Address already registered", code="ADDRESS_EXISTS", details={"address": address})
    wallet.addresses.append(
        WalletAddress(user_id=user_id, network_id=network.id, address=address, derivation_path=item.derivation_path)
    )


@router.get("", response_model=list[WalletOut])
async def list_wallets(user: UserDep, db: DbDep) -> list[WalletOut]:
    rows = (
        await db.scalars(
            select(Wallet).where(Wallet.user_id == user.id, Wallet.archived_at.is_(None)).order_by(Wallet.created_at)
        )
    ).all()
    return [_wallet_out(w) for w in rows]


@router.post("", response_model=WalletOut, status_code=status.HTTP_201_CREATED)
async def create_wallet(body: WalletCreate, user: UserDep, request: Request, db: DbDep) -> WalletOut:
    # The lock makes parallel requests count one after another.
    await db.execute(select(User.id).where(User.id == user.id).with_for_update(key_share=True))
    count = await db.scalar(
        select(func.count()).select_from(Wallet).where(Wallet.user_id == user.id, Wallet.archived_at.is_(None))
    )
    if (count or 0) >= MAX_WALLETS:
        raise Conflict("Wallet limit reached", code="WALLET_LIMIT")
    wallet = Wallet(user_id=user.id, label=body.label)
    wallet.addresses = []
    db.add(wallet)
    for item in body.addresses:
        await _add_address(db, user.id, wallet, item)
    audit(
        db,
        "wallet.created",
        request=request,
        actor_id=user.id,
        target_type="wallet",
        target_id=wallet.id,
        details={"addresses": len(body.addresses)},
    )
    await _commit_addresses(db)
    await db.refresh(wallet, ["addresses"])
    return _wallet_out(wallet)


@router.patch("/{wallet_id}", response_model=WalletOut)
async def rename_wallet(wallet_id: uuid.UUID, body: WalletPatch, user: UserDep, db: DbDep) -> WalletOut:
    wallet = await _owned_wallet(db, user.id, wallet_id)
    wallet.label = body.label
    await db.commit()
    return _wallet_out(wallet)


@router.delete("/{wallet_id}", status_code=status.HTTP_204_NO_CONTENT)
async def archive_wallet(wallet_id: uuid.UUID, user: UserDep, request: Request, db: DbDep) -> Response:
    """Removes the metadata from the account. The wallet itself lives on the device and is unaffected."""
    wallet = await _owned_wallet(db, user.id, wallet_id)
    for address in list(wallet.addresses):
        await db.delete(address)
    wallet.archived_at = utcnow()
    audit(db, "wallet.archived", request=request, actor_id=user.id, target_type="wallet", target_id=wallet.id)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/{wallet_id}/addresses", response_model=WalletOut, status_code=status.HTTP_201_CREATED)
async def add_address(wallet_id: uuid.UUID, body: AddressIn, user: UserDep, db: DbDep) -> WalletOut:
    wallet = await _owned_wallet(db, user.id, wallet_id, lock=True)
    if len(wallet.addresses) >= MAX_ADDRESSES_PER_WALLET:
        raise Conflict("Address limit reached", code="ADDRESS_LIMIT")
    await _add_address(db, user.id, wallet, body)
    await _commit_addresses(db)
    await db.refresh(wallet, ["addresses"])
    return _wallet_out(wallet)


@router.delete("/{wallet_id}/addresses/{address_id}", status_code=status.HTTP_204_NO_CONTENT)
async def remove_address(wallet_id: uuid.UUID, address_id: uuid.UUID, user: UserDep, db: DbDep) -> Response:
    wallet = await _owned_wallet(db, user.id, wallet_id)
    address = next((a for a in wallet.addresses if a.id == address_id), None)
    if address is None:
        raise NotFound("Address not found")
    await db.delete(address)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.post("/address-challenges", response_model=ChallengeOut, status_code=status.HTTP_201_CREATED)
async def create_challenge(body: ChallengeIn, user: UserDep, db: DbDep) -> ChallengeOut:
    network, address = await _normalize(db, body.network_id, body.address)
    if network.chain not in ("eth", "tron"):
        raise ValidationFailed(
            "Ownership proofs are supported for Ethereum and TRON addresses only", code="OWNERSHIP_PROOF_UNSUPPORTED"
        )
    now = utcnow()
    challenge = AddressChallenge(
        user_id=user.id,
        network_id=network.id,
        address=address,
        message=build_challenge_message(address, network.id, now),
        expires_at=now + CHALLENGE_TTL,
    )
    db.add(challenge)
    await db.commit()
    scheme = "eip191_personal_sign" if network.chain == "eth" else "tron_sign_message_v2"
    return ChallengeOut(
        id=challenge.id, message=challenge.message, expires_at=challenge.expires_at, signature_scheme=scheme
    )


@router.post("/address-challenges/{challenge_id}/verify", response_model=VerifyOut)
async def verify_challenge(
    challenge_id: uuid.UUID, body: ChallengeVerify, user: UserDep, request: Request, db: DbDep
) -> VerifyOut:
    challenge = await db.scalar(
        select(AddressChallenge)
        .where(AddressChallenge.id == challenge_id, AddressChallenge.user_id == user.id)
        .with_for_update()
    )
    if challenge is None:
        raise NotFound("Challenge not found")
    now = utcnow()
    if challenge.used_at is not None or challenge.expires_at <= now:
        raise ValidationFailed("Challenge expired or already used", code="CHALLENGE_EXPIRED")
    network = await db.get(Network, challenge.network_id)
    assert network is not None
    challenge.used_at = now  # single use, whatever the outcome
    ok = verify_ownership(network.chain, challenge.address, challenge.message, body.signature)
    updated = 0
    if ok:
        rows = (
            await db.scalars(
                select(WalletAddress).where(
                    WalletAddress.user_id == user.id,
                    WalletAddress.network_id == network.id,
                    WalletAddress.address == challenge.address,
                )
            )
        ).all()
        for row in rows:
            row.verified_at = now
            updated += 1
    audit(
        db,
        "wallet.address_ownership",
        request=request,
        actor_id=user.id,
        outcome="success" if ok else "failure",
        target_type="address",
        target_id=challenge.address,
    )
    await db.commit()
    if not ok:
        raise ValidationFailed("Signature does not match the address", code="INVALID_SIGNATURE")
    return VerifyOut(verified=True, addresses_updated=updated)
