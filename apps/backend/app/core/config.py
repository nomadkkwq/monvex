"""Application settings.

All configuration comes from environment variables prefixed with ``MONVEX_`` (or an ``.env`` file next to the
process). Secrets are typed as ``SecretStr`` so they never appear in ``repr()``/logs, and are never returned by any
API endpoint.
"""

from __future__ import annotations

from enum import StrEnum
from functools import lru_cache
from typing import Annotated, Literal

from pydantic import Field, SecretStr, field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict


class AppMode(StrEnum):
    """Financial environment a request belongs to. Records of different modes are never mixed."""

    DEMO = "DEMO"
    TESTNET = "TESTNET"
    PRODUCTION = "PRODUCTION"


Environment = Literal["development", "test", "staging", "production"]

_INSECURE_SECRETS = {"", "change-me", "changeme", "secret", "dev-secret"}


def _split_csv(value: object) -> object:
    if isinstance(value, str):
        return [item.strip() for item in value.split(",") if item.strip()]
    return value


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="MONVEX_", env_file=".env", extra="ignore")

    env: Environment = "development"
    app_name: str = "MONVEX API"
    api_prefix: str = "/v1"
    openapi_enabled: bool = True

    database_url: str = Field(description="SQLAlchemy async URL, e.g. postgresql+asyncpg://user@host/db")
    database_echo: bool = False
    redis_url: str | None = None

    jwt_secret: SecretStr
    jwt_issuer: str = "monvex-api"
    jwt_audience: str = "monvex-clients"
    access_token_ttl_seconds: int = Field(default=900, ge=60, le=3600)
    refresh_token_ttl_days: int = Field(default=30, ge=1, le=90)

    cors_origins: Annotated[list[str], NoDecode] = ["http://localhost:3000"]
    trust_proxy_headers: bool = False
    max_body_bytes: int = 64 * 1024

    enabled_modes: Annotated[list[AppMode], NoDecode] = [AppMode.DEMO, AppMode.TESTNET]
    # PRODUCTION stays refused while any of these is false (see core/modes.py).
    production_mainnet_configured: bool = False
    production_partners_configured: bool = False
    production_security_audit_passed: bool = False
    production_legal_approved: bool = False

    eth_sepolia_rpc_urls: Annotated[list[str], NoDecode] = ["https://ethereum-sepolia-rpc.publicnode.com"]
    tron_nile_api_url: str = "https://nile.trongrid.io"
    trongrid_api_key: SecretStr | None = None
    btc_testnet_esplora_urls: Annotated[list[str], NoDecode] = ["https://mempool.space/testnet4/api"]
    chain_http_timeout_seconds: float = 12.0

    coingecko_api_url: str = "https://api.coingecko.com/api/v3"
    coingecko_api_key: SecretStr | None = None
    market_cache_ttl_seconds: int = 60

    tx_poller_enabled: bool = False
    tx_poller_interval_seconds: int = 20
    payment_request_max_ttl_seconds: int = 7 * 24 * 3600

    rate_limit_auth_per_minute: int = 10
    rate_limit_default_per_minute: int = 240

    @field_validator("cors_origins", "eth_sepolia_rpc_urls", "btc_testnet_esplora_urls", "enabled_modes", mode="before")
    @classmethod
    def _csv(cls, value: object) -> object:
        return _split_csv(value)

    @model_validator(mode="after")
    def _check_secrets(self) -> Settings:
        secret = self.jwt_secret.get_secret_value()
        if self.env in ("staging", "production"):
            if secret.lower() in _INSECURE_SECRETS or len(secret) < 32:
                raise ValueError("MONVEX_JWT_SECRET must be a random value of at least 32 characters outside dev/test")
            if self.database_url.startswith("sqlite"):
                raise ValueError("SQLite is only allowed for development and tests; use PostgreSQL")
        return self

    @property
    def is_production_env(self) -> bool:
        return self.env == "production"


@lru_cache
def get_settings() -> Settings:
    return Settings()  # values come from the environment
