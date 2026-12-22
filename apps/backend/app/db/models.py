"""ORM models.

Conventions: UUID primary keys for user-visible entities, append-only event tables for every status change of money-
related records (``*_events``), ``mode`` on every financial record so DEMO, TESTNET and PRODUCTION data never mix.
"""

from __future__ import annotations

import uuid
from datetime import datetime
from decimal import Decimal
from enum import StrEnum
from typing import Any

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    ForeignKey,
    Index,
    Integer,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    text,
)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship

from app.db.types import BaseUnits, BigIntPK, DecimalAmount, JSONType, UTCDateTime, utcnow


class Base(DeclarativeBase):
    pass


# ---------------------------------------------------------------------------------------------------- enumerations


class UserRole(StrEnum):
    USER = "user"
    ADMIN = "admin"


class UserStatus(StrEnum):
    ACTIVE = "active"
    DISABLED = "disabled"
    DELETED = "deleted"


class Chain(StrEnum):
    ETH = "eth"
    TRON = "tron"
    BTC = "btc"


class NetworkTier(StrEnum):
    TESTNET = "testnet"
    MAINNET = "mainnet"


class TxDirection(StrEnum):
    OUT = "out"
    IN = "in"
    SELF = "self"


class TxStatus(StrEnum):
    PENDING = "pending"  # reported / broadcast, not yet seen in a block
    CONFIRMED = "confirmed"  # verified on-chain with enough confirmations — only the chain verifier sets this
    FAILED = "failed"  # mined but reverted, or details did not match the chain
    DROPPED = "dropped"  # not found on-chain long after broadcast
    SIMULATED = "simulated"  # DEMO only — never a real blockchain transaction


class PaymentRequestStatus(StrEnum):
    OPEN = "open"
    PENDING_VERIFICATION = "pending_verification"
    PAID = "paid"
    EXPIRED = "expired"
    CANCELLED = "cancelled"
    SIMULATED_PAID = "simulated_paid"  # DEMO only


class QuoteStatus(StrEnum):
    QUOTED = "quoted"
    EXECUTED = "executed"
    EXPIRED = "expired"


# ---------------------------------------------------------------------------------------------------- users & auth


class User(Base):
    __tablename__ = "users"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    email: Mapped[str] = mapped_column(String(320), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    display_name: Mapped[str | None] = mapped_column(String(80))
    role: Mapped[str] = mapped_column(String(16), default=UserRole.USER)
    status: Mapped[str] = mapped_column(String(16), default=UserStatus.ACTIVE)
    locale: Mapped[str] = mapped_column(String(8), default="en")
    fiat_currency: Mapped[str] = mapped_column(String(3), default="USD")
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow, onupdate=utcnow)
    last_login_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    deleted_at: Mapped[datetime | None] = mapped_column(UTCDateTime)

    __table_args__ = (
        CheckConstraint("role in ('user','admin')", name="ck_users_role"),
        CheckConstraint("status in ('active','disabled','deleted')", name="ck_users_status"),
    )


class Device(Base):
    __tablename__ = "devices"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    platform: Mapped[str] = mapped_column(String(16))
    name: Mapped[str | None] = mapped_column(String(80))
    app_version: Mapped[str | None] = mapped_column(String(32))
    # Push delivery is NOT_CONFIGURED; the token is stored so delivery can be enabled without an app update.
    push_token: Mapped[str | None] = mapped_column(String(512))
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    last_seen_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    revoked_at: Mapped[datetime | None] = mapped_column(UTCDateTime)

    __table_args__ = (CheckConstraint("platform in ('ios','android','web')", name="ck_devices_platform"),)


class AuthSession(Base):
    """A signed-in device. The refresh token rotates on every use; presenting any earlier token again means it was
    copied (theft or replay), so the whole session is revoked. See :class:`UsedRefreshToken`."""

    __tablename__ = "auth_sessions"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    device_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("devices.id", ondelete="SET NULL"))
    refresh_token_hash: Mapped[str] = mapped_column(String(64), unique=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
    last_used_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    revoked_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    revoke_reason: Mapped[str | None] = mapped_column(String(32))
    ip: Mapped[str | None] = mapped_column(String(64))
    user_agent: Mapped[str | None] = mapped_column(String(256))

    device: Mapped[Device | None] = relationship(lazy="joined")


class UsedRefreshToken(Base):
    """Hashes of refresh tokens that were already exchanged. Deleted together with their session's lifetime."""

    __tablename__ = "used_refresh_tokens"

    token_hash: Mapped[str] = mapped_column(String(64), primary_key=True)
    session_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("auth_sessions.id", ondelete="CASCADE"), index=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)


# ---------------------------------------------------------------------------------------------------- catalogue


