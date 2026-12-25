import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../config/assets.dart';
import '../../config/constants.dart';
import '../crypto/hd_wallet.dart';
import '../crypto/tron_tx.dart';
import '../errors.dart';
import '../net/http.dart';
import 'models.dart';

class _ChainParams {
  const _ChainParams(
    this.at,
    this.energyFee,
    this.bandwidthFee,
    this.activationFee,
  );
  final DateTime at;
  final BigInt energyFee;
  final BigInt bandwidthFee;
  final BigInt activationFee;
}

/// TRON Nile through TronGrid. Unsigned transactions built by the node are verified field by field
/// before signing (see [verifyUnsignedTronTx]).
class TronClient {
  TronClient(this._dio, {String? api, DateTime Function()? clock})
    : _api = api ?? TronConfig.api,
      _clock = clock ?? DateTime.now;

  final Dio _dio;
  final String _api;
  final DateTime Function() _clock;
  _ChainParams? _params;

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> body,
  ) async => asMap((await _dio.post<Object?>('$_api$path', data: body)).data);

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, Object?>? query,
  ]) async => asMap(
    (await _dio.get<Object?>('$_api$path', queryParameters: query)).data,
  );

  Future<Map<String, dynamic>> _account(String address) =>
      _post('/wallet/getaccount', {'address': address, 'visible': true});

  Future<BigInt> trxBalance(String address) async =>
      BigInt.from((await _account(address))['balance'] as num? ?? 0);

  Future<BigInt> trc20Balance(
    String address, {
    String contract = tronNileUsdtContract,
  }) async {
    final res = await _post('/wallet/triggerconstantcontract', {
      'owner_address': address,
      'contract_address': contract,
      'function_selector': 'balanceOf(address)',
      'parameter': abiEncodeTransfer(address, BigInt.zero).substring(0, 64),
      'visible': true,
    });
    final ok = asMap(res['result'])['result'] == true;
    final values = res['constant_result'];
    if (!ok || values is! List || values.isEmpty) {
      throw const ChainException('TRON_CALL_FAILED');
    }
    final hex = '${values.first}';
    return hex.isEmpty ? BigInt.zero : BigInt.parse(hex, radix: 16);
  }

  Future<_ChainParams> _chainParams() async {
    final cached = _params;
    if (cached != null &&
        _clock().difference(cached.at) < const Duration(minutes: 10)) {
      return cached;
    }
    final res = await _post('/wallet/getchainparameters', {});
    final list =
        (res['chainParameter'] as List?)?.whereType<Map<String, dynamic>>() ??
        const [];
    BigInt val(String key, int fallback) => BigInt.from(
      list
              .where((p) => p['key'] == key)
              .map((p) => p['value'] as num?)
              .firstOrNull ??
          fallback,
    );
    return _params = _ChainParams(
      _clock(),
      val('getEnergyFee', 420),
      val('getTransactionFee', 1000),
      val('getCreateNewAccountFeeInSystemContract', 1000000) +
          val('getCreateAccountFee', 100000),
    );
  }

  Future<({BigInt bandwidth, BigInt energy})> _resources(String address) async {
    final r = await _post('/wallet/getaccountresource', {
      'address': address,
      'visible': true,
    });
    int n(String k) => (r[k] as num?)?.toInt() ?? 0;
    final bandwidth =
        (n('freeNetLimit') - n('freeNetUsed')).clamp(0, 1 << 52) +
        (n('NetLimit') - n('NetUsed')).clamp(0, 1 << 52);
    final energy = (n('EnergyLimit') - n('EnergyUsed')).clamp(0, 1 << 52);
    return (bandwidth: BigInt.from(bandwidth), energy: BigInt.from(energy));
  }

  Future<bool> _isActivated(String address) async =>
      (await _account(address))['address'] != null;

  Future<FeeEstimate> estimateTrxFee(String from, String? to) async {
    final params = await _chainParams();
    final res = await _resources(from);
    final activated = to == null || await _isActivated(to);
    if (!activated) {
      return FeeEstimate(
        fee: params.activationFee,
        feeAsset: AssetId.trxNile,
        tron: TronFee(
          energy: BigInt.zero,
          bandwidth: TronConfig.trxTransferBytes,
          activation: true,
        ),
      );
    }
    final bwFee = res.bandwidth >= TronConfig.trxTransferBytes
        ? BigInt.zero
        : TronConfig.trxTransferBytes * params.bandwidthFee;
    return FeeEstimate(
      fee: bwFee,
      feeAsset: AssetId.trxNile,
      tron: TronFee(
        energy: BigInt.zero,
        bandwidth: TronConfig.trxTransferBytes,
        activation: false,
      ),
    );
  }

  Future<FeeEstimate> estimateUsdtFee(
    String from,
    String? to,
    BigInt amount,
  ) async {
    final params = await _chainParams();
    final res = await _resources(from);
    var energy = TronConfig.newHolderUsdtEnergy;
    if (to != null) {
      try {
        final sim = await _post('/wallet/triggerconstantcontract', {
          'owner_address': from,
          'contract_address': tronNileUsdtContract,
          'function_selector': 'transfer(address,uint256)',
          'parameter': abiEncodeTransfer(to, amount),
          'visible': true,
        });
        final used = sim['energy_used'] as num?;
        if (asMap(sim['result'])['result'] == true &&
            used != null &&
            used > 0) {
          energy = BigInt.from(used);
        } else {
          final toBalance = await trc20Balance(to)
              .catchError((_) => BigInt.zero);
          energy = toBalance > BigInt.zero
              ? TronConfig.defaultUsdtEnergy
              : TronConfig.newHolderUsdtEnergy;
        }
      } on DioException {
        energy = TronConfig.newHolderUsdtEnergy;
      }
    }
    energy = energy * BigInt.from(110) ~/ BigInt.from(100);
    final toBuy = energy > res.energy ? energy - res.energy : BigInt.zero;
    final bwFee = res.bandwidth >= TronConfig.trc20TransferBytes
        ? BigInt.zero
        : TronConfig.trc20TransferBytes * params.bandwidthFee;
    return FeeEstimate(
      fee: toBuy * params.energyFee + bwFee,
      feeAsset: AssetId.trxNile,
      tron: TronFee(
        energy: energy,
        bandwidth: TronConfig.trc20TransferBytes,
        activation: false,
      ),
    );
  }

  Future<String> _signAndBroadcast(
    Map<String, dynamic> tx,
    TronExpectedTx expected,
    Uint8List privateKey,
  ) async {
    final txId = tx['txID'];
    final rawHex = tx['raw_data_hex'];
    if (txId is! String || rawHex is! String) {
      throw ChainException('TRON_BUILD_FAILED', '${tx['Error'] ?? ''}');
    }
    verifyUnsignedTronTx(txId, rawHex, expected, now: _clock());
    final signature = signTronTxId(txId, privateKey);
    final Map<String, dynamic> res;
    try {
      res = await _post('/wallet/broadcasttransaction', {
        ...tx,
        'signature': [signature],
      });
    } on DioException catch (e) {
      if (isTransient(e)) throw BroadcastUnknown(txId);
      throw ChainException('REJECTED', 'HTTP ${e.response?.statusCode}');
    }
    if (res['result'] != true && res['code'] != 'DUP_TRANSACTION_ERROR') {
      throw ChainException(
        '${res['code'] ?? 'BROADCAST_FAILED'}',
        _decodeMessage(res['message']),
      );
    }
    return txId;
  }

  String? _decodeMessage(Object? hex) {
    if (hex is! String || hex.isEmpty) return null;
    if (!RegExp(r'^[0-9a-fA-F]+$').hasMatch(hex) || hex.length.isOdd) {
      return hex;
    }
    try {
      final bytes = [
        for (var i = 0; i < hex.length; i += 2)
          int.parse(hex.substring(i, i + 2), radix: 16),
      ];
      return utf8.decode(bytes, allowMalformed: true);
    } catch (_) {
      return hex;
    }
  }

  Future<String> sendTrx(
    Uint8List privateKey,
    String from,
    String to,
    BigInt amount,
  ) async {
    if (tronAddressFromKey(privateKey) != from) {
      throw const ChainException('KEY_MISMATCH');
    }
    final tx = await _post('/wallet/createtransaction', {
      'owner_address': from,
      'to_address': to,
      'amount': amount.toInt(),
      'visible': true,
    });
    return _signAndBroadcast(
      tx,
      TrxTransferExpected(owner: from, to: to, amount: amount),
      privateKey,
    );
  }

  Future<String> sendUsdt(
    Uint8List privateKey,
    String from,
    String to,
    BigInt amount,
  ) async {
    if (tronAddressFromKey(privateKey) != from) {
      throw const ChainException('KEY_MISMATCH');
    }
    final res = await _post('/wallet/triggersmartcontract', {
      'owner_address': from,
      'contract_address': tronNileUsdtContract,
      'function_selector': 'transfer(address,uint256)',
      'parameter': abiEncodeTransfer(to, amount),
      'fee_limit': TronConfig.feeLimitSun.toInt(),
      'call_value': 0,
      'visible': true,
    });
    final tx = res['transaction'];
    if (asMap(res['result'])['result'] != true || tx is! Map<String, dynamic>) {
      throw ChainException(
        'TRON_BUILD_FAILED',
        _decodeMessage(asMap(res['result'])['message']),
      );
    }
    return _signAndBroadcast(
      tx,
      Trc20TransferExpected(
        owner: from,
        contract: tronNileUsdtContract,
        to: to,
        amount: amount,
      ),
      privateKey,
    );
  }

  /// Whether a node knows the transaction at all, in a block or waiting.
  Future<bool> seen(String txId) async =>
      (await _post('/wallet/gettransactionbyid', {'value': txId}))['txID'] !=
      null;

  Future<TxStatus> status(String txId) async {
    final info = await _post('/wallet/gettransactioninfobyid', {'value': txId});
    if (info['id'] == null || info['blockNumber'] == null) {
      return TxStatus.pending;
    }
    if (info['result'] == 'FAILED') return TxStatus.failed;
    final receipt = asMap(info['receipt'])['result'];
    if (receipt != null && receipt != 'SUCCESS') return TxStatus.failed;
    return TxStatus.confirmed;
  }

  String _base58(Object? a) {
    final s = '${a ?? ''}';
    if (s.isEmpty || s.startsWith('T')) return s;
    return tronAddressFromHex(s);
  }

  TxDirection _direction(String from, String to, String me) =>
      from == me && to == me
      ? TxDirection.self
      : from == me
      ? TxDirection.outgoing
      : TxDirection.incoming;

  Future<List<ChainTx>> trxHistory(String address) async {
    final res = await _get('/v1/accounts/$address/transactions', {
      'limit': 50,
      'search_internal': false,
    });
    final data = res['data'];
    if (data is! List) throw const ChainException('HISTORY_UNAVAILABLE');
    final out = <ChainTx>[];
    for (final t in data.whereType<Map<String, dynamic>>()) {
      final contracts = asMap(t['raw_data'])['contract'];
      final c = contracts is List && contracts.isNotEmpty
          ? asMap(contracts.first)
          : const <String, dynamic>{};
      if (c['type'] != 'TransferContract') continue;
      final value = asMap(asMap(c['parameter'])['value']);
      final from = _base58(value['owner_address']);
      final to = _base58(value['to_address']);
      final direction = _direction(from, to, address);
      final ret = t['ret'] is List && (t['ret'] as List).isNotEmpty
          ? asMap((t['ret'] as List).first)
          : const <String, dynamic>{};
      out.add(
        ChainTx(
          hash: '${t['txID']}',
          assetId: AssetId.trxNile,
          direction: direction,
          amount: BigInt.from(value['amount'] as num? ?? 0),
          counterparty: direction == TxDirection.incoming ? from : to,
          timestamp: DateTime.fromMillisecondsSinceEpoch(
            (t['block_timestamp'] as num? ?? 0).toInt(),
          ),
          status: (ret['contractRet'] ?? 'SUCCESS') == 'SUCCESS'
              ? TxStatus.confirmed
              : TxStatus.failed,
          fee: ret['fee'] is num ? BigInt.from(ret['fee'] as num) : null,
          feeAssetId: AssetId.trxNile,
        ),
      );
    }
    return out;
  }

  Future<List<ChainTx>> usdtHistory(String address) async {
    final res = await _get('/v1/accounts/$address/transactions/trc20', {
      'limit': 50,
      'contract_address': tronNileUsdtContract,
    });
    final data = res['data'];
    if (data is! List) throw const ChainException('HISTORY_UNAVAILABLE');
    return [
      for (final t in data.whereType<Map<String, dynamic>>())
        if (asMap(t['token_info'])['address'] == null ||
            asMap(t['token_info'])['address'] == tronNileUsdtContract)
          () {
            final from = '${t['from']}';
            final to = '${t['to']}';
            final direction = _direction(from, to, address);
            return ChainTx(
              hash: '${t['transaction_id']}',
              assetId: AssetId.usdtNile,
              direction: direction,
              amount: BigInt.tryParse('${t['value']}') ?? BigInt.zero,
              counterparty: direction == TxDirection.incoming ? from : to,
              timestamp: DateTime.fromMillisecondsSinceEpoch(
                (t['block_timestamp'] as num? ?? 0).toInt(),
              ),
              status: TxStatus.confirmed,
            );
          }(),
    ];
  }
}
