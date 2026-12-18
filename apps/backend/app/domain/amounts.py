"""Exact conversions between decimal strings and on-chain base units. Floats are never involved."""

from __future__ import annotations

import re

_AMOUNT = re.compile(r"^(?P<int>\d{1,40})(?:\.(?P<frac>\d{1,36}))?$")


class AmountError(ValueError):
    pass


def to_base_units(value: str, decimals: int) -> int:
    match = _AMOUNT.match(value.strip())
    if not match:
        raise AmountError("format")
    frac = match.group("frac") or ""
    if len(frac) > decimals:
        raise AmountError("too_many_decimals")
    return int(match.group("int") + frac.ljust(decimals, "0"))


def from_base_units(value: int, decimals: int) -> str:
    negative = value < 0
    value = abs(value)
    base = 10**decimals
    integer, fraction = divmod(value, base)
    frac = str(fraction).rjust(decimals, "0").rstrip("0") if decimals else ""
    text = f"{integer}.{frac}" if frac else str(integer)
    return f"-{text}" if negative else text