class Network(Base):
    __tablename__ = "networks"

    id: Mapped[str] = mapped_column(String(40), primary_key=True)  # e.g. "ethereum-sepolia"
    chain: Mapped[str] = mapped_column(String(8))
    name: Mapped[str] = mapped_column(String(64))
    tier: Mapped[str] = mapped_column(String(8))
    evm_chain_id: Mapped[int | None] = mapped_column(Integer)
    required_confirmations: Mapped[int] = mapped_column(Integer, default=1)
    explorer_tx_url: Mapped[str] = mapped_column(String(200))
    explorer_address_url: Mapped[str] = mapped_column(String(200))
    enabled: Mapped[bool] = mapped_column(Boolean, default=True)

    __table_args__ = (
        CheckConstraint("chain in ('eth','tron','btc')", name="ck_networks_chain"),
        CheckConstraint("tier in ('testnet','mainnet')", name="ck_networks_tier"),
    )


class Asset(Base):
    __tablename__ = "assets"

    id: Mapped[str] = mapped_column(String(40), primary_key=True)  # same ids as the mobile app, e.g. "usdt-nile"
    network_id: Mapped[str] = mapped_column(ForeignKey("networks.id"), index=True)
    symbol: Mapped[str] = mapped_column(String(12))
    name: Mapped[str] = mapped_column(String(64))
    decimals: Mapped[int] = mapped_column(Integer)
    kind: Mapped[str] = mapped_column(String(8))  # native | erc20 | trc20
    contract_address: Mapped[str | None] = mapped_column(String(64))
    coingecko_id: Mapped[str | None] = mapped_column(String(32))
    demo_only: Mapped[bool] = mapped_column(Boolean, default=False)
    enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    sort_order: Mapped[int] = mapped_column(Integer, default=0)

    network: Mapped[Network] = relationship(lazy="joined")

    __table_args__ = (
        CheckConstraint("kind in ('native','erc20','trc20')", name="ck_assets_kind"),
        CheckConstraint("decimals >= 0 and decimals <= 36", name="ck_assets_decimals"),
    )


# ---------------------------------------------------------------------------------------------------- wallets


class Wallet(Base):
    """Wallet *metadata* only. Public addresses; never phrases or keys."""

    __tablename__ = "wallets"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    label: Mapped[str] = mapped_column(String(64))
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    archived_at: Mapped[datetime | None] = mapped_column(UTCDateTime)

    addresses: Mapped[list[WalletAddress]] = relationship(
        back_populates="wallet", lazy="selectin", cascade="all, delete-orphan"
    )


class WalletAddress(Base):
    __tablename__ = "wallet_addresses"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    wallet_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("wallets.id", ondelete="CASCADE"), index=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    network_id: Mapped[str] = mapped_column(ForeignKey("networks.id"))
    address: Mapped[str] = mapped_column(String(100))
    derivation_path: Mapped[str | None] = mapped_column(String(40))
    verified_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)

    wallet: Mapped[Wallet] = relationship(back_populates="addresses")

    __table_args__ = (UniqueConstraint("user_id", "network_id", "address", name="uq_wallet_addresses_user_net_addr"),)


class AddressChallenge(Base):
    """One-time message the device signs to prove it controls an address (EIP-191 / TRON signMessageV2)."""

    __tablename__ = "address_challenges"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    network_id: Mapped[str] = mapped_column(ForeignKey("networks.id"))
    address: Mapped[str] = mapped_column(String(100))
    message: Mapped[str] = mapped_column(Text)
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
    used_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)


# ---------------------------------------------------------------------------------------------------- transactions


class TransactionRecord(Base):
    __tablename__ = "transactions"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    mode: Mapped[str] = mapped_column(String(12))
    network_id: Mapped[str] = mapped_column(ForeignKey("networks.id"))
    asset_id: Mapped[str] = mapped_column(ForeignKey("assets.id"))
    direction: Mapped[str] = mapped_column(String(8))
    from_address: Mapped[str] = mapped_column(String(100))
    to_address: Mapped[str] = mapped_column(String(100))
    amount: Mapped[int] = mapped_column(BaseUnits)
    fee: Mapped[int | None] = mapped_column(BaseUnits)
    fee_asset_id: Mapped[str | None] = mapped_column(ForeignKey("assets.id"))
    tx_hash: Mapped[str] = mapped_column(String(130))
    status: Mapped[str] = mapped_column(String(16), default=TxStatus.PENDING)
    status_reason: Mapped[str | None] = mapped_column(String(64))
    confirmations: Mapped[int] = mapped_column(Integer, default=0)
    block_number: Mapped[int | None] = mapped_column(BaseUnits)
    note: Mapped[str | None] = mapped_column(String(140))
    payment_request_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("payment_requests.id", ondelete="SET NULL"))
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow, onupdate=utcnow)
    confirmed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    last_checked_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    check_attempts: Mapped[int] = mapped_column(Integer, default=0)

    __table_args__ = (
        UniqueConstraint("user_id", "network_id", "tx_hash", "direction", name="uq_transactions_user_net_hash_dir"),
        CheckConstraint("mode in ('DEMO','TESTNET','PRODUCTION')", name="ck_transactions_mode"),
        CheckConstraint(
            "status in ('pending','confirmed','failed','dropped','simulated')", name="ck_transactions_status"
        ),
        CheckConstraint("direction in ('out','in','self')", name="ck_transactions_direction"),
        # A DEMO record can never claim to be a confirmed blockchain transaction and vice versa.
        CheckConstraint("(mode = 'DEMO') = (status = 'simulated')", name="ck_transactions_demo_simulated"),
        Index("ix_transactions_user_mode_created", "user_id", "mode", "created_at"),
        Index("ix_transactions_status", "status"),
    )


