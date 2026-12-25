"""Health, readiness, environment and integration status."""

from __future__ import annotations

from fastapi import APIRouter, Query
from pydantic import BaseModel
from sqlalchemy import text

from app.core.config import AppMode
from app.core.deps import DbDep, SettingsDep
from app.core.errors import ProviderUnavailable
from app.core.modes import available_modes, production_blockers
from app.integrations.registry import INTEGRATIONS, integration_status

router = APIRouter(prefix="/system", tags=["system"])

API_VERSION = "1.0.0"


class Health(BaseModel):
    status: str


class EnvironmentOut(BaseModel):
    api_version: str
    environment: str
    available_modes: list[AppMode]
    production_blockers: list[str]
    custody: str = "non-custodial: keys and recovery phrases never reach this server"


class IntegrationOut(BaseModel):
    id: str
    name: str
    status: str
    requires_licensed_partner: bool


@router.get("/health", response_model=Health)
async def health() -> Health:
    return Health(status="ok")


@router.get("/ready", response_model=Health)
async def ready(db: DbDep) -> Health:
    try:
        await db.execute(text("select 1"))
    except Exception as exc:
        raise ProviderUnavailable("Database unavailable") from exc
    return Health(status="ready")


@router.get("/environment", response_model=EnvironmentOut)
async def environment(settings: SettingsDep) -> EnvironmentOut:
    return EnvironmentOut(
        api_version=API_VERSION,
        environment=settings.env,
        available_modes=available_modes(settings),
        production_blockers=[b.value for b in production_blockers(settings)],
    )


@router.get("/integrations", response_model=list[IntegrationOut])
async def integrations(settings: SettingsDep, mode: AppMode = Query(default=AppMode.TESTNET)) -> list[IntegrationOut]:
    """Which integrations work in a mode. ``NOT_CONFIGURED`` means the feature must show an unavailable state."""
    return [
        IntegrationOut(
            id=i.id,
            name=i.name,
            status=integration_status(i, mode, settings),
            requires_licensed_partner=i.requires_licensed_partner,
        )
        for i in INTEGRATIONS
    ]
