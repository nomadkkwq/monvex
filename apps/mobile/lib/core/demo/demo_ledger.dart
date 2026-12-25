import 'dart:convert';

import '../../config/assets.dart';
import '../chain/models.dart';
import '../crypto/bytes.dart';
import '../errors.dart';
import '../storage/kv_store.dart';

const rampCounterparty = 'MONVEX Pay · DEMO';
const swapCounterparty = 'MONVEX Swap · DEMO';
const _legacyCounterparties = {
  'Qalqan Pay · DEMO': rampCounterparty,
  'Qalqan Swap · DEMO': swapCounterparty,
};

bool isInternalCounterparty(String c) =>
    c == rampCounterparty || c == swapCounterparty;

/// Simulated balances for DEMO mode, stored on this device only. Nothing here touches a blockchain;
/// hashes are random and every entry is marked `simulated`. Port of the legacy `src/demo/ledger.ts`.
class DemoLedger {
  DemoLedger(this._kv, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const storageKey = 'monvex.demoLedger.v1';
  static const confirmAfter = Duration(milliseconds: 2500);

  static final fees = (
    ethGasLimit: BigInt.from(21000),
    ethMaxFee: BigInt.from(1500000000),
    ethPriority: BigInt.from(1000000000),
    trxTransfer: BigInt.from(268000),
    trxActivation: BigInt.from(1100000),
    usdtTransfer: BigInt.from(1000000),
    usdtNewHolder: BigInt.from(2000000),
    usdtErc20: BigInt.from(1500000),
  );

  final KvStore _kv;
  final DateTime Function() _clock;

  _State _load() {
    final raw = _kv.getString(storageKey);
    if (raw == null) return _State({}, []);
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (j['v'] != 1) return _State({}, []);
      final balances = (j['balances'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, BigInt.parse('$v')),
      );
      final txs = (j['txs'] as List)
          .map((e) => _Entry.fromJson(e as Map<String, dynamic>))
          .toList();
      return _State(balances, txs);
    } catch (_) {
      return _State({}, []);
    }
  }

  Future<void> _save(_State s) => _kv.setString(
    storageKey,
    jsonEncode({
      'v': 1,
      'balances': s.balances.map((k, v) => MapEntry(k, v.toString())),
      'txs': [for (final t in s.txs) t.toJson()],
    }),
  );

  Future<void> reset() => _kv.remove(storageKey);

  String _norm(AssetId id, String address) => assetInfo(id).chain == Chain.tron
      ? address.trim()
      : address.trim().toLowerCase();
  String _key(AssetId id, String address) => '${id.code}|${_norm(id, address)}';
  bool _same(AssetId id, String a, String b) => _norm(id, a) == _norm(id, b);

  BigInt _read(_State s, AssetId id, String address) =>
      s.balances[_key(id, address)] ?? BigInt.zero;

  void _add(_State s, AssetId id, String address, BigInt delta) {
    final next = _read(s, id, address) + delta;
    if (next.isNegative) throw const ChainException('INSUFFICIENT_FUNDS');
    s.balances[_key(id, address)] = next;
  }

  String _newHash(AssetId id) => bytesToHex(
    secureRandomBytes(32),
    prefix: assetInfo(id).chain == Chain.eth,
  );

  TxStatus _statusAt(DateTime t) => _clock().difference(t) < confirmAfter
      ? TxStatus.pending
      : TxStatus.confirmed;

  BigInt balance(AssetId id, String address) => _read(_load(), id, address);

  List<ChainTx> history(AssetId id, String address) {
    final out = <ChainTx>[];
    for (final e in _load().txs.reversed) {
      if (e.assetId != id) continue;
      final isFrom = _same(id, e.from, address);
      final isTo = _same(id, e.to, address);
      if (!isFrom && !isTo) continue;
      final direction = isFrom && isTo
          ? TxDirection.self
          : isFrom
          ? TxDirection.outgoing
          : TxDirection.incoming;
      out.add(
        ChainTx(
          hash: e.hash,
          assetId: id,
          direction: direction,
          amount: e.amount,
          counterparty: direction == TxDirection.incoming ? e.from : e.to,
          timestamp: e.timestamp,
          status: _statusAt(e.timestamp),
          fee: isFrom && e.fee > BigInt.zero ? e.fee : null,
          feeAssetId: e.feeAssetId,
          kind: e.kind,
          simulated: true,
        ),
      );
    }
    out.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return out;
  }

  TxStatus status(String hash) {
    for (final e in _load().txs) {
      if (e.hash == hash) return _statusAt(e.timestamp);
    }
    return TxStatus.failed;
  }

