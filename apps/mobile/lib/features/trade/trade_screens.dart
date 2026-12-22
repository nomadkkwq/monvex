import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_mode.dart';
import '../../config/assets.dart';
import '../../config/constants.dart';
import '../../core/api/api_client.dart';
import '../../core/chain/models.dart';
import '../../core/crypto/amount.dart';
import '../../core/demo/demo_ledger.dart';
import '../../core/market/market.dart';
import '../../l10n/app_localizations.dart';
import '../../state/activity_state.dart';
import '../../state/core_providers.dart';
import '../../state/wallet_state.dart';
import '../../ui/common.dart';
import '../../ui/format.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../auth/authorize.dart';
import '../wallet/asset_picker.dart';

/// Shown instead of swap, buy and sell outside DEMO: these need partners that are not connected,
/// so the app says so instead of pretending.
class NotConfiguredView extends StatelessWidget {
  const NotConfiguredView({
    super.key,
    required this.name,
    required this.needsPartner,
  });
  final String name;
  final bool needsPartner;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PageBody(
      children: [
        const SizedBox(height: 24),
        const Center(
          child: IconTile(
            Icons.power_off_rounded,
            size: 72,
            color: MvxColors.muted,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '${l.integrationsNotConfiguredTitle} · NOT_CONFIGURED',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: MvxColors.warning,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Text(
          needsPartner ? l.integrationsNeedsPartner : l.integrationsNeedsSetup,
          textAlign: TextAlign.center,
          style: const TextStyle(color: MvxColors.muted, height: 1.4),
        ),
        const SizedBox(height: 24),
        OutlinedButton(
          onPressed: () => context.push('/settings/mode'),
          child: Text(l.integrationsOpenModes),
        ),
      ],
    );
  }
}

class _DoneView extends StatelessWidget {
  const _DoneView({
    required this.title,
    required this.summary,
    required this.note,
  });
  final String title;
  final String summary;
  final String note;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PageBody(
      bottom: FilledButton(
        onPressed: () => context.go('/wallet'),
        child: Text(l.resultDone),
      ),
      children: [
        const SizedBox(height: 24),
        const ResultMark(ResultTone.success),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          summary,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        Notice(note, tone: NoticeTone.demo),
      ],
    );
  }
}

String? _quoteMessage(
  AppLocalizations l,
  QuoteError e,
  Fiat fiat,
  PriceBook prices,
  String locale,
) {
  final limits = rampLimits(fiat, prices);
  return switch (e) {
    QuoteError.noPrice => l.homeNoPrices,
    QuoteError.tooSmall => l.swapTooSmall,
    QuoteError.belowMin =>
      limits == null
          ? l.swapTooSmall
          : l.buyMin(formatFiat(limits.min, fiat, locale)),
    QuoteError.aboveMax =>
      limits == null
          ? l.errorsGeneric
          : l.buyMax(formatFiat(limits.max, fiat, locale)),
    QuoteError.sameAsset => null,
  };
}

BigInt? _balance(WidgetRef ref, AssetId id) {
  for (final b in ref.watch(balancesProvider).value ?? const <AssetBalance>[]) {
    if (b.asset.id == id) return b.amount;
  }
  return null;
}

AssetId _firstAsset(AppMode mode, {AssetId? not}) =>
    assetsForMode(mode)
        .firstWhere((a) => a.id != not, orElse: () => allAssets.first)
        .id;

TextInputFormatter _amountFormatter(int decimals) =>
    TextInputFormatter.withFunction((oldV, newV) {
      final s = sanitizeAmountInput(newV.text, decimals);
      return TextEditingValue(
        text: s,
        selection: TextSelection.collapsed(offset: s.length),
      );
    });

Future<void> _record(
  WidgetRef ref, {
  required String hash,
  required AssetId assetId,
  required TxKind kind,
  required String from,
  required String to,
  required BigInt amount,
  AssetId? counterAsset,
  BigInt? counterAmount,
}) => ref
    .read(outboxProvider.notifier)
    .add(
      OutboxEntry(
        hash: hash,
        assetId: assetId,
        mode: AppMode.demo,
        kind: kind,
        from: from,
        to: to,
        amount: amount,
        createdAt: DateTime.now(),
        status: TxStatus.pending,
        idempotencyKey: newIdempotencyKey(),
        counterAsset: counterAsset,
        counterAmount: counterAmount,
      ),
    );

