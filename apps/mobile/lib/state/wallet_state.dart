import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_mode.dart';
import '../config/assets.dart';
import '../config/constants.dart';
import '../core/api/api_client.dart';
import '../core/api/models.dart';
import '../core/chain/models.dart';
import '../core/crypto/amount.dart';
import '../core/crypto/hd_wallet.dart';
import '../core/market/market.dart';
import 'activity_state.dart';
import 'core_providers.dart';

enum SessionPhase { loading, noWallet, locked, unlocked, storageError }

@immutable
class SessionState {
  const SessionState(this.phase, [this.addresses]);
  final SessionPhase phase;

  /// Public addresses only. The recovery phrase is never part of app state.
  final WalletAddresses? addresses;
}

class SessionNotifier extends Notifier<SessionState> {
  @override
  SessionState build() {
    _init();
    return const SessionState(SessionPhase.loading);
  }

  Future<void> _init() async {
    try {
      final vault = ref.read(vaultProvider);
      if (!await vault.hasWallet()) {
        state = const SessionState(SessionPhase.noWallet);
        return;
      }
      state = SessionState(SessionPhase.locked, await vault.addresses());
    } catch (_) {
      state = const SessionState(SessionPhase.storageError);
    }
  }

  Future<void> retry() async {
    state = const SessionState(SessionPhase.loading);
    await _init();
  }

  void unlock() {
    if (state.addresses != null) {
      state = SessionState(SessionPhase.unlocked, state.addresses);
    }
  }

  void lock() {
    if (state.phase == SessionPhase.unlocked) {
      state = SessionState(SessionPhase.locked, state.addresses);
    }
  }

  void walletReady(WalletAddresses addresses) =>
      state = SessionState(SessionPhase.unlocked, addresses);

  /// Removes the wallet and all local data of this device.
  Future<void> erase() async {
    await ref.read(vaultProvider).erase();
    await ref.read(demoLedgerProvider).reset();
    await ref.read(outboxProvider.notifier).clear();
    await ref.read(securityLogProvider.notifier).clear();
    state = const SessionState(SessionPhase.noWallet);
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);

/// A phrase between "create/import" and "PIN saved". In memory only; cleared when the vault
/// stores it or the flow is abandoned.
class WalletDraft {
  const WalletDraft(this.mnemonic, {required this.imported});
  final String mnemonic;
  final bool imported;
}

class WalletDraftNotifier extends Notifier<WalletDraft?> {
  @override
  WalletDraft? build() => null;

  void set(WalletDraft draft) => state = draft;

  void clear() => state = null;
}

final walletDraftProvider = NotifierProvider<WalletDraftNotifier, WalletDraft?>(
  WalletDraftNotifier.new,
);

class AccountNotifier extends AsyncNotifier<ApiUser?> {
  @override
  Future<ApiUser?> build() async {
    final api = ref.watch(apiClientProvider);
    api.onSignedOut = () {
      if (ref.mounted) state = const AsyncData(null);
    };
    return api.restore();
  }

  /// Started without a connection: keep trying, less and less often, instead of looking signed out.
  static Duration? retry(int count, Object error) =>
      error is ApiException && error.retryable
      ? Duration(seconds: math.min(60, 2 << math.min(count, 5)))
      : null;

  Future<void> signIn(String email, String password) async {
    final user = await ref.read(apiClientProvider).login(email, password);
    state = AsyncData(user);
  }

  Future<void> signUp(String email, String password, String? name) async {
    final user = await ref
        .read(apiClientProvider)
        .register(email, password, displayName: name);
    state = AsyncData(user);
  }

  Future<void> rename(String name) async {
    state = AsyncData(
      await ref.read(apiClientProvider).updateMe(displayName: name),
    );
  }

