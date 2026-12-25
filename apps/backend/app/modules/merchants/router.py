"""Merchant accounts, API keys and the server-to-server merchant API."""

from __future__ import annotations

import uuid
from datetime import datetime
from typing import Annotated

from fastapi import APIRouter, Depends, Header, Request, Response, status
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, EmailStr, Field, HttpUrl, field_validator
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError

from app.core.deps import DbDep, IdempotencyKeyDep, ModeDep, SettingsDep, UserDep
from app.core.errors import Conflict, NotFound, Unauthorized
from app.core.idempotency import run_idempotent
from app.core.rate_limit import rate_limit
from app.core.security import hash_token, new_opaque_token
from app.db.models import Asset, Merchant, MerchantApiKey, User, UserStatus
from app.db.types import utcnow
from app.modules.audit.service import audit
from app.modules.payment_requests import service as pr_service
from app.modules.payment_requests.schemas import PaymentRequestCreate, PaymentRequestOut

router = APIRouter(prefix="/merchants", tags=["merchants"])
api_router = APIRouter(prefix="/merchant-api", tags=["merchant API"])

MAX_KEYS = 5


class MerchantIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str = Field(min_length=2, max_length=80)
    website: HttpUrl | None = None
    support_email: EmailStr | None = None

    @field_validator("website")
    @classmethod
    def _fits(cls, value: HttpUrl | None) -> HttpUrl | None:
        if value is not None and len(str(value)) > 200:  # measured after encoding, as it is stored
            raise ValueError("website address must be at most 200 characters")
        return value


class MerchantOut(BaseModel):
    id: uuid.UUID
    name: str
    website: str | None
    support_email: str | None
    status: str
    created_at: datetime


class ApiKeyIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    label: str = Field(min_length=1, max_length=64)


class ApiKeyOut(BaseModel):
    id: uuid.UUID
    label: str
    prefix: str
    created_at: datetime
    last_used_at: datetime | None
    revoked_at: datetime | None


class ApiKeyCreated(ApiKeyOut):
    secret: str = Field(description="Shown once. Store it in your server's secret manager; never in a browser or app.")


def _out(m: Merchant) -> MerchantOut:
    return MerchantOut(
        id=m.id, name=m.name, website=m.website, support_email=m.support_email, status=m.status, created_at=m.created_at
    )


def _key_out(k: MerchantApiKey) -> ApiKeyOut:
    return ApiKeyOut(
        id=k.id,
        label=k.label,
        prefix=k.prefix,
        created_at=k.created_at,
        last_used_at=k.last_used_at,
        revoked_at=k.revoked_at,
    )


async def _my_merchant(db: DbDep, user_id: uuid.UUID) -> Merchant:
    merchant = await db.scalar(select(Merchant).where(Merchant.owner_user_id == user_id))
    if merchant is None:
        raise NotFound("No merchant profile", code="NO_MERCHANT")
    return merchant


@router.post("", response_model=MerchantOut, status_code=status.HTTP_201_CREATED)
async def create_merchant(body: MerchantIn, user: UserDep, request: Request, db: DbDep) -> MerchantOut:
    if await db.scalar(select(Merchant.id).where(Merchant.owner_user_id == user.id)):
        raise Conflict("Merchant profile already exists", code="MERCHANT_EXISTS")
    merchant = Merchant(
        owner_user_id=user.id,
        name=body.name,
        website=str(body.website) if body.website else None,
        support_email=str(body.support_email) if body.support_email else None,
    )
    db.add(merchant)
    try:
        await db.flush()
    except IntegrityError as exc:  # a parallel request created it first
        await db.rollback()
        raise Conflict("Merchant profile already exists", code="MERCHANT_EXISTS") from exc
    audit(db, "merchant.created", request=request, actor_id=user.id, target_type="merchant", target_id=merchant.id)
    await db.commit()
    return _out(merchant)


@router.get("/me", response_model=MerchantOut)
async def get_merchant(user: UserDep, db: DbDep) -> MerchantOut:
    return _out(await _my_merchant(db, user.id))


@router.put("/me", response_model=MerchantOut)
async def update_merchant(body: MerchantIn, user: UserDep, db: DbDep) -> MerchantOut:
    merchant = await _my_merchant(db, user.id)
    merchant.name = body.name
    merchant.website = str(body.website) if body.website else None
    merchant.support_email = str(body.support_email) if body.support_email else None
    await db.commit()
    return _out(merchant)


