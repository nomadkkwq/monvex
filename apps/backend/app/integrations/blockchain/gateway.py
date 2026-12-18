"""Maps network ids to chain clients. Tests replace the gateway through ``set_gateway``."""

from __future__ import annotations

from app.core.config import Settings
from app.core.errors import NotConfigured
from app.integrations.blockchain.base import ChainClient
from app.integrations.blockchain.bitcoin import EsploraClient
from app.integrations.blockchain.evm import EvmClient
from app.integrations.blockchain.tron import TronClient


class ChainGateway:
    def __init__(self, clients: dict[str, ChainClient]) -> None:
        self._clients = clients

    def client(self, network_id: str) -> ChainClient:
        client = self._clients.get(network_id)
        if client is None:
            raise NotConfigured(f"No chain client configured for {network_id}")
        return client

    @classmethod
    def from_settings(cls, settings: Settings) -> ChainGateway:
        timeout = settings.chain_http_timeout_seconds
        key = settings.trongrid_api_key.get_secret_value() if settings.trongrid_api_key else None
        clients: dict[str, ChainClient] = {
            "ethereum-sepolia": EvmClient(settings.eth_sepolia_rpc_urls, expected_chain_id=11155111, timeout=timeout),
            "tron-nile": TronClient(settings.tron_nile_api_url, api_key=key, timeout=timeout),
            "bitcoin-testnet4": EsploraClient(settings.btc_testnet_esplora_urls, timeout=timeout),
        }
        return cls(clients)


_gateway: ChainGateway | None = None


def set_gateway(gateway: ChainGateway | None) -> None:
    global _gateway
    _gateway = gateway


def get_gateway() -> ChainGateway:
    global _gateway
    if _gateway is None:
        from app.core.config import get_settings

        _gateway = ChainGateway.from_settings(get_settings())
    return _gateway
