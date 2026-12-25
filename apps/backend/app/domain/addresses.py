"""Address validation for the supported chains (pure functions, no I/O).

* Ethereum: 20-byte hex; mixed case must match EIP-55 (checksum via ``eth_utils``). Normalised to checksum form.
* TRON: Base58Check, 21 bytes, version byte 0x41.
* Bitcoin: SegWit bech32 (v0, BIP173) / bech32m (v1+, BIP350). The human-readable part must match the network tier
  (``tb`` testnet, ``bc`` mainnet) so mainnet addresses cannot be used on testnet records and vice versa.

The bech32 code is a port of the BIP173/BIP350 reference implementation (Pieter Wuille, MIT licence).
"""

from __future__ import annotations

import hashlib
import re
from dataclasses import dataclass
from typing import Literal

from eth_utils.address import to_checksum_address

AddressError = Literal["empty", "format", "checksum", "network"]

_B58_ALPHABET = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
_B58_INDEX = {c: i for i, c in enumerate(_B58_ALPHABET)}


@dataclass(frozen=True, slots=True)
class AddressCheck:
    ok: bool
    address: str | None = None
    error: AddressError | None = None


def _ok(address: str) -> AddressCheck:
    return AddressCheck(True, address=address)


def _err(error: AddressError) -> AddressCheck:
    return AddressCheck(False, error=error)


# -------------------------------------------------------------------------------------------- Ethereum

_ETH_RE = re.compile(r"^0x[0-9a-fA-F]{40}$")


def check_eth_address(value: str) -> AddressCheck:
    a = value.strip()
    if not a:
        return _err("empty")
    if not _ETH_RE.match(a):
        return _err("network") if check_tron_address(a).ok else _err("format")
    body = a[2:]
    checksummed = str(to_checksum_address(a))
    mixed = body != body.lower() and body != body.upper()
    if mixed and checksummed != a:
        return _err("checksum")
    return _ok(checksummed)


# -------------------------------------------------------------------------------------------- TRON

_TRON_RE = re.compile(r"^T[1-9A-HJ-NP-Za-km-z]{33}$")


def b58decode(value: str) -> bytes:
    num = 0
    for char in value:
        if char not in _B58_INDEX:
            raise ValueError("invalid base58 character")
        num = num * 58 + _B58_INDEX[char]
    raw = num.to_bytes((num.bit_length() + 7) // 8, "big") if num else b""
    leading = len(value) - len(value.lstrip("1"))
    return b"\x00" * leading + raw


def b58encode(data: bytes) -> str:
    num = int.from_bytes(data, "big")
    out = ""
    while num:
        num, rem = divmod(num, 58)
        out = _B58_ALPHABET[rem] + out
    leading = len(data) - len(data.lstrip(b"\x00"))
    return "1" * leading + out


def _double_sha256(data: bytes) -> bytes:
    return hashlib.sha256(hashlib.sha256(data).digest()).digest()


def b58check_decode(value: str) -> bytes:
    raw = b58decode(value)
    if len(raw) < 5:
        raise ValueError("too short")
    payload, checksum = raw[:-4], raw[-4:]
    if _double_sha256(payload)[:4] != checksum:
        raise ValueError("bad checksum")
    return payload


def b58check_encode(payload: bytes) -> str:
    return b58encode(payload + _double_sha256(payload)[:4])


def check_tron_address(value: str) -> AddressCheck:
    a = value.strip()
    if not a:
        return _err("empty")
    if not _TRON_RE.match(a):
        return _err("network") if _ETH_RE.match(a) else _err("format")
    try:
        payload = b58check_decode(a)
    except ValueError:
        return _err("checksum")
    if len(payload) != 21 or payload[0] != 0x41:
        return _err("format")
    return _ok(a)


def tron_address_from_evm_bytes(address20: bytes) -> str:
    return b58check_encode(b"\x41" + address20)


# -------------------------------------------------------------------------------------------- Bitcoin (BIP173/BIP350)

_CHARSET = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"
_BECH32_CONST = 1
_BECH32M_CONST = 0x2BC830A3


def _polymod(values: list[int]) -> int:
    generator = [0x3B6A57B2, 0x26508E6D, 0x1EA119FA, 0x3D4233DD, 0x2A1462B3]
    chk = 1
    for value in values:
        top = chk >> 25
        chk = (chk & 0x1FFFFFF) << 5 ^ value
        for i in range(5):
            chk ^= generator[i] if ((top >> i) & 1) else 0
    return chk


def _hrp_expand(hrp: str) -> list[int]:
    return [ord(x) >> 5 for x in hrp] + [0] + [ord(x) & 31 for x in hrp]


def _bech32_decode(bech: str) -> tuple[str, list[int], int] | None:
    if any(ord(x) < 33 or ord(x) > 126 for x in bech) or (bech.lower() != bech and bech.upper() != bech):
        return None
    bech = bech.lower()
    pos = bech.rfind("1")
    if pos < 1 or pos + 7 > len(bech) or len(bech) > 90:
        return None
    if not all(x in _CHARSET for x in bech[pos + 1 :]):
        return None
    hrp = bech[:pos]
    data = [_CHARSET.find(x) for x in bech[pos + 1 :]]
    const = _polymod(_hrp_expand(hrp) + data)
    if const not in (_BECH32_CONST, _BECH32M_CONST):
        return None
    return hrp, data[:-6], const


def _convertbits(data: list[int], frombits: int, tobits: int, pad: bool) -> list[int] | None:
    acc = 0
    bits = 0
    ret: list[int] = []
    maxv = (1 << tobits) - 1
    for value in data:
        if value < 0 or (value >> frombits):
            return None
        acc = (acc << frombits) | value
        bits += frombits
        while bits >= tobits:
            bits -= tobits
            ret.append((acc >> bits) & maxv)
    if pad:
        if bits:
            ret.append((acc << (tobits - bits)) & maxv)
    elif bits >= frombits or ((acc << (tobits - bits)) & maxv):
        return None
    return ret


def decode_segwit(hrp: str, addr: str) -> tuple[int, bytes] | None:
    decoded = _bech32_decode(addr)
    if decoded is None:
        return None
    hrpgot, data, const = decoded
    if hrpgot != hrp or not data:
        return None
    witprog = _convertbits(data[1:], 5, 8, False)
    if witprog is None or len(witprog) < 2 or len(witprog) > 40:
        return None
    version = data[0]
    if version > 16 or (version == 0 and len(witprog) not in (20, 32)):
        return None
    if (version == 0 and const != _BECH32_CONST) or (version != 0 and const != _BECH32M_CONST):
        return None
    return version, bytes(witprog)


def check_btc_address(value: str, *, mainnet: bool) -> AddressCheck:
    a = value.strip()
    if not a:
        return _err("empty")
    lower = a.lower()
    expected, other = ("bc", "tb") if mainnet else ("tb", "bc")
    if lower.startswith(other + "1"):
        return _err("network")
    if not lower.startswith(expected + "1"):
        return _err("format")
    if decode_segwit(expected, a) is None:
        return _err("checksum")
    return _ok(lower)


# -------------------------------------------------------------------------------------------- dispatcher


def check_address(chain: str, value: str, *, mainnet: bool = False) -> AddressCheck:
    if chain == "eth":
        return check_eth_address(value)
    if chain == "tron":
        return check_tron_address(value)
    if chain == "btc":
        return check_btc_address(value, mainnet=mainnet)
    return _err("format")


def same_address(chain: str, a: str, b: str) -> bool:
    return a.strip() == b.strip() if chain == "tron" else a.strip().lower() == b.strip().lower()