class TransactionEvent(Base):
    __tablename__ = "transaction_events"

    id: Mapped[int] = mapped_column(BigIntPK, primary_key=True, autoincrement=True)
    transaction_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("transactions.id", ondelete="CASCADE"), index=True)
    from_status: Mapped[str | None] = mapped_column(String(16))
    to_status: Mapped[str] = mapped_column(String(16))
    source: Mapped[str] = mapped_column(String(24))  # client | chain_verifier | system | demo
    details: Mapped[dict[str, Any] | None] = mapped_column(JSONType)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)


# ---------------------------------------------------------------------------------------------------- payments


class Merchant(Base):
    __tablename__ = "merchants"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    owner_user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), unique=True)
    name: Mapped[str] = mapped_column(String(80))
    website: Mapped[str | None] = mapped_column(String(200))
    support_email: Mapped[str | None] = mapped_column(String(320))
    status: Mapped[str] = mapped_column(String(16), default="active")
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow, onupdate=utcnow)


class MerchantApiKey(Base):
    __tablename__ = "merchant_api_keys"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    merchant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("merchants.id", ondelete="CASCADE"), index=True)
    label: Mapped[str] = mapped_column(String(64))
    prefix: Mapped[str] = mapped_column(String(16))
    key_hash: Mapped[str] = mapped_column(String(64), unique=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    last_used_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    revoked_at: Mapped[datetime | None] = mapped_column(UTCDateTime)


class PaymentRequest(Base):
    __tablename__ = "payment_requests"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    public_id: Mapped[str] = mapped_column(String(24), unique=True, index=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    merchant_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("merchants.id", ondelete="SET NULL"))
    mode: Mapped[str] = mapped_column(String(12))
    network_id: Mapped[str] = mapped_column(ForeignKey("networks.id"))
    asset_id: Mapped[str] = mapped_column(ForeignKey("assets.id"))
    receive_address: Mapped[str] = mapped_column(String(100))
    amount: Mapped[int] = mapped_column(BaseUnits)
    memo: Mapped[str | None] = mapped_column(String(140))
    external_reference: Mapped[str | None] = mapped_column(String(64))
    status: Mapped[str] = mapped_column(String(24), default=PaymentRequestStatus.OPEN)
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
    paid_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    pending_tx_hash: Mapped[str | None] = mapped_column(String(130))  # submitted, awaiting on-chain verification
    paid_tx_hash: Mapped[str | None] = mapped_column(String(130))  # verified on-chain
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow, onupdate=utcnow)

    __table_args__ = (
        CheckConstraint("mode in ('DEMO','TESTNET','PRODUCTION')", name="ck_payment_requests_mode"),
        CheckConstraint(
            "status in ('open','pending_verification','paid','expired','cancelled','simulated_paid')",
            name="ck_payment_requests_status",
        ),
        CheckConstraint("mode = 'DEMO' or status <> 'simulated_paid'", name="ck_payment_requests_demo_only_simulated"),
        CheckConstraint("mode <> 'DEMO' or status <> 'paid'", name="ck_payment_requests_demo_never_paid"),
        # One on-chain transaction settles at most one request.
        UniqueConstraint("network_id", "paid_tx_hash", name="uq_payment_requests_paid_tx"),
        Index("ix_payment_requests_user_mode_created", "user_id", "mode", "created_at", "id"),
        Index(
            "ix_payment_requests_active",
            "status",
            "updated_at",
            postgresql_where=text("status in ('open','pending_verification')"),
            sqlite_where=text("status in ('open','pending_verification')"),
        ),
    )


