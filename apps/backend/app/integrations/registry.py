"""Integration availability per mode.

No provider for fiat on/off-ramp, Apple Pay, Google Pay, cards, bank transfers, exchange, KYC or push delivery is
contracted yet. Those report ``NOT_CONFIGURED`` outside DEMO; inside DEMO the ones with a simulation report ``DEMO``.
Nothing here ever reports ``READY`` without a real provider behind it.
"""

from __future__ import annotations

from dataclasses import dataclass
from enum import StrEnum

from app.core.config import AppMode, Settings


class IntegrationStatus(StrEnum):
    READY = "READY"
    DEMO = "DEMO"
    NOT_CONFIGURED = "NOT_CONFIGURED"


@dataclass(frozen=True, slots=True)
class Integration:
    id: str
    name: str
    demo_simulation: bool
    requires_licensed_partner: bool


INTEGRATIONS: tuple[Integration, ...] = (
    Integration("on_ramp", "Buy crypto with fiat", demo_simulation=True, requires_licensed_partner=True),
    Integration("off_ramp", "Sell crypto for fiat", demo_simulation=True, requires_licensed_partner=True),
    Integration("apple_pay", "Apple Pay", demo_simulation=True, requires_licensed_partner=True),
    Integration("google_pay", "Google Pay", demo_simulation=True, requires_licensed_partner=True),
    Integration("card_payments", "Card payments", demo_simulation=True, requires_licensed_partner=True),
    Integration("bank_transfers", "Bank transfers", demo_simulation=False, requires_licensed_partner=True),
    Integration("exchange", "Crypto exchange (swap)", demo_simulation=True, requires_licensed_partner=False),
    Integration("kyc", "Identity verification", demo_simulation=False, requires_licensed_partner=True),
    Integration(
        "push_delivery", "Push notifications (APNs / FCM)", demo_simulation=False, requires_licensed_partner=False
    ),
    Integration("market_data", "Market prices (CoinGecko)", demo_simulation=True, requires_licensed_partner=False),
    Integration(
        "chain_verification", "On-chain verification (testnets)", demo_simulation=False, requires_licensed_partner=False
    ),
)

# Integrations that have a real implementation in this code base.
_IMPLEMENTED_LIVE = {"market_data", "chain_verification"}


def integration_status(integration: Integration, mode: AppMode, settings: Settings) -> IntegrationStatus:
    if mode is AppMode.DEMO:
        return IntegrationStatus.DEMO if integration.demo_simulation else IntegrationStatus.NOT_CONFIGURED
    if integration.id in _IMPLEMENTED_LIVE and mode is AppMode.TESTNET:
        return IntegrationStatus.READY
    return IntegrationStatus.NOT_CONFIGURED
