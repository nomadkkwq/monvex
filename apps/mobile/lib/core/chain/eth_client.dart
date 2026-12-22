import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../config/assets.dart';
import '../../config/constants.dart';
import '../crypto/eth_signer.dart';
import '../crypto/hd_wallet.dart';
import '../errors.dart';
import '../net/http.dart';
import 'models.dart';

class RpcException implements Exception {
  const RpcException(this.code, this.message);
  final int code;
  final String message;

  @override
  String toString() => 'RpcException($code, $message)';
}

BigInt _q(Object? hex) {
  final s = hex is String ? hex : '0x0';
  final body = s.startsWith('0x') ? s.substring(2) : s;
  return body.isEmpty ? BigInt.zero : BigInt.parse(body, radix: 16);
}

String _hexQ(BigInt v) => '0x${v.toRadixString(16)}';

/// Ethereum Sepolia over public JSON-RPC endpoints, with failover for transport errors only.
class EthClient {
  EthClient(this._dio, {List<String>? rpcUrls})
    : _rpcUrls = rpcUrls ?? EthConfig.rpcUrls;

  final Dio _dio;
  final List<String> _rpcUrls;

  Future<Object?> _rpc(String method, List<Object?> params) =>
      firstOk(_rpcUrls, (url) async {
        final res = await _dio.post<Object?>(
          url,
          data: {'jsonrpc': '2.0', 'id': 1, 'method': method, 'params': params},
        );
        final body = asMap(res.data);
        final error = body['error'];
        if (error is Map) {
          throw RpcException(
            (error['code'] as num?)?.toInt() ?? 0,
            '${error['message']}',
          );
        }
        return body['result'];
      });

  Future<BigInt> balance(String address) async =>
      _q(await _rpc('eth_getBalance', [address, 'latest']));

  Future<FeeEstimate> estimateFee(String from, String? to, BigInt value) async {
    final block = asMap(await _rpc('eth_getBlockByNumber', ['latest', false]));
    final base = _q(block['baseFeePerGas']);
    final priority = EthConfig.defaultPriorityFee;
    final maxFee = base * BigInt.two + priority;
    var gas = EthConfig.transferGasLimit;
    if (to != null) {
      try {
        final est = _q(
          await _rpc('eth_estimateGas', [
            {'from': from, 'to': to, 'value': _hexQ(value)},
          ]),
        );
        if (est > gas) gas = est;
      } on RpcException {
        // Estimation fails when the balance is too low; 21000 is exact for a plain transfer.
      }
    }
    return FeeEstimate(
      fee: gas * maxFee,
      feeAsset: AssetId.ethSepolia,
      eth: EthFee(
        gasLimit: gas,
        maxFeePerGas: maxFee,
        maxPriorityFeePerGas: priority,
      ),
    );
  }

  /// Signs locally with [privateKey] and broadcasts. Returns the transaction hash.
  Future<String> send(
    Uint8List privateKey,
    String from,
    String to,
    BigInt value,
    FeeEstimate fee,
  ) async {
    if (ethAddressFromKey(privateKey).toLowerCase() != from.toLowerCase()) {
      throw const ChainException('KEY_MISMATCH');
    }
    final eth = fee.eth ?? (throw const ChainException('FEE_REQUIRED'));
    final chainId = _q(await _rpc('eth_chainId', []));
    if (chainId != BigInt.from(EthConfig.chainId)) {
      throw ChainException('WRONG_CHAIN', 'chainId $chainId');
    }
    final balance = await this.balance(from);
    if (balance < value + eth.gasLimit * eth.maxFeePerGas) {
      throw const ChainException('INSUFFICIENT_FUNDS');
    }
    final nonce = _q(await _rpc('eth_getTransactionCount', [from, 'pending']));
    final signed = Eip1559Transaction(
      chainId: EthConfig.chainId,
      nonce: nonce,
      maxPriorityFeePerGas: eth.maxPriorityFeePerGas,
      maxFeePerGas: eth.maxFeePerGas,
      gasLimit: eth.gasLimit,
      to: to,
      value: value,
    ).sign(privateKey);
    try {
      final hash = await _rpc('eth_sendRawTransaction', [signed.rawHex]);
      if (hash is String && hash.toLowerCase() != signed.hash) {
        // The node took something; the hash computed on the phone is the one to follow.
        throw BroadcastUnknown(signed.hash);
      }
    } on RpcException catch (e) {
      if (e.message.toLowerCase().contains('already known')) return signed.hash;
      throw ChainException('REJECTED', e.message);
    } on DioException catch (e) {
      if (isTransient(e)) throw BroadcastUnknown(signed.hash);
      throw ChainException('REJECTED', 'HTTP ${e.response?.statusCode}');
    }
    return signed.hash;
  }

  /// Whether a node knows the transaction at all, mined or waiting.
  Future<bool> seen(String hash) async =>
      await _rpc('eth_getTransactionByHash', [hash]) is Map;

  Future<TxStatus> status(String hash) async {
    final receipt = await _rpc('eth_getTransactionReceipt', [hash]);
    if (receipt is! Map) return TxStatus.pending;
    return receipt['status'] == '0x1' ? TxStatus.confirmed : TxStatus.failed;
  }

  /// Keyless Blockscout (Etherscan-compatible) account history, newest first.
  Future<List<ChainTx>> history(String address) async {
    final res = await _dio.get<Object?>(
      EthConfig.historyApi,
      queryParameters: {
        'module': 'account',
        'action': 'txlist',
        'address': address,
        'page': 1,
        'offset': 50,
        'sort': 'desc',
      },
    );
    final body = asMap(res.data);
    final result = body['result'];
    if (result is! List) {
      if ('${body['message']}'.startsWith('No transactions')) return const [];
      throw const ChainException('HISTORY_UNAVAILABLE');
    }
    final me = address.toLowerCase();
    return [
      for (final t in result.whereType<Map<String, dynamic>>())
        () {
          final from = '${t['from']}'.toLowerCase();
          final to = '${t['to'] ?? ''}'.toLowerCase();
          final direction = from == me && to == me
              ? TxDirection.self
              : from == me
              ? TxDirection.outgoing
              : TxDirection.incoming;
          final failed = t['isError'] == '1' || t['txreceipt_status'] == '0';
          final gasUsed = BigInt.tryParse('${t['gasUsed']}');
          final gasPrice = BigInt.tryParse('${t['gasPrice']}');
          return ChainTx(
            hash: '${t['hash']}',
            assetId: AssetId.ethSepolia,
            direction: direction,
            amount: BigInt.tryParse('${t['value']}') ?? BigInt.zero,
            counterparty: direction == TxDirection.incoming
                ? '${t['from']}'
                : '${t['to']}',
            timestamp: DateTime.fromMillisecondsSinceEpoch(
              (int.tryParse('${t['timeStamp']}') ?? 0) * 1000,
            ),
            status: failed ? TxStatus.failed : TxStatus.confirmed,
            fee: gasUsed != null && gasPrice != null
                ? gasUsed * gasPrice
                : null,
            feeAssetId: AssetId.ethSepolia,
          );
        }(),
    ];
  }
}