class PaymentRequestEvent(Base):
    __tablename__ = "payment_request_events"

    id: Mapped[int] = mapped_column(BigIntPK, primary_key=True, autoincrement=True)
    payment_request_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("payment_requests.id", ondelete="CASCADE"), index=True
    )
    from_status: Mapped[str | None] = mapped_column(String(24))
    to_status: Mapped[str] = mapped_column(String(24))
    source: Mapped[str] = mapped_column(String(24))
    details: Mapped[dict[str, Any] | None] = mapped_column(JSONType)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)


# ---------------------------------------------------------------------------------------------------- exchange


class ExchangeQuote(Base):
    __tablename__ = "exchange_quotes"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    mode: Mapped[str] = mapped_column(String(12))
    provider: Mapped[str] = mapped_column(String(32))
    simulated: Mapped[bool] = mapped_column(Boolean)
    from_asset_id: Mapped[str] = mapped_column(ForeignKey("assets.id"))
    to_asset_id: Mapped[str] = mapped_column(ForeignKey("assets.id"))
    amount_in: Mapped[int] = mapped_column(BaseUnits)
    amount_out: Mapped[int] = mapped_column(BaseUnits)
    fee: Mapped[int] = mapped_column(BaseUnits)
    rate: Mapped[Decimal] = mapped_column(DecimalAmount)
    status: Mapped[str] = mapped_column(String(12), default=QuoteStatus.QUOTED)
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)
    executed_at: Mapped[datetime | None] = mapped_column(UTCDateTime)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)

    __table_args__ = (CheckConstraint("mode = 'DEMO' or simulated = false", name="ck_exchange_quotes_sim_demo_only"),)


# ---------------------------------------------------------------------------------------------------- notifications


class Notification(Base):
    __tablename__ = "notifications"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    kind: Mapped[str] = mapped_column(String(32))
    title: Mapped[str] = mapped_column(String(120))
    body: Mapped[str] = mapped_column(String(500))
    data: Mapped[dict[str, Any] | None] = mapped_column(JSONType)
    mode: Mapped[str | None] = mapped_column(String(12))
    dedupe_key: Mapped[str | None] = mapped_column(String(128))
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    read_at: Mapped[datetime | None] = mapped_column(UTCDateTime)

    __table_args__ = (
        UniqueConstraint("user_id", "dedupe_key", name="uq_notifications_user_dedupe"),
        Index("ix_notifications_user_created", "user_id", "created_at"),
    )


class NotificationPreference(Base):
    __tablename__ = "notification_preferences"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    transactions: Mapped[bool] = mapped_column(Boolean, default=True)
    payment_requests: Mapped[bool] = mapped_column(Boolean, default=True)
    security: Mapped[bool] = mapped_column(Boolean, default=True)
    product_updates: Mapped[bool] = mapped_column(Boolean, default=False)


# ------------------------------------------------------------------------------------------------- audit & idempotency


class AuditEvent(Base):
    """Append-only. There is no API to update or delete audit events."""

    __tablename__ = "audit_events"

    id: Mapped[int] = mapped_column(BigIntPK, primary_key=True, autoincrement=True)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow, index=True)
    actor_type: Mapped[str] = mapped_column(String(16))  # user | admin | system | merchant_api | anonymous
    actor_id: Mapped[str | None] = mapped_column(String(64), index=True)
    action: Mapped[str] = mapped_column(String(64), index=True)
    outcome: Mapped[str] = mapped_column(String(8), default="success")
    target_type: Mapped[str | None] = mapped_column(String(32))
    target_id: Mapped[str | None] = mapped_column(String(64))
    request_id: Mapped[str | None] = mapped_column(String(64))
    ip: Mapped[str | None] = mapped_column(String(64))
    user_agent: Mapped[str | None] = mapped_column(String(256))
    details: Mapped[dict[str, Any] | None] = mapped_column(JSONType)


class IdempotencyRecord(Base):
    __tablename__ = "idempotency_records"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    scope: Mapped[str] = mapped_column(String(64))  # "user:<id>" or "merchant:<id>"
    key: Mapped[str] = mapped_column(String(64))
    method: Mapped[str] = mapped_column(String(8))
    path: Mapped[str] = mapped_column(String(200))
    request_hash: Mapped[str] = mapped_column(String(64))
    state: Mapped[str] = mapped_column(String(12), default="in_progress")
    response_status: Mapped[int | None] = mapped_column(Integer)
    response_body: Mapped[Any | None] = mapped_column(JSONType)
    created_at: Mapped[datetime] = mapped_column(UTCDateTime, default=utcnow)
    expires_at: Mapped[datetime] = mapped_column(UTCDateTime)

    __table_args__ = (UniqueConstraint("scope", "key", name="uq_idempotency_scope_key"),)
