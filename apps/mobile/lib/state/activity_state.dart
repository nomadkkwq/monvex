import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_mode.dart';
import '../config/assets.dart';
import '../core/api/api_client.dart';
import '../core/api/models.dart';
import '../core/chain/models.dart';
import 'core_providers.dart';
import 'wallet_state.dart';

/// A transfer, swap, buy or sell made from this phone. Used to show pending transfers before an
/// indexer sees them, to poll their status, to report them to the API, and as local notifications.
class OutboxEntry {
  const OutboxEntry({
    required this.hash,
    required this.assetId,
    required this.mode,
    required this.kind,
    required this.from,
    required this.to,
    required this.amount,
    required this.createdAt,
    required this.status,
    required this.idempotencyKey,
    this.fee,
    this.feeAsset,
    this.counterAsset,
    this.counterAmount,
    this.paymentRequestId,
    this.apiTxId,
    this.apiStatus,
    this.confirmations,
    this.requiredConfirmations,
    this.read = false,
  });

  factory OutboxEntry.fromJson(Map<String, dynamic> j) => OutboxEntry(
    hash: '${j['hash']}',
    assetId: AssetId.parse('${j['assetId']}')!,
    mode: AppMode.parse('${j['mode']}') ?? AppMode.testnet,
    kind: TxKind.values.firstWhere(
      (k) => k.name == j['kind'],
      orElse: () => TxKind.transfer,
    ),
    from: '${j['from']}',
    to: '${j['to']}',
    amount: BigInt.parse('${j['amount']}'),
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (j['createdAt'] as num).toInt(),
    ),
    status: TxStatus.values.firstWhere(
      (s) => s.name == j['status'],
      orElse: () => TxStatus.pending,
    ),
    idempotencyKey: '${j['idempotencyKey']}',
    fee: j['fee'] == null ? null : BigInt.parse('${j['fee']}'),
    feeAsset: AssetId.parse(j['feeAsset'] as String?),
    counterAsset: AssetId.parse(j['counterAsset'] as String?),
    counterAmount: j['counterAmount'] == null
        ? null
        : BigInt.parse('${j['counterAmount']}'),
    paymentRequestId: j['paymentRequestId'] as String?,
    apiTxId: j['apiTxId'] as String?,
    apiStatus: j['apiStatus'] as String?,
    confirmations: (j['confirmations'] as num?)?.toInt(),
    requiredConfirmations: (j['requiredConfirmations'] as num?)?.toInt(),
    read: j['read'] == true,
  );

  final String hash;
  final AssetId assetId;
  final AppMode mode;
  final TxKind kind;
  final String from;
  final String to;
  final BigInt amount;
  final DateTime createdAt;
  final TxStatus status;
  final String idempotencyKey;
  final BigInt? fee;
  final AssetId? feeAsset;

  /// For swaps: the asset and amount received.
  final AssetId? counterAsset;
  final BigInt? counterAmount;
  final String? paymentRequestId;

  /// Set once the API has accepted the report; the server then verifies the transaction on-chain.
  final String? apiTxId;
  final String? apiStatus;
  final int? confirmations;
  final int? requiredConfirmations;
  final bool read;

  OutboxEntry copyWith({
    TxStatus? status,
    String? apiTxId,
    String? apiStatus,
    int? confirmations,
    int? requiredConfirmations,
    bool? read,
  }) => OutboxEntry(
    hash: hash,
    assetId: assetId,
    mode: mode,
    kind: kind,
    from: from,
    to: to,
    amount: amount,
    createdAt: createdAt,
    status: status ?? this.status,
    idempotencyKey: idempotencyKey,
    fee: fee,
    feeAsset: feeAsset,
    counterAsset: counterAsset,
    counterAmount: counterAmount,
    paymentRequestId: paymentRequestId,
    apiTxId: apiTxId ?? this.apiTxId,
    apiStatus: apiStatus ?? this.apiStatus,
    confirmations: confirmations ?? this.confirmations,
    requiredConfirmations: requiredConfirmations ?? this.requiredConfirmations,
    read: read ?? this.read,
  );

  ChainTx toChainTx() => ChainTx(
    hash: hash,
    assetId: assetId,
    direction: TxDirection.outgoing,
    amount: amount,
    counterparty: to,
    timestamp: createdAt,
    status: status,
    fee: fee,
    feeAssetId: feeAsset,
    kind: kind,
    simulated: mode == AppMode.demo,
  );

  Map<String, Object?> toJson() => {
    'hash': hash,
    'assetId': assetId.code,
    'mode': mode.wire,
    'kind': kind.name,
    'from': from,
    'to': to,
    'amount': amount.toString(),
    'createdAt': createdAt.millisecondsSinceEpoch,
    'status': status.name,
    'idempotencyKey': idempotencyKey,
    'fee': fee?.toString(),
    'feeAsset': feeAsset?.code,
    'counterAsset': counterAsset?.code,
    'counterAmount': counterAmount?.toString(),
    'paymentRequestId': paymentRequestId,
    'apiTxId': apiTxId,
    'apiStatus': apiStatus,
    'confirmations': confirmations,
    'requiredConfirmations': requiredConfirmations,
    'read': read,
  };
}

class OutboxNotifier extends Notifier<List<OutboxEntry>> {
  static const storageKey = 'monvex.outbox.v1';
  static const _max = 200;
  bool _polling = false;

