from __future__ import annotations

import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

_COMMON_PASSWORDS = {
    "password1234",
    "123456789012",
    "qwertyuiop12",
    "monvexmonvex",
    "passwordpassword",
    "1234567890ab",
    "iloveyou1234",
    "letmein12345",
    "admin1234567",
    "welcome12345",
}


class DeviceInfo(BaseModel):
    platform: Literal["ios", "android", "web"]
    name: str | None = Field(default=None, max_length=80)
    app_version: str | None = Field(default=None, max_length=32)


class RegisterRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    email: EmailStr
    password: str = Field(min_length=10, max_length=128)
    display_name: str | None = Field(default=None, max_length=80)
    device: DeviceInfo | None = None

    @field_validator("password")
    @classmethod
    def _strength(cls, value: str) -> str:
        if value.lower() in _COMMON_PASSWORDS or len(set(value)) < 5:
            raise ValueError("password is too common or too repetitive")
        return value


class LoginRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    email: EmailStr
    password: str = Field(min_length=1, max_length=128)
    device: DeviceInfo | None = None


class RefreshRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    refresh_token: str = Field(min_length=20, max_length=200)


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    email: str
    display_name: str | None
    role: str
    locale: str
    fiat_currency: str
    created_at: datetime


class TokenPair(BaseModel):
    token_type: Literal["bearer"] = "bearer"  # noqa: S105 - OAuth2 token type, not a secret
    access_token: str
    access_token_expires_at: datetime
    refresh_token: str
    refresh_token_expires_at: datetime
    session_id: uuid.UUID
    user: UserOut


class SessionOut(BaseModel):
    id: uuid.UUID
    platform: str | None
    device_name: str | None
    created_at: datetime
    last_used_at: datetime | None
    expires_at: datetime
    current: bool
