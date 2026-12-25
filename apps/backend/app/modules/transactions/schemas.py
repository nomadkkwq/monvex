from __future__ import annotations

import uuid
from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, Field

BaseUnitsStr = Field(pattern=r"^\d{1,78}$", description="Integer amount in base units (wei, sun, satoshi) as a string")


class TransactionCreate(BaseModel):
    """Report a transaction the device signed and broadcast. The server verifies it on-chain before confirming."""

    model_config = ConfigDict(extra="forbid")

    asset_id: str = Field(max_length=40)
    direction: Literal["out", "in", "self"] = "out"
    from_address: str = Field(min_length=10, max_length=100)
    to_address: str = Field(min_length=10, max_length=100)
    amount: str = BaseUnitsStr
    fee: str | None = Field(default=None, pattern=r"^\d{1,78}$")
    tx_hash: str = Field(min_length=10, max_length=130)
    note: str | None = Field(default=None, max_length=140)
    payment_request_id: str | None = Field(default=None, max_length=24, description="Public id of a payment request")


class TransactionEventOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    from_status: str | None
    to_status: str
    source: str
    details: dict[str, Any] | None
    created_at: datetime


class TransactionOut(BaseModel):
    id: uuid.UUID
    mode: str
    network_id: str
    asset_id: str
    symbol: str
    decimals: int
    direction: str
    from_address: str
    to_address: str
    amount: str
    amount_display: str
    fee: str | None
    fee_asset_id: str | None
    tx_hash: str
    status: str
    status_reason: str | None
    simulated: bool
    confirmations: int
    required_confirmations: int
    block_number: int | None
    explorer_url: str | None
    note: str | None
    created_at: datetime
    updated_at: datetime
    confirmed_at: datetime | None
    events: list[TransactionEventOut] | None = None