class SwapScreen extends ConsumerStatefulWidget {
  const SwapScreen({super.key});

  @override
  ConsumerState<SwapScreen> createState() => _SwapScreenState();
}

class _SwapScreenState extends ConsumerState<SwapScreen> {
  late AssetId _from = _firstAsset(AppMode.demo);
  late AssetId _to = _firstAsset(AppMode.demo, not: _from);
  final _amount = TextEditingController();
  bool _busy = false;
  SwapQuote? _done;
  int _flips = 0;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _submit(SwapQuote q) async {
    final l = context.l10n;
    final addresses = ref.read(sessionProvider).addresses!;
    final ledger = ref.read(demoLedgerProvider);
    final fromAddress = addresses.forChain(assetInfo(q.from).chain);
    final toAddress = addresses.forChain(assetInfo(q.to).chain);
    setState(() => _busy = true);
    try {
      final hash = await authorize<String>(
        context,
        ref,
        reason: l.swapAuthReason,
        action: (_) => ledger.swap(
          (assetId: q.from, address: fromAddress, amount: q.give),
          (assetId: q.to, address: toAddress, amount: q.receive),
        ),
      );
      if (hash == null) return;
      await _record(
        ref,
        hash: hash,
        assetId: q.from,
        kind: TxKind.swap,
        from: fromAddress,
        to: swapCounterparty,
        amount: q.give,
        counterAsset: q.to,
        counterAmount: q.receive,
      );
      ref.refreshWallet();
      if (mounted) setState(() => _done = q);
    } catch (e) {
      if (mounted) showSnack(context, describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final mode = ref.watch(settingsProvider.select((s) => s.mode));
    if (mode != AppMode.demo) {
      return Scaffold(
        appBar: AppBar(title: Text(l.swapTitle)),
        body: NotConfiguredView(
          name: l.integrationsNameSwap,
          needsPartner: false,
        ),
      );
    }
    final done = _done;
    if (done != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.swapTitle)),
        body: _DoneView(
          title: l.swapSuccessTitle,
          summary:
              '${formatCrypto(done.give, assetInfo(done.from))} → ${formatCrypto(done.receive, assetInfo(done.to))}',
          note: l.demoSwapNote,
        ),
      );
    }
    final from = assetInfo(_from);
    final to = assetInfo(_to);
    final prices = ref.watch(pricesProvider).value;
    final balance = _balance(ref, _from);
    SwapQuote? quote;
    String? error;
    try {
      final give = toBaseUnits(_amount.text, from.decimals);
      if (give > BigInt.zero && prices != null) {
        if (balance != null && give > balance) {
          error = l.sendErrorsInsufficientFunds;
        } else {
          quote = quoteSwap(_from, _to, give, prices);
        }
      }
    } on AmountException {
      if (_amount.text.isNotEmpty) error = l.sendErrorsAmountFormat;
    } on QuoteException catch (e) {
      error = _quoteMessage(l, e.error, Fiat.usd, prices!, context.localeTag);
    }
    return Scaffold(
      appBar: AppBar(title: Text(l.swapTitle)),
      body: PageBody(
        bottom: PrimaryButton(
          label: l.swapSubmit,
          busy: _busy,
          onPressed: quote == null || error != null
              ? null
              : () => _submit(quote!),
        ),
        children: [
          Notice(l.demoSwapBadge, tone: NoticeTone.demo),
          const SizedBox(height: 16),
          PickerTile(
            label: l.swapFrom,
            value: '${from.symbol} · ${from.network}',
            leading: AssetAvatar(from, size: 36),
            onTap: () async {
              final p = await pickAsset(
                context,
                ref,
                title: l.swapFrom,
                exclude: _to,
              );
              if (p?.asset != null) {
                setState(() {
                  _from = p!.asset!;
                  _amount.clear();
                });
              }
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [_amountFormatter(from.decimals)],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l.swapAmount,
              suffixText: from.symbol,
              errorText: error,
              helperText: balance == null
                  ? null
                  : '${l.sendAvailable}: ${formatCrypto(balance, from)}',
            ),
          ),
          Center(
            child: IconButton.filledTonal(
              tooltip: l.swapFlip,
              icon: AnimatedRotation(
                turns: _flips / 2,
                duration: MvxMotion.of(context, MvxMotion.base),
                curve: MvxMotion.enter,
                child: const Icon(Icons.swap_vert_rounded),
              ),
              onPressed: () => setState(() {
                Haptics.select();
                _flips++;
                final t = _from;
                _from = _to;
                _to = t;
                _amount.clear();
              }),
            ),
          ),
          PickerTile(
            label: l.swapTo,
            value: '${to.symbol} · ${to.network}',
            leading: AssetAvatar(to, size: 36),
            onTap: () async {
              final p = await pickAsset(
                context,
                ref,
                title: l.swapTo,
                exclude: _from,
              );
              if (p?.asset != null) setState(() => _to = p!.asset!);
            },
          ),
          if (quote != null) ...[
            const SizedBox(height: 16),
            MvxCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Column(
                  children: [
                    InfoRow(l.swapYouGet, formatCrypto(quote.receive, to)),
                    InfoRow(
                      l.swapRate,
                      '1 ${from.symbol} ≈ ${quote.rate.toStringAsPrecision(6)} ${to.symbol}',
                    ),
                    InfoRow(
                      l.swapFee(SwapConfig.demoFeePct.toString()),
                      formatCrypto(quote.fee, from),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (prices?.synthetic == true) ...[
            const SizedBox(height: 12),
            Text(
              l.pricesDemoNote,
              style: const TextStyle(color: MvxColors.subtle, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shared quote countdown for buy and sell: quotes expire after [RampConfig.quoteTtl].
mixin _QuoteClock<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Timer? _clock;
  DateTime _quotedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (DateTime.now().difference(_quotedAt) >= RampConfig.quoteTtl) {
        _quotedAt = DateTime.now();
        ref.invalidate(pricesProvider);
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  int get secondsLeft =>
      (RampConfig.quoteTtl - DateTime.now().difference(_quotedAt)).inSeconds
          .clamp(0, 99);

  void requote() => _quotedAt = DateTime.now();
}

class BuyScreen extends ConsumerStatefulWidget {
  const BuyScreen({super.key});

  @override
  ConsumerState<BuyScreen> createState() => _BuyScreenState();
}

class _BuyScreenState extends ConsumerState<BuyScreen> with _QuoteClock {
  AssetId _asset = _firstAsset(AppMode.demo);
  final _amount = TextEditingController();
  bool _busy = false;
  RampQuote? _done;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _submit(RampQuote q) async {
    final l = context.l10n;
    final address = ref
        .read(sessionProvider)
        .addresses!
        .forChain(assetInfo(q.assetId).chain);
    final ledger = ref.read(demoLedgerProvider);
    setState(() => _busy = true);
    try {
      final hash = await authorize<String>(
        context,
        ref,
        reason: l.buyAuthReason,
        action: (_) =>
            ledger.ramp(TxKind.buy, q.assetId, address, q.cryptoAmount),
      );
      if (hash == null) return;
      await _record(
        ref,
        hash: hash,
        assetId: q.assetId,
        kind: TxKind.buy,
        from: rampCounterparty,
        to: address,
        amount: q.cryptoAmount,
      );
      ref.refreshWallet();
      if (mounted) setState(() => _done = q);
    } catch (e) {
      if (mounted) showSnack(context, describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    if (settings.mode != AppMode.demo) {
      return Scaffold(
        appBar: AppBar(title: Text(l.buyTitle)),
        body: NotConfiguredView(
          name: l.integrationsNameOnRamp,
          needsPartner: true,
        ),
      );
    }
    final locale = context.localeTag;
    final done = _done;
    if (done != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.buyTitle)),
        body: _DoneView(
          title: l.buySuccessTitle,
          summary: formatCrypto(done.cryptoAmount, assetInfo(done.assetId)),
          note: l.demoCreditedNote,
        ),
      );
    }
    final a = assetInfo(_asset);
    final fiat = settings.fiat;
    final prices = ref.watch(pricesProvider).value;
    final limits = prices == null ? null : rampLimits(fiat, prices);
    RampQuote? quote;
    String? error;
    final value = double.tryParse(_amount.text);
    if (prices != null && value != null && value > 0) {
      try {
        quote = quoteBuy(_asset, fiat, value, prices, DateTime.now());
      } on QuoteException catch (e) {
        error = _quoteMessage(l, e.error, fiat, prices, locale);
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text(l.buyTitle)),
      body: PageBody(
        bottom: PrimaryButton(
          label: l.buyBuy,
          busy: _busy,
          onPressed: quote == null ? null : () => _submit(quote!),
        ),
        children: [
          Notice(l.demoPaymentNotProcessed, tone: NoticeTone.demo),
          const SizedBox(height: 16),
          PickerTile(
            label: l.buyAsset,
            value: '${a.symbol} · ${a.network}',
            leading: AssetAvatar(a, size: 36),
            onTap: () async {
              final p = await pickAsset(context, ref, title: l.buyAsset);
              if (p?.asset != null) setState(() => _asset = p!.asset!);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [_amountFormatter(2)],
            onChanged: (_) => setState(requote),
            decoration: InputDecoration(
              labelText: l.buyYouPay,
              suffixText: fiat.code,
              errorText: error,
              helperText: limits == null
                  ? null
                  : l.buyLimits(
                      formatFiat(limits.min, fiat, locale),
                      formatFiat(limits.max, fiat, locale),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          if (quote == null)
            Text(
              l.buyEnterAmount,
              style: const TextStyle(color: MvxColors.muted),
            )
          else
            MvxCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Column(
                  children: [
                    InfoRow(
                      l.buyYouGet(
                        formatAmount(quote.cryptoAmount, a.decimals),
                        a.symbol,
                      ),
                      '',
                    ),
                    InfoRow(
                      l.buyRate,
                      '1 ${a.symbol} = ${formatFiat(quote.rate, fiat, locale)}',
                    ),
                    InfoRow(
                      l.buyProviderFee(RampConfig.providerFeePct.toString()),
                      formatFiat(quote.providerFee, fiat, locale),
                    ),
                    InfoRow(
                      l.buyNetworkFee,
                      formatFiat(quote.networkFee, fiat, locale),
                    ),
                    InfoRow(
                      l.buyTotal,
                      formatFiat(quote.fiatAmount, fiat, locale),
                    ),
                    InfoRow(
                      l.buyMethod,
                      '${l.buyCard} •••• ${RampConfig.demoCardLast4}',
                    ),
                    InfoRow(l.buyPayTo, l.buyDemoMerchant),
                  ],
                ),
              ),
            ),
          if (quote != null) ...[
            const SizedBox(height: 8),
            Text(
              l.buyRefreshIn(secondsLeft.toString()),
              style: const TextStyle(color: MvxColors.subtle, fontSize: 12),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            l.buyPartnerNote,
            style: const TextStyle(
              color: MvxColors.subtle,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class SellScreen extends ConsumerStatefulWidget {
  const SellScreen({super.key});

  @override
  ConsumerState<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends ConsumerState<SellScreen> with _QuoteClock {
  AssetId _asset = _firstAsset(AppMode.demo);
  final _amount = TextEditingController();
  final _card = TextEditingController();
  bool _busy = false;
  RampQuote? _done;

  @override
  void dispose() {
    _amount.dispose();
    _card.clear();
    _card.dispose();
    super.dispose();
  }

  Future<void> _submit(RampQuote q) async {
    final l = context.l10n;
    final address = ref
        .read(sessionProvider)
        .addresses!
        .forChain(assetInfo(q.assetId).chain);
    final ledger = ref.read(demoLedgerProvider);
    setState(() => _busy = true);
    try {
      final hash = await authorize<String>(
        context,
        ref,
        reason: l.sellAuthReason,
        action: (_) =>
            ledger.ramp(TxKind.sell, q.assetId, address, q.cryptoAmount),
      );
      if (hash == null) return;
      _card.clear();
      await _record(
        ref,
        hash: hash,
        assetId: q.assetId,
        kind: TxKind.sell,
        from: address,
        to: rampCounterparty,
        amount: q.cryptoAmount,
      );
      ref.refreshWallet();
      if (mounted) setState(() => _done = q);
    } catch (e) {
      if (mounted) showSnack(context, describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    if (settings.mode != AppMode.demo) {
      return Scaffold(
        appBar: AppBar(title: Text(l.sellTitle)),
        body: NotConfiguredView(
          name: l.integrationsNameOffRamp,
          needsPartner: true,
        ),
      );
    }
    final locale = context.localeTag;
    final done = _done;
    if (done != null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.sellTitle)),
        body: _DoneView(
          title: l.sellSuccessTitle,
          summary:
              '${formatCrypto(done.cryptoAmount, assetInfo(done.assetId))} → ${formatFiat(done.fiatAmount, done.fiat, locale)}',
          note: l.demoDebitedNote,
        ),
      );
    }
    final a = assetInfo(_asset);
    final fiat = settings.fiat;
    final prices = ref.watch(pricesProvider).value;
    final balance = _balance(ref, _asset);
    RampQuote? quote;
    String? error;
    try {
      final v = toBaseUnits(_amount.text, a.decimals);
      if (v > BigInt.zero && prices != null) {
        if (balance != null && v > balance) {
          error = l.sendErrorsInsufficientFunds;
        } else {
          quote = quoteSell(_asset, fiat, v, prices, DateTime.now());
        }
      }
    } on AmountException {
      if (_amount.text.isNotEmpty) error = l.sendErrorsAmountFormat;
    } on QuoteException catch (e) {
      error = _quoteMessage(l, e.error, fiat, prices!, locale);
    }
    final cardOk = isValidCardNumber(_card.text);
    final cardError = _card.text.replaceAll(' ', '').length >= 12 && !cardOk
        ? l.sellCardInvalid
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(l.sellTitle)),
      body: PageBody(
        bottom: PrimaryButton(
          label: l.sellSell,
          busy: _busy,
          onPressed: quote == null || error != null || !cardOk
              ? null
              : () => _submit(quote!),
        ),
        children: [
          Notice(l.demoPaymentNotProcessed, tone: NoticeTone.demo),
          const SizedBox(height: 16),
          PickerTile(
            label: l.sellYouSell,
            value: '${a.symbol} · ${a.network}',
            leading: AssetAvatar(a, size: 36),
            onTap: () async {
              final p = await pickAsset(context, ref, title: l.sellYouSell);
              if (p?.asset != null) {
                setState(() {
                  _asset = p!.asset!;
                  _amount.clear();
                });
              }
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [_amountFormatter(a.decimals)],
            onChanged: (_) => setState(requote),
            decoration: InputDecoration(
              labelText: l.sellYouSell,
              suffixText: a.symbol,
              errorText: error,
              helperText: balance == null
                  ? null
                  : '${l.sendAvailable}: ${formatCrypto(balance, a)}',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _card,
            keyboardType: TextInputType.number,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[\d ]')),
              LengthLimitingTextInputFormatter(23),
            ],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l.sellCard,
              helperText: l.sellCardHint,
              errorText: cardError,
            ),
          ),
          const SizedBox(height: 16),
          if (quote == null)
            Text(
              l.sellEnterAmount,
              style: const TextStyle(color: MvxColors.muted),
            )
          else
            MvxCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Column(
                  children: [
                    InfoRow(
                      l.sellYouGet(formatFiat(quote.fiatAmount, fiat, locale)),
                      '',
                    ),
                    InfoRow(l.sellReceiveIn, fiat.code),
                    InfoRow(
                      l.buyRate,
                      '1 ${a.symbol} = ${formatFiat(quote.rate, fiat, locale)}',
                    ),
                    InfoRow(
                      l.buyProviderFee(RampConfig.providerFeePct.toString()),
                      formatFiat(quote.providerFee, fiat, locale),
                    ),
                    InfoRow(
                      l.buyNetworkFee,
                      formatFiat(quote.networkFee, fiat, locale),
                    ),
                  ],
                ),
              ),
            ),
          if (quote != null) ...[
            const SizedBox(height: 8),
            Text(
              l.buyRefreshIn(secondsLeft.toString()),
              style: const TextStyle(color: MvxColors.subtle, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
