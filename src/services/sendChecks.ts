import { useQuery } from '@tanstack/react-query';
import { getAsset, type AssetId } from '@/config';
import { addressFor, estimateFee } from '@/core/chains';
import { useWallet } from '@/store/wallet';
import { useBalances } from './balances';

export function useSendChecks(assetId: AssetId, to: string | null, amount: bigint | null, exact = false) {
  const asset = getAsset(assetId)!;
  const addresses = useWallet((s) => s.addresses)!;
  const from = addressFor(assetId, addresses);
  const { byId } = useBalances();
  const balance = byId(assetId).raw;
  const fee = useQuery({
    queryKey: ['fee', assetId, from, to, exact ? String(amount) : null],
    queryFn: () => estimateFee(assetId, from, to, amount ?? 0n),
    staleTime: 15_000,
    refetchInterval: 20_000,
    retry: 1,
  });
  const feeAssetId = fee.data?.feeAssetId ?? asset.feeAsset;
  const feeBalance = byId(feeAssetId).raw;
  return { asset, from, balance, feeBalance, fee, feeAssetId, feeInSame: feeAssetId === assetId };
}
