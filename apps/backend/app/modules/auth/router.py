from __future__ import annotations

import uuid

from fastapi import APIRouter, Depends, Request, Response, status

from app.core.config import get_settings
from app.core.deps import DbDep, SettingsDep, UserDep
from app.core.rate_limit import rate_limit
from app.modules.auth import service
from app.modules.auth.schemas import LoginRequest, RefreshRequest, RegisterRequest, SessionOut, TokenPair

router = APIRouter(prefix="/auth", tags=["auth"])

_auth_limit = rate_limit("auth", lambda: get_settings().rate_limit_auth_per_minute)


@router.post(
    "/register", response_model=TokenPair, status_code=status.HTTP_201_CREATED, dependencies=[Depends(_auth_limit)]
)
async def register(body: RegisterRequest, request: Request, db: DbDep, settings: SettingsDep) -> TokenPair:
    """Create a MONVEX account. The account is optional for the wallet itself and never holds keys."""
    return await service.register(db, settings, body, request)


@router.post("/login", response_model=TokenPair, dependencies=[Depends(_auth_limit)])
async def login(body: LoginRequest, request: Request, db: DbDep, settings: SettingsDep) -> TokenPair:
    return await service.login(db, settings, body, request)


@router.post("/refresh", response_model=TokenPair, dependencies=[Depends(_auth_limit)])
async def refresh(body: RefreshRequest, request: Request, db: DbDep, settings: SettingsDep) -> TokenPair:
    """Rotate the refresh token. The old one stops working; using it again revokes the session."""
    return await service.refresh(db, settings, body.refresh_token, request)


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
async def logout(user: UserDep, request: Request, db: DbDep) -> Response:
    await service.revoke_session(db, user.id, user.session_id, "logout", request)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/sessions", response_model=list[SessionOut])
async def sessions(user: UserDep, db: DbDep) -> list[SessionOut]:
    return await service.list_sessions(db, user.id, user.session_id)


@router.delete("/sessions/{session_id}", status_code=status.HTTP_204_NO_CONTENT)
async def revoke(session_id: uuid.UUID, user: UserDep, request: Request, db: DbDep) -> Response:
    await service.revoke_session(db, user.id, session_id, "revoked_by_user", request)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