  @override
  List<OutboxEntry> build() {
    final timer = Timer.periodic(const Duration(seconds: 15), (_) => poll());
    ref.onDispose(timer.cancel);
    final raw = ref.watch(kvStoreProvider).getString(storageKey);
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          OutboxEntry.fromJson(e as Map<String, dynamic>),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _save() => ref
      .read(kvStoreProvider)
      .setString(storageKey, jsonEncode([for (final e in state) e.toJson()]));

  Future<void> add(OutboxEntry entry) async {
    state = [entry, ...state].take(_max).toList();
    await _save();
    unawaited(poll());
  }

  OutboxEntry? byHash(String hash) {
    for (final e in state) {
      if (e.hash.toLowerCase() == hash.toLowerCase()) return e;
    }
    return null;
  }

  Future<void> markAllRead() async {
    state = [for (final e in state) e.read ? e : e.copyWith(read: true)];
    await _save();
  }

  Future<void> clear() async {
    state = const [];
    await ref.read(kvStoreProvider).remove(storageKey);
  }

  /// Updates pending entries from the chain and, when signed in on TESTNET, reports transfers to
  /// the API so the server tracks confirmations. Never marks anything confirmed on its own.
  Future<void> poll() async {
    if (_polling || !ref.mounted) return;
    _polling = true;
    try {
      final mode = ref.read(settingsProvider).mode;
      final backend = ref.read(walletBackendProvider);
      final api = ref.read(apiClientProvider);
      final next = [...state];
      var changed = false;
      for (var i = 0; i < next.length; i++) {
        var e = next[i];
        if (e.mode != mode) continue;
        if (e.status == TxStatus.pending) {
          try {
            final s = await backend.status(e.assetId, e.hash);
            if (s != e.status) {
              e = e.copyWith(status: s);
              changed = true;
            }
          } catch (_) {
            // Try again on the next tick.
          }
        }
        if (mode == AppMode.testnet &&
            api.hasSession &&
            e.kind == TxKind.transfer) {
          try {
            if (e.apiTxId == null) {
              final t = await api.reportTransaction(
                assetId: e.assetId.code,
                from: e.from,
                to: e.to,
                amount: e.amount,
                fee: e.fee,
                txHash: e.hash,
                paymentRequestId: e.paymentRequestId,
                idempotencyKey: e.idempotencyKey,
              );
              e = e.copyWith(
                apiTxId: t.id,
                apiStatus: t.status,
                confirmations: t.confirmations,
                requiredConfirmations: t.requiredConfirmations,
              );
              changed = true;
            } else if (e.apiStatus == 'pending') {
              final t = await api.transaction(e.apiTxId!);
              if (t.status != e.apiStatus ||
                  t.confirmations != e.confirmations) {
                e = e.copyWith(
                  apiStatus: t.status,
                  confirmations: t.confirmations,
                  requiredConfirmations: t.requiredConfirmations,
                );
                changed = true;
              }
            }
          } on ApiException {
            // The API is optional; the wallet keeps working without it.
          }
        }
        next[i] = e;
      }
      if (changed && ref.mounted) {
        state = next;
        await _save();
        ref.invalidate(balancesProvider);
      }
    } finally {
      _polling = false;
    }
  }
}

final outboxProvider = NotifierProvider<OutboxNotifier, List<OutboxEntry>>(
  OutboxNotifier.new,
);

enum SecurityEvent {
  created,
  unlockPin,
  unlockBio,
  pinFailed,
  pinChanged,
  seedViewed,
  bioOn,
  bioOff,
}

class SecurityLogEntry {
  const SecurityLogEntry(this.event, this.at);
  final SecurityEvent event;
  final DateTime at;
}

/// Local list of security events, shown in Security settings. Contains no secrets.
class SecurityLogNotifier extends Notifier<List<SecurityLogEntry>> {
  static const storageKey = 'monvex.securityLog.v1';

  @override
  List<SecurityLogEntry> build() {
    final raw = ref.watch(kvStoreProvider).getString(storageKey);
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          if (SecurityEvent.values.any((v) => v.name == e['e']))
            SecurityLogEntry(
              SecurityEvent.values.firstWhere((v) => v.name == e['e']),
              DateTime.fromMillisecondsSinceEpoch((e['t'] as num).toInt()),
            ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> record(SecurityEvent event) async {
    state = [
      SecurityLogEntry(event, DateTime.now()),
      ...state,
    ].take(50).toList();
    await ref
        .read(kvStoreProvider)
        .setString(
          storageKey,
          jsonEncode([
            for (final e in state)
              {'e': e.event.name, 't': e.at.millisecondsSinceEpoch},
          ]),
        );
  }

  Future<void> clear() async {
    state = const [];
    await ref.read(kvStoreProvider).remove(storageKey);
  }
}

final securityLogProvider =
    NotifierProvider<SecurityLogNotifier, List<SecurityLogEntry>>(
      SecurityLogNotifier.new,
    );

/// Notifications from the API for the signed-in account; empty without an account.
final apiNotificationsProvider = FutureProvider<List<ApiNotification>>((
  ref,
) async {
  final user = await ref.watch(accountProvider.future);
  if (user == null) return const [];
  return ref.watch(apiClientProvider).notifications();
});

final unreadCountProvider = Provider<int>((ref) {
  final mode = ref.watch(settingsProvider.select((s) => s.mode));
  final local = ref
      .watch(outboxProvider)
      .where((e) => e.mode == mode && !e.read)
      .length;
  final remote = ref.watch(apiNotificationsProvider).value ?? const [];
  return local + remote.where((n) => n.readAt == null).length;
});