  Future<void> signOut() async {
    await ref.read(apiClientProvider).logout();
    state = const AsyncData(null);
  }
}

final accountProvider = AsyncNotifierProvider<AccountNotifier, ApiUser?>(
  AccountNotifier.new,
  retry: AccountNotifier.retry,
);

/// Market prices from the API. DEMO falls back to labelled demo prices; TESTNET hides fiat values.
final pricesProvider = FutureProvider<PriceBook?>((ref) async {
  final mode = ref.watch(settingsProvider.select((s) => s.mode));
  try {
    return PriceBook.fromApi(await ref.watch(apiClientProvider).prices());
  } catch (_) {
    return mode == AppMode.demo ? demoPrices(DateTime.now()) : null;
  }
});

class AssetBalance {
  const AssetBalance(this.asset, this.address, {this.amount, this.error});
  final AssetInfo asset;
  final String address;

  /// The last known amount when [stale].
  final BigInt? amount;
  final Object? error;
  bool get stale => error != null;

  double? fiatValue(PriceBook? prices, Fiat fiat) {
    final p = prices?.price(asset.id, fiat);
    final a = amount;
    return p == null || a == null ? null : toDouble(a, asset.decimals) * p;
  }
}

/// Amounts seen since the app started, shown (and marked) while the network cannot be reached.
final _lastAmountsProvider = Provider<Map<(AppMode, AssetId, String), BigInt>>(
  (ref) => {},
);

final balancesProvider = FutureProvider<List<AssetBalance>>((ref) async {
  final addresses = ref.watch(sessionProvider.select((s) => s.addresses));
  if (addresses == null) return const [];
  final mode = ref.watch(settingsProvider.select((s) => s.mode));
  final backend = ref.watch(walletBackendProvider);
  final last = ref.watch(_lastAmountsProvider);
  return Future.wait(
    assetsForMode(mode).map((asset) async {
      final address = addresses.forChain(asset.chain);
      final key = (mode, asset.id, address);
      try {
        final amount = await backend.balance(asset.id, address);
        last[key] = amount;
        return AssetBalance(asset, address, amount: amount);
      } catch (e) {
        return AssetBalance(asset, address, amount: last[key], error: e);
      }
    }),
  );
});

enum NetworkStatus { online, connecting, offline }

/// Offline means that no network answered the last refresh.
final networkStatusProvider = Provider<NetworkStatus>((ref) {
  final balances = ref.watch(balancesProvider);
  final items = balances.value;
  final offline =
      items != null && items.isNotEmpty && items.every((b) => b.stale);
  if (!offline) return NetworkStatus.online;
  return balances.isLoading ? NetworkStatus.connecting : NetworkStatus.offline;
});

/// Fiat value of all assets with a known amount, or null without prices.
double? totalValue(List<AssetBalance> balances, PriceBook? prices, Fiat fiat) {
  if (prices == null) return null;
  double? sum;
  for (final b in balances) {
    final v = b.fiatValue(prices, fiat);
    if (v != null) sum = (sum ?? 0) + v;
  }
  return sum;
}

/// How much the current holdings gained or lost in 24 hours. Null unless it is known for every one of them.
({double amount, double percent})? change24h(
  List<AssetBalance> balances,
  PriceBook? prices,
  Fiat fiat,
) {
  if (prices == null) return null;
  var now = 0.0, before = 0.0;
  for (final b in balances) {
    if ((b.amount ?? BigInt.zero) == BigInt.zero) continue;
    final v = b.fiatValue(prices, fiat);
    final c = prices.change(b.asset.id);
    if (v == null || c == null || c <= -100) return null;
    now += v;
    before += v / (1 + c / 100);
  }
  if (before == 0) return null;
  return (amount: now - before, percent: (now / before - 1) * 100);
}

typedef ChartKey = ({String id, Fiat fiat, ChartRange range});

/// Price history, kept for two minutes so that switching ranges back and forth does not ask again.
final chartProvider = FutureProvider.autoDispose.family<PriceSeries, ChartKey>((
  ref,
  key,
) async {
  ref.watch(settingsProvider.select((s) => s.mode));
  final json = await ref
      .watch(apiClientProvider)
      .chart(key.id, key.fiat.code.toLowerCase(), key.range.wire);
  final link = ref.keepAlive();
  final timer = Timer(const Duration(minutes: 2), link.close);
  ref.onDispose(timer.cancel);
  return PriceSeries.fromApi(json);
}, retry: (_, _) => null);

/// Today's holdings valued at past prices.
final portfolioChartProvider = FutureProvider.autoDispose
    .family<PriceSeries, ChartRange>((ref, range) async {
      final fiat = ref.watch(settingsProvider.select((s) => s.fiat));
      final held = [
        for (final b in await ref.watch(balancesProvider.future))
          if ((b.amount ?? BigInt.zero) > BigInt.zero) b,
      ];
      final amounts = <String, double>{};
      for (final b in held) {
        amounts.update(
          b.asset.coingeckoId,
          (v) => v + toDouble(b.amount!, b.asset.decimals),
          ifAbsent: () => toDouble(b.amount!, b.asset.decimals),
        );
      }
      final series = await Future.wait([
        for (final id in amounts.keys)
          ref.watch(chartProvider((id: id, fiat: fiat, range: range)).future),
      ]);
      return combineSeries([
        for (final (i, amount) in amounts.values.indexed) (amount, series[i]),
      ]);
    }, retry: (_, _) => null);

class HistoryResult {
  const HistoryResult(this.items, this.failed);
  final List<ChainTx> items;
  final List<AssetId> failed;
}

final _dust = toBaseUnits(usdtDustThreshold, 6);

/// Incoming USDT below the dust threshold is a common address-poisoning trick.
bool isLikelySpam(ChainTx tx) =>
    tx.direction == TxDirection.incoming &&
    (tx.assetId == AssetId.usdtNile || tx.assetId == AssetId.usdtSepolia) &&
    tx.amount < _dust;

/// What the network indexers know. Reading or polling the local list does not reload it.
final chainHistoryProvider = FutureProvider<HistoryResult>((ref) async {
  final addresses = ref.watch(sessionProvider.select((s) => s.addresses));
  if (addresses == null) return const HistoryResult([], []);
  final mode = ref.watch(settingsProvider.select((s) => s.mode));
  final backend = ref.watch(walletBackendProvider);
  final failed = <AssetId>[];
  final lists = await Future.wait(
    assetsForMode(mode).map((asset) async {
      try {
        return await backend.history(asset.id, addresses.forChain(asset.chain));
      } catch (_) {
        failed.add(asset.id);
        return const <ChainTx>[];
      }
    }),
  );
  return HistoryResult(lists.expand((l) => l).toList(), failed);
});

/// Network history plus transfers from this phone that no indexer lists yet, newest first.
final historyProvider = Provider<AsyncValue<HistoryResult>>((ref) {
  final mode = ref.watch(settingsProvider.select((s) => s.mode));
  final outbox = ref.watch(outboxProvider);
  return ref.watch(chainHistoryProvider).whenData((chain) {
    final known = {for (final t in chain.items) t.hash.toLowerCase()};
    final items = [
      ...chain.items,
      for (final e in outbox)
        if (e.mode == mode &&
            e.kind == TxKind.transfer &&
            !known.contains(e.hash.toLowerCase()))
          e.toChainTx(),
    ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return HistoryResult(items, chain.failed);
  });
});

/// Refresh everything that depends on balances after a send, swap, buy or sell.
extension WalletRefresh on WidgetRef {
  void refreshWallet() {
    invalidate(balancesProvider);
    invalidate(chainHistoryProvider);
  }
}

/// Amounts masked on screen. Starts from the "hide balance on launch" setting.
class BalancesHiddenNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(settingsProvider).hideBalances;

  void toggle() => state = !state;
}

final balancesHiddenProvider = NotifierProvider<BalancesHiddenNotifier, bool>(
  BalancesHiddenNotifier.new,
);
