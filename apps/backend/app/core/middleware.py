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


def has_unstorable_text(value: Any) -> bool:
    """NUL characters and lone surrogates: valid in JSON, but PostgreSQL text columns cannot hold them."""
    if isinstance(value, str):
        return "\x00" in value or any("\ud800" <= c <= "\udfff" for c in value)
    if isinstance(value, dict):
        return any(has_unstorable_text(k) or has_unstorable_text(v) for k, v in value.items())
    if isinstance(value, list):
        return any(has_unstorable_text(v) for v in value)
    return False


def _error(code: str, message: str, request_id: str | None, *, retryable: bool = False, **extra: Any) -> dict[str, Any]:
    return {"error": {"code": code, "message": message, "retryable": retryable, "request_id": request_id, **extra}}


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

        started = False

        async def send_wrapper(message: Message) -> None:
            nonlocal started
            if message["type"] == "http.response.start":
                started = True
                headers = MutableHeaders(scope=message)
                headers["x-request-id"] = request_id
                for name, value in self.SECURITY_HEADERS:
                    if name == "cache-control" and name in headers:
                        continue
                    headers.setdefault(name, value)
                if self.hsts:
                    headers.setdefault("strict-transport-security", "max-age=63072000; includeSubDomains")
            await send(message)

        try:
            await self.app(scope, receive, send_wrapper)
        except Exception:
            if started:
                raise
            # Answered here, inside the CORS middleware: Starlette's own handler sits outside it, and a browser
            # reports a response without CORS headers as a network failure.
            logging.getLogger("monvex.errors").exception("unhandled error", extra={"request_id": request_id})
            for part in _json_response(
                500, _error("INTERNAL_ERROR", "Internal server error", request_id, retryable=True), None
            ):
                await send_wrapper(part)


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
        if scope["type"] != "http" or scope["method"] == "OPTIONS":
            await self.app(scope, receive, send)
            return

        request_id = scope.get("state", {}).get("request_id")

        async def reject(status: int, body: dict[str, Any]) -> None:
            for part in _json_response(status, body, request_id):
                await send(part)

        invalid = _error("VALIDATION_ERROR", "Request contains characters that are not allowed", request_id)
        if "\x00" in scope.get("path", "") or b"%00" in scope.get("query_string", b""):
            await reject(422, invalid)
            return
        if scope["method"] in ("GET", "HEAD"):
            await self.app(scope, receive, send)
            return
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
                await reject(413, _error("PAYLOAD_TOO_LARGE", "Request body too large", request_id))
                return
            chunks.append(body)
            more = message.get("more_body", False)
        raw = b"".join(chunks)

        if raw:  # whatever the content type says: a missing one must not get a phrase past the guard
            try:
                parsed = json.loads(raw)
                field = find_forbidden_field(parsed)
                unstorable = has_unstorable_text(parsed)
            except RecursionError:
                await reject(422, _error("VALIDATION_ERROR", "Request body is nested too deeply", request_id))
                return
            except ValueError:
                field, unstorable = None, False  # FastAPI will answer with a validation error
            if field:
                log.warning(
                    "forbidden field rejected",
                    extra={"field_path": field, "request_id": request_id, "path": scope.get("path")},
                )
                text = "Secret wallet material must never be sent to the server"
                await reject(400, _error("FORBIDDEN_FIELD", text, request_id, details={"field": field}))
                return
            if unstorable:
                await reject(422, invalid)
                return

        replayed = False

        async def replay() -> Message:
            nonlocal replayed
            if not replayed:
                replayed = True
                return {"type": "http.request", "body": raw, "more_body": False}
            return await receive()

        await self.app(scope, replay, send)
