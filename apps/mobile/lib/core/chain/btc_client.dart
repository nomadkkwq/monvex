import 'package:dio/dio.dart';

import '../../config/assets.dart';
import '../../config/constants.dart';
import '../net/http.dart';
import 'models.dart';

/// Bitcoin Testnet4 through the mempool.space Esplora API. Receive-only: no sending from the app.
class BtcClient {
  BtcClient(this._dio, {String? api}) : _api = api ?? BtcConfig.api;

  final Dio _dio;
  final String _api;

  Future<BigInt> balance(String address) async {
    final info = asMap(
      (await _dio.get<Object?>('$_api/address/$address')).data,
    );
    int sum(String stats, String field) =>
        (asMap(info[stats])[field] as num? ?? 0).toInt();
    return BigInt.from(
      sum('chain_stats', 'funded_txo_sum') -
          sum('chain_stats', 'spent_txo_sum') +
          sum('mempool_stats', 'funded_txo_sum') -
          sum('mempool_stats', 'spent_txo_sum'),
    );
  }

  Future<TxStatus> status(String txid) async {
    try {
      final s = asMap((await _dio.get<Object?>('$_api/tx/$txid/status')).data);
      return s['confirmed'] == true ? TxStatus.confirmed : TxStatus.pending;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return TxStatus.failed;
      rethrow;
    }
  }

  Future<List<ChainTx>> history(String address) async {
    final data = (await _dio.get<Object?>('$_api/address/$address/txs')).data;
    if (data is! List) return const [];
    return [
      for (final t in data.whereType<Map<String, dynamic>>())
        () {
          final vin = (t['vin'] as List? ?? const []).map(asMap).toList();
          final vout = (t['vout'] as List? ?? const []).map(asMap).toList();
          int value(Map<String, dynamic> m) =>
              (m['value'] as num? ?? 0).toInt();
          final spent = vin
              .map((i) => asMap(i['prevout']))
              .where((p) => p['scriptpubkey_address'] == address)
              .fold<int>(0, (s, p) => s + value(p));
          final received = vout
              .where((o) => o['scriptpubkey_address'] == address)
              .fold<int>(0, (s, o) => s + value(o));
          final net = received - spent;
          final fee = (t['fee'] as num?)?.toInt();
          final incoming = net >= 0;
          final counterparty = incoming
              ? vin
                    .map((i) => asMap(i['prevout'])['scriptpubkey_address'])
                    .whereType<String>()
                    .where((a) => a != address)
                    .firstOrNull
              : vout
                    .map((o) => o['scriptpubkey_address'])
                    .whereType<String>()
                    .where((a) => a != address)
                    .firstOrNull;
          final status = asMap(t['status']);
          final blockTime = (status['block_time'] as num?)?.toInt();
          return ChainTx(
            hash: '${t['txid']}',
            assetId: AssetId.btcTestnet,
            direction: incoming ? TxDirection.incoming : TxDirection.outgoing,
            amount: BigInt.from((incoming ? net : net + (fee ?? 0)).abs()),
            counterparty: counterparty ?? '',
            timestamp: blockTime == null
                ? DateTime.now()
                : DateTime.fromMillisecondsSinceEpoch(blockTime * 1000),
            status: status['confirmed'] == true
                ? TxStatus.confirmed
                : TxStatus.pending,
            fee: fee == null ? null : BigInt.from(fee),
            feeAssetId: AssetId.btcTestnet,
          );
        }(),
    ];
  }
}
