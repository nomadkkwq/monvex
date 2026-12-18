"""DEMO / TESTNET / PRODUCTION separation on the server.

PRODUCTION is refused unless the deployment explicitly enables it *and* every blocker is closed. The list mirrors the
mobile app's ``productionBlockers()`` so both sides explain the same reasons.
"""

from __future__ import annotations

from enum import StrEnum

from app.core.config import AppMode, Settings


class ProductionBlocker(StrEnum):
    MODE_NOT_ENABLED = "mode_not_enabled"
    MAINNET_CONFIG = "mainnet_config"
    LICENSED_PARTNERS = "licensed_partners"
    SECURITY_AUDIT = "security_audit"
    LEGAL = "legal"


def production_blockers(settings: Settings) -> list[ProductionBlocker]:
    blockers: list[ProductionBlocker] = []
    if AppMode.PRODUCTION not in settings.enabled_modes:
        blockers.append(ProductionBlocker.MODE_NOT_ENABLED)
    if not settings.production_mainnet_configured:
        blockers.append(ProductionBlocker.MAINNET_CONFIG)
    if not settings.production_partners_configured:
        blockers.append(ProductionBlocker.LICENSED_PARTNERS)
    if not settings.production_security_audit_passed:
        blockers.append(ProductionBlocker.SECURITY_AUDIT)
    if not settings.production_legal_approved:
        blockers.append(ProductionBlocker.LEGAL)
    return blockers


def is_mode_available(mode: AppMode, settings: Settings) -> bool:
    if mode is AppMode.PRODUCTION:
        return not production_blockers(settings)
    return mode in settings.enabled_modes


def available_modes(settings: Settings) -> list[AppMode]:
    return [mode for mode in AppMode if is_mode_available(mode, settings)]
