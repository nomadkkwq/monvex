import { APP_SCHEME, LEGACY_SCHEMES, getAsset, type AssetId, type ChainId } from '@/config';
import { fromBaseUnits } from './amount';
import { checkAddress } from './validate';

export type PaymentRequest = { chain: ChainId; to: string; assetId?: AssetId; amount?: string };

const AMOUNT = /^\d+(\.\d{1,18})?$/;
const OWN_LINK = new RegExp(`^(?:${[APP_SCHEME, ...LEGACY_SCHEMES].join('|')}):pay\\?(.*)$`, 'i');
const DEFAULT_ASSET: Record<ChainId, AssetId> = { eth: 'eth-sepolia', tron: 'trx-nile', btc: 'btc-testnet' };

export function buildPaymentLink(assetId: AssetId, to: string, amount?: string): string {
  const q = new URLSearchParams({ asset: assetId, to });
  if (amount) q.set('amount', amount);
  return `${APP_SCHEME}:pay?${q.toString()}`;
}

function cleanAmount(v: string | null | undefined): string | undefined {
  if (!v) return undefined;
  const s = v.trim().replace(',', '.');
  return AMOUNT.test(s) && Number(s) > 0 ? s : undefined;
}

function detectChain(address: string): ChainId | null {
  for (const chain of ['eth', 'tron', 'btc'] as ChainId[]) if (checkAddress(chain, address).ok) return chain;
  return null;
}

export function parsePayment(raw: string): PaymentRequest | null {
  const data = raw.trim();
  if (!data) return null;

  const own = data.match(OWN_LINK);
  if (own) {
    const q = new URLSearchParams(own[1]);
    const asset = getAsset(q.get('asset') ?? '');
    const to = q.get('to')?.trim() ?? '';
    if (!asset) return null;
    const check = checkAddress(asset.chain, to);
    if (!check.ok) return null;
    return { chain: asset.chain, assetId: asset.id, to: check.address, amount: cleanAmount(q.get('amount')) };
  }

  const uri = data.match(/^(ethereum|tron|bitcoin):(?:pay-)?([^@?/]+)(?:@(\d+))?(?:\/[^?]*)?(?:\?(.*))?$/i);
  if (uri) {
    const chain: ChainId = uri[1].toLowerCase() === 'ethereum' ? 'eth' : uri[1].toLowerCase() === 'tron' ? 'tron' : 'btc';
    const check = checkAddress(chain, uri[2]);
    if (!check.ok) return null;
    const q = new URLSearchParams(uri[4] ?? '');
    let amount = cleanAmount(q.get('amount'));
    const value = q.get('value');
    if (!amount && chain === 'eth' && value && /^\d+$/.test(value)) amount = cleanAmount(fromBaseUnits(BigInt(value), 18));
    return { chain, assetId: DEFAULT_ASSET[chain], to: check.address, amount };
  }

  const chain = detectChain(data);
  if (!chain) return null;
  const check = checkAddress(chain, data);
  return check.ok ? { chain, to: check.address } : null;
}
