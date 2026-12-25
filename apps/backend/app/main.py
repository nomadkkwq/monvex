"""FastAPI application factory."""

from __future__ import annotations

import contextlib
from collections.abc import AsyncIterator

from fastapi import APIRouter, Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.trustedhost import TrustedHostMiddleware

from app.core.config import Settings, get_settings
from app.core.errors import install_error_handlers
from app.core.logging import configure_logging
from app.core.middleware import BodyGuardMiddleware, RequestContextMiddleware
from app.core.rate_limit import RedisRateLimitBackend, rate_limit, set_backend
from app.db.session import dispose_engine, init_engine
from app.modules.admin.router import router as admin_router
from app.modules.assets.router import router as assets_router
from app.modules.auth.router import router as auth_router
from app.modules.blockchain.router import router as blockchain_router
from app.modules.exchange.router import router as exchange_router
from app.modules.market_data.router import router as market_router
from app.modules.merchants.router import api_router as merchant_api_router
from app.modules.merchants.router import router as merchants_router
from app.modules.notifications.router import router as notifications_router
from app.modules.payment_requests.router import public_router as public_pr_router
from app.modules.payment_requests.router import router as payment_requests_router
from app.modules.system.router import API_VERSION
from app.modules.system.router import router as system_router
from app.modules.transactions.router import router as transactions_router
from app.modules.users.router import router as users_router
from app.modules.wallets.router import router as wallets_router

DESCRIPTION = """
MONVEX API — accounts, wallet metadata, verified transaction records, payment requests, market data.

**Non-custodial.** Recovery phrases, private keys and PINs never reach this server: any request body containing
such fields is rejected with `400 FORBIDDEN_FIELD`. Transactions are signed on the user's device.

Conventions: `Authorization: Bearer <access token>`, `X-App-Mode: DEMO | TESTNET | PRODUCTION`,
`Idempotency-Key` on money-related POSTs, `X-Request-Id` echoed on every response, cursor pagination
(`?cursor=&limit=`), error envelope `{"error": {"code", "message", "retryable", "request_id", "details"}}`.
"""


def build_api_router() -> APIRouter:
    api = APIRouter()
    api.include_router(system_router)  # health checks must keep answering
    general_limit = rate_limit("default", lambda: get_settings().rate_limit_default_per_minute)
    for router in (
        auth_router,
        users_router,
        wallets_router,
        assets_router,
        transactions_router,
        blockchain_router,
        market_router,
        exchange_router,
        payment_requests_router,
        public_pr_router,
        merchants_router,
        merchant_api_router,
        notifications_router,
        admin_router,
    ):
        api.include_router(router, dependencies=[Depends(general_limit)])
    return api


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    if settings.env != "test":
        configure_logging("INFO")

    @contextlib.asynccontextmanager
    async def lifespan(_: FastAPI) -> AsyncIterator[None]:
        init_engine(settings)
        if settings.redis_url:
            set_backend(RedisRateLimitBackend(settings.redis_url))
        async with contextlib.AsyncExitStack() as stack:
            if settings.tx_poller_enabled:
                from app.workers.tx_poller import poller_task

                await stack.enter_async_context(poller_task(settings.tx_poller_interval_seconds))
            yield
        await dispose_engine()

    docs = settings.docs_enabled
    app = FastAPI(
        title=settings.app_name,
        version=API_VERSION,
        description=DESCRIPTION,
        lifespan=lifespan,
        openapi_url=f"{settings.api_prefix}/openapi.json" if docs else None,
        docs_url=f"{settings.api_prefix}/docs" if docs else None,
        redoc_url=f"{settings.api_prefix}/redoc" if docs else None,
    )
    install_error_handlers(app)
    # Order: last added = outermost. CORS must wrap everything so even guard rejections are readable by browsers.
    app.add_middleware(BodyGuardMiddleware, max_body_bytes=settings.max_body_bytes)
    app.add_middleware(RequestContextMiddleware, hsts=settings.env in ("staging", "production"))
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=False,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Idempotency-Key", "X-App-Mode", "X-Request-Id"],
        expose_headers=["X-Request-Id", "Retry-After", "Idempotent-Replayed"],
        max_age=600,
    )
    if settings.allowed_hosts:
        app.add_middleware(TrustedHostMiddleware, allowed_hosts=settings.allowed_hosts)
    app.include_router(build_api_router(), prefix=settings.api_prefix)
    return app
