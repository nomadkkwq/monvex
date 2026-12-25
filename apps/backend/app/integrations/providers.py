"""Contracts for partners that are not connected yet: fiat on/off-ramp, cards, Apple/Google Pay, bank transfers,
exchange, KYC and push delivery.

Nothing in the application implements or calls these. They fix the shape of a future adapter, so that connecting a
partner means writing one class, and they carry the rules every adapter has to follow (see docs/INTEGRATIONS.md):

* the server never receives a seed phrase or private key, and never signs or holds the user's coins;
* card and wallet payment data goes from the device to the partner; this API sees only the partner's opaque ids;
* every call that can move money takes an idempotency key, and money is counted in integer minor or base units;
* a result is final only when the partner's signed webhook, or a request to the partner, confirms it;
* a failure of the partner raises ``ProviderUnavailable`` and is never replaced by an invented answer.
"""

from __future__ import annotations

from collections.abc import Mapping
from dataclasses import dataclass
from datetime import datetime
from enum import StrEnum
from typing import Protocol


class OrderStatus(StrEnum):
    CREATED = "created"
    ACTION_REQUIRED = "action_required"  # KYC, 3-D Secure, or a transfer the user has to make
    PROCESSING = "processing"
    COMPLETED = "completed"
    FAILED = "failed"
    REFUNDED = "refunded"


@dataclass(frozen=True, slots=True)
class FiatAmount:
    minor_units: int  # cents
    currency: str  # ISO 4217


@dataclass(frozen=True, slots=True)
class CryptoAmount:
    base_units: int
    asset_id: str


@dataclass(frozen=True, slots=True)
class ProviderOrder:
    provider_id: str
    status: OrderStatus
    # A page or SDK token of the partner. Must not be logged.
    client_action: str | None = None
    tx_hash: str | None = None


@dataclass(frozen=True, slots=True)
class RampQuote:
    provider_id: str
    fiat: FiatAmount
    crypto: CryptoAmount
    fee: FiatAmount
    expires_at: datetime


class WebhookVerifier(Protocol):
    def verify(self, headers: Mapping[str, str], body: bytes) -> ProviderOrder:
        """Checks the partner's signature and timestamp over the raw body before parsing it. Raises when invalid."""
        ...


class OnRampProvider(WebhookVerifier, Protocol):
    async def quote(self, fiat: FiatAmount, asset_id: str) -> RampQuote: ...

    async def create_order(self, quote_id: str, receive_address: str, idempotency_key: str) -> ProviderOrder:
        """Coins are delivered by the partner to the user's own address."""
        ...

    async def order(self, provider_id: str) -> ProviderOrder: ...


class OffRampProvider(WebhookVerifier, Protocol):
    async def quote(self, crypto: CryptoAmount, currency: str) -> RampQuote: ...

    async def create_order(self, quote_id: str, payout_method_id: str, idempotency_key: str) -> ProviderOrder:
        """The user sends the coins to the partner from the app, signing on the device."""
        ...

    async def order(self, provider_id: str) -> ProviderOrder: ...


class CardPaymentProvider(WebhookVerifier, Protocol):
    """Cards, Apple Pay and Google Pay. ``payment_token`` is produced by the partner's SDK on the device."""

    async def charge(self, amount: FiatAmount, payment_token: str, idempotency_key: str) -> ProviderOrder: ...

    async def refund(self, provider_id: str, amount: FiatAmount, idempotency_key: str) -> ProviderOrder: ...


class BankTransferProvider(WebhookVerifier, Protocol):
    async def create_transfer(self, amount: FiatAmount, beneficiary_id: str, idempotency_key: str) -> ProviderOrder: ...

    async def order(self, provider_id: str) -> ProviderOrder: ...


@dataclass(frozen=True, slots=True)
class SwapTransaction:
    """An unsigned transaction. The device decodes and checks it against the quote, then signs it."""

    network_id: str
    to_address: str
    data: str
    value: int
    minimum_received: CryptoAmount
    expires_at: datetime


class ExchangeProvider(Protocol):
    async def build_swap(
        self, give: CryptoAmount, receive_asset_id: str, from_address: str, max_slippage_bps: int
    ) -> SwapTransaction: ...


class KycStatus(StrEnum):
    NOT_STARTED = "not_started"
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"


class KycProvider(Protocol):
    """Documents go from the device to the partner. Only the applicant id and the status are stored here."""

    async def start(self, user_reference: str) -> tuple[str, str]:
        """Returns the applicant id and a short-lived token for the partner's SDK."""
        ...

    async def status(self, applicant_id: str) -> KycStatus: ...

    def verify_webhook(self, headers: Mapping[str, str], body: bytes) -> tuple[str, KycStatus]: ...


class PushProvider(Protocol):
    async def send(self, token: str, title: str, body: str) -> bool:
        """False when the token is no longer valid and must be deleted. No amounts or addresses in the text."""
        ...