  FeeEstimate estimateFee(AssetId id, String? to) {
    final s = _load();
    return switch (id) {
      AssetId.ethSepolia => FeeEstimate(
        fee: fees.ethGasLimit * fees.ethMaxFee,
        feeAsset: AssetId.ethSepolia,
        eth: EthFee(
          gasLimit: fees.ethGasLimit,
          maxFeePerGas: fees.ethMaxFee,
          maxPriorityFeePerGas: fees.ethPriority,
        ),
      ),
      AssetId.trxNile => () {
        final activation =
            to != null && _read(s, AssetId.trxNile, to) == BigInt.zero;
        return FeeEstimate(
          fee: activation ? fees.trxActivation : fees.trxTransfer,
          feeAsset: AssetId.trxNile,
          tron: TronFee(
            energy: BigInt.zero,
            bandwidth: BigInt.from(268),
            activation: activation,
          ),
        );
      }(),
      AssetId.usdtNile => FeeEstimate(
        fee: to == null || _read(s, AssetId.usdtNile, to) == BigInt.zero
            ? fees.usdtNewHolder
            : fees.usdtTransfer,
        feeAsset: AssetId.usdtNile,
      ),
      AssetId.usdtSepolia => FeeEstimate(
        fee: fees.usdtErc20,
        feeAsset: AssetId.usdtSepolia,
      ),
      AssetId.btcTestnet => throw const ChainException('UNSUPPORTED'),
    };
  }

  Future<String> send(
    AssetId id,
    String from,
    String to,
    BigInt amount,
    FeeEstimate fee,
  ) async {
    if (!assetInfo(id).canSend) throw const ChainException('UNSUPPORTED');
    if (amount <= BigInt.zero || fee.fee.isNegative) {
      throw const ChainException('BAD_AMOUNT');
    }
    final s = _load();
    _add(s, id, from, -amount);
    _add(s, fee.feeAsset, from, -fee.fee);
    _add(s, id, to, amount);
    final hash = _newHash(id);
    s.txs.add(
      _Entry(
        hash,
        id,
        TxKind.transfer,
        from,
        to,
        amount,
        fee.fee,
        fee.feeAsset,
        _clock(),
      ),
    );
    await _save(s);
    return hash;
  }

  Future<String> ramp(
    TxKind kind,
    AssetId id,
    String address,
    BigInt amount,
  ) async {
    if (kind != TxKind.buy && kind != TxKind.sell) {
      throw ArgumentError.value(kind, 'kind');
    }
    if (amount <= BigInt.zero) throw const ChainException('BAD_AMOUNT');
    final s = _load();
    final buy = kind == TxKind.buy;
    _add(s, id, address, buy ? amount : -amount);
    final hash = _newHash(id);
    s.txs.add(
      _Entry(
        hash,
        id,
        kind,
        buy ? rampCounterparty : address,
        buy ? address : rampCounterparty,
        amount,
        BigInt.zero,
        id,
        _clock(),
      ),
    );
    await _save(s);
    return hash;
  }

  Future<String> swap(
    ({AssetId assetId, String address, BigInt amount}) give,
    ({AssetId assetId, String address, BigInt amount}) take,
  ) async {
    if (give.assetId == take.assetId) throw const ChainException('SAME_ASSET');
    if (give.amount <= BigInt.zero || take.amount <= BigInt.zero) {
      throw const ChainException('BAD_AMOUNT');
    }
    final s = _load();
    _add(s, give.assetId, give.address, -give.amount);
    _add(s, take.assetId, take.address, take.amount);
    final now = _clock();
    final giveHash = _newHash(give.assetId);
    s.txs
      ..add(
        _Entry(
          giveHash,
          give.assetId,
          TxKind.swap,
          give.address,
          swapCounterparty,
          give.amount,
          BigInt.zero,
          give.assetId,
          now,
        ),
      )
      ..add(
        _Entry(
          _newHash(take.assetId),
          take.assetId,
          TxKind.swap,
          swapCounterparty,
          take.address,
          take.amount,
          BigInt.zero,
          take.assetId,
          now,
        ),
      );
    await _save(s);
    return giveHash;
  }
}

class _State {
  _State(this.balances, this.txs);
  final Map<String, BigInt> balances;
  final List<_Entry> txs;
}

class _Entry {
  const _Entry(
    this.hash,
    this.assetId,
    this.kind,
    this.from,
    this.to,
    this.amount,
    this.fee,
    this.feeAssetId,
    this.timestamp,
  );

  factory _Entry.fromJson(Map<String, dynamic> j) => _Entry(
    '${j['hash']}',
    AssetId.parse('${j['assetId']}') ?? (throw const FormatException('asset')),
    TxKind.values.firstWhere(
      (k) => k.name == j['kind'],
      orElse: () => TxKind.transfer,
    ),
    _legacyCounterparties['${j['from']}'] ?? '${j['from']}',
    _legacyCounterparties['${j['to']}'] ?? '${j['to']}',
    BigInt.parse('${j['raw']}'),
    BigInt.parse('${j['fee'] ?? '0'}'),
    AssetId.parse('${j['feeAssetId']}') ?? AssetId.parse('${j['assetId']}')!,
    DateTime.fromMillisecondsSinceEpoch((j['timestamp'] as num).toInt()),
  );

  final String hash;
  final AssetId assetId;
  final TxKind kind;
  final String from;
  final String to;
  final BigInt amount;
  final BigInt fee;
  final AssetId feeAssetId;
  final DateTime timestamp;

  Map<String, Object> toJson() => {
    'hash': hash,
    'assetId': assetId.code,
    'kind': kind.name,
    'from': from,
    'to': to,
    'raw': amount.toString(),
    'fee': fee.toString(),
    'feeAssetId': feeAssetId.code,
    'timestamp': timestamp.millisecondsSinceEpoch,
  };
}
