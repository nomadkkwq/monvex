"""Pure domain logic. Address vectors are the same public vectors the mobile and legacy apps are tested with."""

from __future__ import annotations

import pytest

from app.domain.addresses import check_address, check_btc_address, check_eth_address, check_tron_address
from app.domain.amounts import AmountError, from_base_units, to_base_units
from app.domain.payment_uri import build_payment_link
from app.domain.status import InvalidTransitionError, check_pr_transition, check_tx_transition
from tests.conftest import BTC_ADDR, ETH_ADDR, NILE_USDT, TRON_ADDR


class TestEthereum:
    def test_checksummed_is_valid(self) -> None:
        assert check_eth_address(ETH_ADDR).address == ETH_ADDR

    def test_lowercase_is_normalised(self) -> None:
        assert check_eth_address(ETH_ADDR.lower()).address == ETH_ADDR

    def test_bad_checksum(self) -> None:
        assert check_eth_address("0x9858EfFD232B4033E47d90003D41EC34EcaEdA94").error == "checksum"

    def test_tron_address_reports_wrong_network(self) -> None:
        assert check_eth_address(TRON_ADDR).error == "network"

    @pytest.mark.parametrize("value", ["", "   "])
    def test_empty(self, value: str) -> None:
        assert check_eth_address(value).error == "empty"


class TestTron:
    def test_valid(self) -> None:
        assert check_tron_address(TRON_ADDR).ok
        assert check_tron_address(NILE_USDT).ok

    def test_one_changed_char_breaks_checksum(self) -> None:
        assert check_tron_address("TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdJ").error == "checksum"

    def test_eth_address_reports_wrong_network(self) -> None:
        assert check_tron_address(ETH_ADDR).error == "network"


class TestBitcoin:
    def test_testnet_valid(self) -> None:
        assert check_btc_address(BTC_ADDR, mainnet=False).address == BTC_ADDR

    def test_mainnet_address_on_testnet_is_wrong_network(self) -> None:
        assert check_btc_address("bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu", mainnet=False).error == "network"

    def test_mainnet_valid_on_mainnet(self) -> None:
        assert check_btc_address("bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu", mainnet=True).ok

    def test_bad_checksum(self) -> None:
        assert check_btc_address("tb1q6rz28mcfaxtmd6v789l9rrlrusdprr9pqcpvkm", mainnet=False).error == "checksum"

    def test_taproot_bech32m(self) -> None:
        # BIP350 test vector (testnet, witness v1)
        assert check_btc_address("tb1pqqqqp399et2xygdj5xreqhjjvcmzhxw4aywxecjdzew6hylgvsesf3hn0c", mainnet=False).ok


def test_dispatcher() -> None:
    assert check_address("eth", ETH_ADDR).ok
    assert check_address("tron", TRON_ADDR).ok
    assert check_address("btc", BTC_ADDR).ok
    assert not check_address("doge", ETH_ADDR).ok


class TestAmounts:
    @pytest.mark.parametrize(
        ("text", "decimals", "expected"),
        [
            ("1", 18, 10**18),
            ("0.000000000000000001", 18, 1),
            ("25.5", 6, 25_500_000),
            ("0", 8, 0),
        ],
    )
    def test_to_base_units(self, text: str, decimals: int, expected: int) -> None:
        assert to_base_units(text, decimals) == expected

    @pytest.mark.parametrize("bad", ["", "-1", "1e5", "1.2.3", "abc", ".5"])
    def test_rejects_bad_format(self, bad: str) -> None:
        with pytest.raises(AmountError):
            to_base_units(bad, 6)

    def test_rejects_extra_decimals(self) -> None:
        with pytest.raises(AmountError):
            to_base_units("1.0000001", 6)

    def test_round_trip(self) -> None:
        assert from_base_units(25_500_000, 6) == "25.5"
        assert from_base_units(10**18, 18) == "1"
        assert from_base_units(2**256 - 1, 18).startswith(
            "115792089237316195423570985008687907853269984665640564039457"
        )


def test_payment_link_matches_mobile_format() -> None:
    link = build_payment_link("usdt-nile", TRON_ADDR, "25", "pr_abc")
    assert link == f"monvex:pay?asset=usdt-nile&to={TRON_ADDR}&amount=25&ref=pr_abc"


class TestStatusMachine:
    def test_client_cannot_confirm(self) -> None:
        with pytest.raises(InvalidTransitionError):
            check_tx_transition("pending", "confirmed", "client")

    def test_verifier_can_confirm(self) -> None:
        check_tx_transition("pending", "confirmed", "chain_verifier")

    def test_terminal_states_are_final(self) -> None:
        for state in ("confirmed", "failed", "simulated"):
            with pytest.raises(InvalidTransitionError):
                check_tx_transition(state, "pending", "chain_verifier")

    def test_paid_requires_verifier_and_simulated_requires_demo(self) -> None:
        with pytest.raises(InvalidTransitionError):
            check_pr_transition("open", "paid", "payer")
        with pytest.raises(InvalidTransitionError):
            check_pr_transition("open", "simulated_paid", "client")
        check_pr_transition("pending_verification", "paid", "chain_verifier")
