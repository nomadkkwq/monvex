from __future__ import annotations

import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class PaymentRequestCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    asset_id: str = Field(max_length=40)
    receive_address: str = Field(min_length=10, max_length=100)
    amount: str = Field(pattern=r"^\d{1,30}(\.\d{1,18})?$", description="Decimal amount in asset units, e.g. '25.5'")
    memo: str | None = Field(default=None, max_length=140)
    external_reference: str | None = Field(default=None, max_length=64, description="Merchant order id")
    expires_in_seconds: int = Field(default=3600, ge=60)


class PaymentSubmit(BaseModel):
    model_config = ConfigDict(extra="forbid")

    tx_hash: str = Field(min_length=10, max_length=130)


class PaymentRequestOut(BaseModel):
    id: uuid.UUID
    public_id: str
    mode: str
    network_id: str
    asset_id: str
    symbol: str
    receive_address: str
    amount: str
    amount_display: str
    memo: str | None
    external_reference: str | None
    status: str
    simulated: bool
    expires_at: datetime
    paid_at: datetime | None
    paid_tx_hash: str | None
    pending_tx_hash: str | None
    merchant_id: uuid.UUID | None
    payment_link: str
    created_at: datetime


class PublicPaymentRequestOut(BaseModel):
    """What a payer may see. No owner identity beyond the merchant's public name."""

    public_id: str
    mode: str
    network_id: str
    network_name: str
    asset_id: str
    symbol: str
    decimals: int
    receive_address: str
    amount: str
    amount_display: str
    memo: str | None
    merchant_name: str | None
    status: str
    simulated: bool
    expires_at: datetime
    paid_at: datetime | None
    payment_link: str
    explorer_url: str | None
