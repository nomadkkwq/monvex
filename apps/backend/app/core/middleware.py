"""ASGI middleware: request ids, security headers and the secret-material body guard.

Implemented as plain ASGI (not ``BaseHTTPMiddleware``) so the request body can be inspected once and replayed to the
application without breaking streaming or background tasks.
"""

from __future__ import annotations

import json
import logging
import re
import uuid
from collections.abc import Iterable
from typing import Any

from starlette.datastructures import MutableHeaders
from starlette.types import ASGIApp, Message, Receive, Scope, Send

log = logging.getLogger("monvex.guard")

_REQUEST_ID = re.compile(r"^[A-Za-z0-9._-]{8,64}$")

# Field names that can only mean secret wallet material. Compared after lower-casing and removing "_" / "-".
FORBIDDEN_FIELDS = frozenset(
    {
        "mnemonic",
        "seed",
        "seedphrase",
        "recoveryphrase",
        "secretphrase",
        "privatekey",
        "privkey",
        "xprv",
        "extendedprivatekey",
        "secretkey",
        "pin",
        "pincode",
        "pinhash",
        "keystore",
        "wif",
    }
)


def _normalize(key: str) -> str:
    return key.lower().replace("_", "").replace("-", "")


def find_forbidden_field(value: Any, path: str = "$") -> str | None:
    if isinstance(value, dict):
        for key, child in value.items():
            here = f"{path}.{key}"
            if _normalize(str(key)) in FORBIDDEN_FIELDS:
                return here
            found = find_forbidden_field(child, here)
            if found:
                return found
    elif isinstance(value, list):
        for i, child in enumerate(value):
            found = find_forbidden_field(child, f"{path}[{i}]")
            if found:
                return found
    return None


def _json_response(status: int, body: dict[str, Any], request_id: str | None) -> tuple[Message, Message]:
    raw = json.dumps(body).encode()
    headers = [(b"content-type", b"application/json"), (b"content-length", str(len(raw)).encode())]
    if request_id:
        headers.append((b"x-request-id", request_id.encode()))
    return (
        {"type": "http.response.start", "status": status, "headers": headers},
        {"type": "http.response.body", "body": raw},
    )


class RequestContextMiddleware:
    """Assigns ``X-Request-Id`` (client-supplied if well-formed) and adds security headers to every response."""

    SECURITY_HEADERS: Iterable[tuple[str, str]] = (
        ("x-content-type-options", "nosniff"),
        ("x-frame-options", "DENY"),
        ("referrer-policy", "no-referrer"),
        ("cache-control", "no-store"),
        ("permissions-policy", "camera=(), microphone=(), geolocation=()"),
        ("cross-origin-opener-policy", "same-origin"),
    )

    def __init__(self, app: ASGIApp, *, hsts: bool = False) -> None:
        self.app = app
        self.hsts = hsts

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        incoming = dict(scope.get("headers") or []).get(b"x-request-id", b"").decode("latin-1")
        request_id = incoming if _REQUEST_ID.match(incoming) else uuid.uuid4().hex
        scope.setdefault("state", {})["request_id"] = request_id

        async def send_wrapper(message: Message) -> None:
            if message["type"] == "http.response.start":
                headers = MutableHeaders(scope=message)
                headers["x-request-id"] = request_id
                for name, value in self.SECURITY_HEADERS:
                    if name == "cache-control" and name in headers:
                        continue
                    headers.setdefault(name, value)
                if self.hsts:
                    headers.setdefault("strict-transport-security", "max-age=63072000; includeSubDomains")
            await send(message)

        await self.app(scope, receive, send_wrapper)


class BodyGuardMiddleware:
    """Rejects oversized bodies and any JSON body that contains secret wallet material.

    MONVEX is non-custodial: a request carrying a mnemonic, private key or PIN is a client bug or an attack. It is
    rejected with ``400 FORBIDDEN_FIELD`` *before* reaching any handler, and the field path (never the value) is
    logged.
    """

    def __init__(self, app: ASGIApp, *, max_body_bytes: int) -> None:
        self.app = app
        self.max_body_bytes = max_body_bytes

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http" or scope["method"] in ("GET", "HEAD", "OPTIONS", "DELETE"):
            await self.app(scope, receive, send)
            return

        request_id = scope.get("state", {}).get("request_id")
        chunks: list[bytes] = []
        size = 0
        more = True
        while more:
            message = await receive()
            if message["type"] == "http.disconnect":
                return
            body = message.get("body", b"")
            size += len(body)
            if size > self.max_body_bytes:
                start, end = _json_response(
                    413,
                    {
                        "error": {
                            "code": "PAYLOAD_TOO_LARGE",
                            "message": "Request body too large",
                            "retryable": False,
                            "request_id": request_id,
                        }
                    },
                    request_id,
                )
                await send(start)
                await send(end)
                return
            chunks.append(body)
            more = message.get("more_body", False)
        raw = b"".join(chunks)

        content_type = dict(scope.get("headers") or []).get(b"content-type", b"").decode("latin-1")
        if raw and "json" in content_type:
            try:
                parsed = json.loads(raw)
            except (ValueError, UnicodeDecodeError):
                parsed = None  # FastAPI will answer with a validation error
            field = find_forbidden_field(parsed) if parsed is not None else None
            if field:
                log.warning(
                    "forbidden field rejected",
                    extra={"field_path": field, "request_id": request_id, "path": scope.get("path")},
                )
                start, end = _json_response(
                    400,
                    {
                        "error": {
                            "code": "FORBIDDEN_FIELD",
                            "message": "Secret wallet material must never be sent to the server",
                            "retryable": False,
                            "request_id": request_id,
                            "details": {"field": field},
                        }
                    },
                    request_id,
                )
                await send(start)
                await send(end)
                return

        replayed = False

        async def replay() -> Message:
            nonlocal replayed
            if not replayed:
                replayed = True
                return {"type": "http.request", "body": raw, "more_body": False}
            return await receive()

        await self.app(scope, replay, send)