@router.get("/me/api-keys", response_model=list[ApiKeyOut])
async def list_keys(user: UserDep, db: DbDep) -> list[ApiKeyOut]:
    merchant = await _my_merchant(db, user.id)
    rows = (
        await db.scalars(
            select(MerchantApiKey)
            .where(MerchantApiKey.merchant_id == merchant.id)
            .order_by(MerchantApiKey.created_at.desc())
        )
    ).all()
    return [_key_out(k) for k in rows]


@router.post("/me/api-keys", response_model=ApiKeyCreated, status_code=status.HTTP_201_CREATED)
async def create_key(body: ApiKeyIn, user: UserDep, request: Request, db: DbDep) -> ApiKeyCreated:
    merchant = await _my_merchant(db, user.id)
    await db.execute(select(Merchant.id).where(Merchant.id == merchant.id).with_for_update(key_share=True))
    active = await db.scalar(
        select(func.count())
        .select_from(MerchantApiKey)
        .where(MerchantApiKey.merchant_id == merchant.id, MerchantApiKey.revoked_at.is_(None))
    )
    if (active or 0) >= MAX_KEYS:
        raise Conflict("API key limit reached", code="API_KEY_LIMIT")
    secret = new_opaque_token("mvx_sk_")
    key = MerchantApiKey(merchant_id=merchant.id, label=body.label, prefix=secret[:12], key_hash=hash_token(secret))
    db.add(key)
    await db.flush()
    audit(db, "merchant.api_key_created", request=request, actor_id=user.id, target_type="api_key", target_id=key.id)
    await db.commit()
    return ApiKeyCreated(**_key_out(key).model_dump(), secret=secret)


@router.delete("/me/api-keys/{key_id}", status_code=status.HTTP_204_NO_CONTENT)
async def revoke_key(key_id: uuid.UUID, user: UserDep, request: Request, db: DbDep) -> Response:
    merchant = await _my_merchant(db, user.id)
    key = await db.scalar(
        select(MerchantApiKey).where(MerchantApiKey.id == key_id, MerchantApiKey.merchant_id == merchant.id)
    )
    if key is None:
        raise NotFound("API key not found")
    if key.revoked_at is None:
        key.revoked_at = utcnow()
        audit(
            db, "merchant.api_key_revoked", request=request, actor_id=user.id, target_type="api_key", target_id=key.id
        )
        await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ------------------------------------------------------------------------------------------ server-to-server API


async def merchant_from_key(db: DbDep, x_api_key: Annotated[str | None, Header(alias="X-API-Key")] = None) -> Merchant:
    if not x_api_key or not x_api_key.startswith("mvx_sk_"):
        raise Unauthorized("Merchant API key required")
    key = await db.scalar(select(MerchantApiKey).where(MerchantApiKey.key_hash == hash_token(x_api_key)))
    if key is None or key.revoked_at is not None:
        raise Unauthorized("Invalid API key")
    merchant = await db.get(Merchant, key.merchant_id)
    owner = await db.get(User, merchant.owner_user_id) if merchant else None
    if merchant is None or merchant.status != "active" or owner is None or owner.status != UserStatus.ACTIVE:
        raise Unauthorized("Merchant disabled")
    key.last_used_at = utcnow()
    return merchant


MerchantDep = Annotated[Merchant, Depends(merchant_from_key)]


@api_router.post(
    "/payment-requests",
    response_model=PaymentRequestOut,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(rate_limit("merchant.create", 120))],
)
async def merchant_create_payment_request(
    body: PaymentRequestCreate,
    request: Request,
    merchant: MerchantDep,
    mode: ModeDep,
    db: DbDep,
    settings: SettingsDep,
    key: IdempotencyKeyDep,
) -> JSONResponse:
    async def handler() -> tuple[int, PaymentRequestOut]:
        return 201, await pr_service.create(db, settings, merchant.owner_user_id, mode, body, merchant=merchant)

    return await run_idempotent(
        db,
        scope=f"merchant:{merchant.id}",
        key=key,
        request=request,
        payload={"mode": mode.value, **body.model_dump()},
        handler=handler,
    )


@api_router.get("/payment-requests/{public_id}", response_model=PaymentRequestOut)
async def merchant_get_payment_request(public_id: str, merchant: MerchantDep, db: DbDep) -> PaymentRequestOut:
    pr = await pr_service.get_public(db, public_id)
    if pr.merchant_id != merchant.id:
        raise NotFound("Payment request not found")
    asset = await db.get(Asset, pr.asset_id)
    assert asset is not None
    await db.commit()  # persists last_used_at
    return pr_service.to_out(pr, asset)
