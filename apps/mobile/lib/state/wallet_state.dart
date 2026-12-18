import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_mode.dart';
import '../config/assets.dart';
import '../config/constants.dart';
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
    if (!api.configured) return null;
    try {
      return await api.restore();
    } catch (_) {
      return null;
    }
  }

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

  Future<void> signOut() async {
    await ref.read(apiClientProvider).logout();
    state = const AsyncData(null);
  }
}

final accountProvider = AsyncNotifierProvider<AccountNotifier, ApiUser?>(
  AccountNotifier.new,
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
  final BigInt? amount;
  final Object? error;

  double? fiatValue(PriceBook? prices, Fiat fiat) {
    final p = prices?.price(asset.id, fiat);
    final a = amount;
    return p == null || a == null ? null : toDouble(a, asset.decimals) * p;
  }
}

final balancesProvider = FutureProvider<List<AssetBalance>>((ref) async {
  final addresses = ref.watch(sessionProvider.select((s) => s.addresses));
  if (addresses == null) return const [];
  final mode = ref.watch(settingsProvider.select((s) => s.mode));
  final backend = ref.watch(walletBackendProvider);
  return Future.wait(
    assetsForMode(mode).map((asset) async {
      final address = addresses.forChain(asset.chain);
      try {
        return AssetBalance(
          asset,
          address,
          amount: await backend.balance(asset.id, address),
        );
      } catch (e) {
        return AssetBalance(asset, address, error: e);
      }
    }),
  );
});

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

final historyProvider = FutureProvider<HistoryResult>((ref) async {
  final addresses = ref.watch(sessionProvider.select((s) => s.addresses));
  if (addresses == null) return const HistoryResult([], []);
  final mode = ref.watch(settingsProvider.select((s) => s.mode));
  final backend = ref.watch(walletBackendProvider);
  final outbox = ref.watch(outboxProvider);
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
  final items = lists.expand((l) => l).toList();
  final known = items.map((t) => t.hash.toLowerCase()).toSet();
  for (final e in outbox) {
    if (e.mode != mode || known.contains(e.hash.toLowerCase())) continue;
    if (e.kind != TxKind.transfer) continue;
    items.add(e.toChainTx());
  }
  items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return HistoryResult(items, failed);
});

/// Refresh everything that depends on balances after a send, swap, buy or sell.
extension WalletRefresh on WidgetRef {
  void refreshWallet() {
    invalidate(balancesProvider);
    invalidate(historyProvider);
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
