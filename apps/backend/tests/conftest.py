"""Test harness.

By default the suite runs against a throw-away SQLite file. Set ``MONVEX_TEST_DATABASE_URL`` (e.g.
``postgresql+asyncpg://postgres@localhost:5432/monvex_test``) to run the same tests against PostgreSQL.
Chain and market providers are replaced with in-memory fakes: tests never touch a real network.
"""

from __future__ import annotations

import os
import tempfile
import uuid
from collections.abc import AsyncIterator
from pathlib import Path
from typing import Any

# The suite drops every table of its database, so it must never be pointed at a real one.
_test_url = os.environ.get("MONVEX_TEST_DATABASE_URL", "")
if _test_url and "test" not in _test_url.split("?")[0].rsplit("/", 1)[-1]:
    raise RuntimeError("MONVEX_TEST_DATABASE_URL must name a database with 'test' in its name: its tables are dropped")

_tmp = Path(tempfile.mkdtemp(prefix="monvex-tests-"))
os.environ["MONVEX_ENV"] = "test"
os.environ["MONVEX_DATABASE_URL"] = (
    os.environ.get("MONVEX_TEST_DATABASE_URL") or f"sqlite+aiosqlite:///{_tmp / 'test.db'}"
)
os.environ["MONVEX_JWT_SECRET"] = "test-secret-" + "x" * 40
os.environ["MONVEX_RATE_LIMIT_AUTH_PER_MINUTE"] = "1000"
# Tests of token reuse expect the strict answer; the retry window has its own tests.
os.environ["MONVEX_REFRESH_RETRY_SECONDS"] = "0"

import httpx  # noqa: E402
import pytest  # noqa: E402
from sqlalchemy import delete, insert  # noqa: E402

from app.core.config import get_settings  # noqa: E402
from app.core.rate_limit import MemoryRateLimitBackend, set_backend  # noqa: E402
from app.db.models import Asset, Base, Network  # noqa: E402
from app.db.session import dispose_engine, get_engine, init_engine  # noqa: E402
from app.domain.catalog import ASSETS, NETWORKS  # noqa: E402
from app.integrations.blockchain.base import AssetRef, ChainTx  # noqa: E402
from app.integrations.blockchain.gateway import ChainGateway, set_gateway  # noqa: E402
from app.integrations.market_data import PriceQuote, PriceSnapshot, set_market_provider  # noqa: E402
from app.main import create_app  # noqa: E402

ETH_ADDR = "0x9858EfFD232B4033E47d90003D41EC34EcaEda94"  # abandon … about, m/44'/60'/0'/0/0
TRON_ADDR = "TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH"  # abandon … about, m/44'/195'/0'/0/0
BTC_ADDR = "tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkl"  # abandon … about, m/84'/1'/0'/0/0
OTHER_ETH = "0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed"
NILE_USDT = "TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf"
PASSWORD = "correct-horse-battery-9"


class FakeChain:
    def __init__(self) -> None:
        self.txs: dict[str, ChainTx] = {}
        self.balances: dict[tuple[str, str], int] = {}
        self.fail = False

    async def get_transaction(self, tx_hash: str) -> ChainTx:
        from app.integrations.blockchain.base import ChainError

        if self.fail:
            raise ChainError("down")
        return self.txs.get(tx_hash.lower(), ChainTx.not_found())

    async def get_balance(self, address: str, asset: AssetRef) -> int:
        return self.balances.get((address, asset.id), 0)


class FakeMarket:
    def __init__(self) -> None:
        self.down = False

    async def prices(self) -> PriceSnapshot:
        from decimal import Decimal

        from app.core.errors import ProviderUnavailable

        if self.down:
            raise ProviderUnavailable()
        usd = {"ethereum": "2000", "tron": "0.2", "tether": "1", "bitcoin": "60000"}
        quotes = {
            k: PriceQuote(k, {"usd": Decimal(v), "eur": Decimal(v) * Decimal("0.9")}, Decimal("1.5"))
            for k, v in usd.items()
        }
        return PriceSnapshot(quotes=quotes, source="fake", as_of=0, synthetic=False)

    async def chart(self, coingecko_id: str, fiat: str, days: int) -> Any:
        from app.core.errors import ProviderUnavailable

        raise ProviderUnavailable()


@pytest.fixture(scope="session")
async def engine() -> AsyncIterator[Any]:
    init_engine(get_settings())
    eng = get_engine()
    async with eng.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)
        await conn.run_sync(Base.metadata.create_all)
    yield eng
    async with eng.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)
    await dispose_engine()


@pytest.fixture(autouse=True)
async def clean_db(engine: Any) -> AsyncIterator[None]:
    async with engine.begin() as conn:
        for table in reversed(Base.metadata.sorted_tables):
            await conn.execute(delete(table))
        await conn.execute(insert(Network), NETWORKS)
        await conn.execute(insert(Asset), ASSETS)
    set_backend(MemoryRateLimitBackend())
    yield


@pytest.fixture
def chain() -> FakeChain:
    fake = FakeChain()
    set_gateway(ChainGateway({"ethereum-sepolia": fake, "tron-nile": fake, "bitcoin-testnet4": fake}))
    return fake


@pytest.fixture
def market() -> FakeMarket:
    fake = FakeMarket()
    set_market_provider(fake)
    return fake


@pytest.fixture
async def client(engine: Any, chain: FakeChain, market: FakeMarket) -> AsyncIterator[httpx.AsyncClient]:
    app = create_app(get_settings())
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://test/v1") as c:
        yield c


async def register(client: httpx.AsyncClient, email: str | None = None, platform: str = "ios") -> dict[str, Any]:
    email = email or f"user-{uuid.uuid4().hex[:8]}@example.com"
    res = await client.post(
        "/auth/register",
        json={"email": email, "password": PASSWORD, "device": {"platform": platform, "name": "Test phone"}},
    )
    assert res.status_code == 201, res.text
    data: dict[str, Any] = res.json()
    data["email"] = email
    data["headers"] = {"Authorization": f"Bearer {data['access_token']}", "X-App-Mode": "TESTNET"}
    return data


def idem(headers: dict[str, str], key: str | None = None, mode: str | None = None) -> dict[str, str]:
    out = {**headers, "Idempotency-Key": key or uuid.uuid4().hex}
    if mode:
        out["X-App-Mode"] = mode
    return out
