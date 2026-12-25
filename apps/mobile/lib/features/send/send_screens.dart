import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_mode.dart';
import '../../config/assets.dart';
import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import '../../core/chain/models.dart';
import '../../core/crypto/address_validation.dart';
import '../../core/crypto/amount.dart';
import '../../core/crypto/bytes.dart';
import '../../core/crypto/hd_wallet.dart';
import '../../core/crypto/key_derivation.dart';
import '../../core/errors.dart';
import '../../core/payment_uri.dart';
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

/// Message for a scanned or pasted payment string that cannot be used.
String paymentParseMessage(AppLocalizations l, PaymentParseError e) =>
    switch (e) {
      PaymentParseError.unrecognized => l.payInvalid,
      PaymentParseError.wrongNetwork => l.payWrongNetwork,
      PaymentParseError.unsupported => l.scanUnsupported,
    };

/// Where a scanned or pasted string should lead, or a reason it is rejected.
sealed class ScanTarget {
  const ScanTarget();
}

class ScanToRequest extends ScanTarget {
  const ScanToRequest(this.publicId);
  final String publicId;
}

class ScanToPayment extends ScanTarget {
  const ScanToPayment(this.request);
  final PaymentRequest request;
}

class ScanRejected extends ScanTarget {
  const ScanRejected(this.error);
  final PaymentParseError error;
}

ScanTarget resolveScan(String raw) {
  final id = parsePaymentRequestId(raw);
  if (id != null) return ScanToRequest(id);
  return switch (parsePayment(raw)) {
    PaymentParsed(:final request) => ScanToPayment(request),
    PaymentRejected(:final error) => ScanRejected(error),
  };
}

String sendLocation(PaymentRequest r) => Uri(
  path: '/send',
  queryParameters: {
    'asset': r.assetId?.code ?? _defaultAssetFor(r.chain).code,
    'to': r.to,
    'amount': ?r.amount,
  },
).toString();

AssetId _defaultAssetFor(Chain chain) => switch (chain) {
  Chain.eth => AssetId.ethSepolia,
  Chain.tron => AssetId.trxNile,
  Chain.btc => AssetId.btcTestnet,
};

sealed class _Phase {
  const _Phase();
}

class _Form extends _Phase {
  const _Form();
}

class _Sending extends _Phase {
  const _Sending();
}

class _Sent extends _Phase {
  const _Sent(this.hash, this.amount);
  final String hash;
  final BigInt amount;
}

/// Broadcast, but the network never answered.
class _Unknown extends _Phase {
  const _Unknown(this.hash);
  final String hash;
}

class _Failed extends _Phase {
  const _Failed(this.error);
  final Object error;
}

class SendScreen extends ConsumerStatefulWidget {
  const SendScreen({
    super.key,
    this.assetCode,
    this.to,
    this.amount,
    this.requestId,
  });
  final String? assetCode;
  final String? to;
  final String? amount;
  final String? requestId;

  @override
  ConsumerState<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends ConsumerState<SendScreen> {
  AssetId? _asset;
  final _to = TextEditingController();
  final _amount = TextEditingController();
  ApiPublicPaymentRequest? _request;
  String? _requestError;
  bool _requestLoading = false;
  FeeEstimate? _fee;
  bool _feeLoading = false;
  bool _feeFailed = false;
  Timer? _debounce;
  int _feeSeq = 0;

  /// Recipient and amount that [_fee] was calculated for.
  (String, String)? _feeFor;
  (String, String) get _feeInput => (_to.text.trim(), _amount.text);
  _Phase _phase = const _Form();

  @override
  void initState() {
    super.initState();
    _asset = AssetId.parse(widget.assetCode);
    _to.text = widget.to ?? '';
    final a = _asset;
    if (a != null && widget.amount != null) {
      _amount.text = sanitizeAmountInput(widget.amount!, assetInfo(a).decimals);
    }
    _to.addListener(_changed);
    _amount.addListener(_changed);
    if (widget.requestId != null) {
      _loadRequest(widget.requestId!);
    } else {
      _scheduleFee();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _to.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    _scheduleFee();
  }

  AssetInfo? get _info => _asset == null ? null : assetInfo(_asset!);

  bool get _sendable {
    final a = _info;
    if (a == null || !a.canSend) return false;
    final mode = ref.read(settingsProvider).mode;
    return assetsForMode(mode).any((x) => x.id == a.id);
  }

  String? get _validTo {
    final a = _info;
    if (a == null) return null;
    final c = checkAddress(a.chain, _to.text);
    return c is AddressOk ? c.address : null;
  }

  BigInt? get _validAmount {
    final a = _info;
    if (a == null) return null;
    try {
      final v = toBaseUnits(_amount.text, a.decimals);
      return v > BigInt.zero ? v : null;
    } on AmountException {
      return null;
    }
  }

  void _scheduleFee() {
    _debounce?.cancel();
    if (!_sendable) return;
    _debounce = Timer(const Duration(milliseconds: 500), _estimateFee);
  }

  Future<void> _estimateFee() async {
    final a = _info;
    final from = ref
        .read(sessionProvider)
        .addresses
        ?.forChain(a?.chain ?? Chain.eth);
    if (a == null || from == null) return;
    final seq = ++_feeSeq;
    final input = _feeInput;
    setState(() {
      _feeLoading = true;
      _feeFailed = false;
    });
    try {
      final fee = await ref
          .read(walletBackendProvider)
          .estimateFee(a.id, from, _validTo, _validAmount ?? BigInt.zero);
      if (!mounted || seq != _feeSeq) return;
      setState(() {
        _fee = fee;
        _feeFor = input;
      });
    } catch (_) {
      if (!mounted || seq != _feeSeq) return;
      setState(() {
        _fee = null;
        _feeFailed = true;
      });
    } finally {
      if (mounted && seq == _feeSeq) setState(() => _feeLoading = false);
    }
  }

  Future<void> _loadRequest(String publicId) async {
    final l = context.l10n;
    setState(() {
      _requestLoading = true;
      _requestError = null;
      _request = null;
    });
    try {
      final r = await ref
          .read(apiClientProvider)
          .publicPaymentRequest(publicId);
      final mode = ref.read(settingsProvider).mode;
      final asset = AssetId.parse(r.assetId);
      String? error;
      if (r.status != 'open' || r.expiresAt.isBefore(DateTime.now())) {
        error = l.payRequestExpired;
      } else if (r.mode != mode.wire) {
        error = l.payRequestModeMismatch(r.mode);
      } else if (asset == null ||
          !assetsForMode(mode).any((a) => a.id == asset) ||
          !assetInfo(asset).canSend) {
        error = l.sendNotInMode;
      } else if (checkAddress(assetInfo(asset).chain, r.receiveAddress)
          is! AddressOk) {
        error = l.payInvalid;
      }
      if (!mounted) return;
      setState(() {
        if (error != null) {
          _requestError = error;
          return;
        }
        _request = r;
        _asset = asset;
        _to.text = r.receiveAddress;
        _amount.text = fromBaseUnits(r.amount, assetInfo(asset!).decimals);
      });
      _scheduleFee();
    } catch (e) {
      if (mounted) setState(() => _requestError = describeError(l, e));
    } finally {
      if (mounted) setState(() => _requestLoading = false);
    }
  }

  void _applyScan(String raw) {
    final l = context.l10n;
    switch (resolveScan(raw)) {
      case ScanToRequest(:final publicId):
        _loadRequest(publicId);
      case ScanToPayment(:final request):
        final current = _info;
        if (current != null && current.chain != request.chain) {
          showSnack(context, l.payWrongNetwork);
          return;
        }
        final asset =
            request.assetId ?? current?.id ?? _defaultAssetFor(request.chain);
        setState(() {
          _asset = asset;
          _to.text = request.to;
          if (request.amount != null) {
            _amount.text = sanitizeAmountInput(
              request.amount!,
              assetInfo(asset).decimals,
            );
          }
        });
      case ScanRejected(:final error):
        showSnack(context, paymentParseMessage(l, error));
    }
  }

  String? _addressError(AppLocalizations l) {
    final a = _info;
    if (a == null || _to.text.trim().isEmpty) return null;
    final c = checkAddress(a.chain, _to.text);
    if (c is AddressOk) return null;
    final error = (c as AddressInvalid).error;
    final otherChain = Chain.values.any(
      (ch) => ch != a.chain && checkAddress(ch, _to.text) is AddressOk,
    );
    return switch (error) {
      AddressError.empty => null,
      AddressError.checksum => l.sendErrorsAddressChecksum,
      AddressError.network => l.sendErrorsAddressNetwork(a.chain.networkName),
      AddressError.format =>
        otherChain
            ? l.sendErrorsAddressNetwork(a.chain.networkName)
            : l.sendErrorsAddressFormat,
    };
  }

  BigInt? _balanceOf(AssetId id) {
    for (final b
        in ref.watch(balancesProvider).value ?? const <AssetBalance>[]) {
      if (b.asset.id == id) return b.amount;
    }
    return null;
  }

  String? _amountError(AppLocalizations l) {
    final a = _info;
    if (a == null || _amount.text.isEmpty) return null;
    final BigInt v;
    try {
      v = toBaseUnits(_amount.text, a.decimals);
    } on AmountException {
      return l.sendErrorsAmountFormat;
    }
    if (v <= BigInt.zero) return l.sendErrorsAmountZero;
    final balance = _balanceOf(a.id);
    if (balance == null) return null;
    if (v > balance) return l.sendErrorsInsufficientFunds;
    final fee = _fee;
    if (fee == null) return null;
    if (fee.feeAsset == a.id) {
      if (v + fee.fee > balance) return l.sendErrorsInsufficientWithFee;
    } else {
      final feeBalance = _balanceOf(fee.feeAsset) ?? BigInt.zero;
      if (feeBalance < fee.fee) {
        final feeInfo = assetInfo(fee.feeAsset);
        return l.sendErrorsNeedFeeCoin(
          fromBaseUnits(fee.fee - feeBalance, feeInfo.decimals),
          feeInfo.symbol,
        );
      }
    }
    return null;
  }

  void _max() {
    final a = _info;
    final balance = a == null ? null : _balanceOf(a.id);
    final fee = _fee;
    if (a == null || balance == null || fee == null) return;
    final max = maxSendable(balance, fee.fee, native: fee.feeAsset == a.id);
    _amount.text = fromBaseUnits(max, a.decimals);
  }

  Future<void> _review() async {
    final l = context.l10n;
    final a = _info!;
    final to = _validTo!;
    final amount = _validAmount!;
    final fee = _fee!;
    final from = ref.read(sessionProvider).addresses!.forChain(a.chain);
    final mode = ref.read(settingsProvider).mode;
    final history = ref.read(historyProvider).value?.items ?? const <ChainTx>[];
    final known = {
      for (final t in history)
        if (assetInfo(t.assetId).chain == a.chain &&
            t.direction == TxDirection.outgoing)
          t.counterparty,
      for (final e in ref.read(outboxProvider))
        if (assetInfo(e.assetId).chain == a.chain) e.to,
    };
    final confirmed = await showMvxSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ConfirmSheet(
        asset: a,
        from: from,
        to: to,
        amount: amount,
        fee: fee,
        lookalike: findLookalike(a.chain, to, known),
        unresolved: [
          for (final e in ref.read(outboxProvider))
            if (e.uncertain && e.mode == mode && e.assetId == a.id) e,
        ].firstOrNull,
        request: _request,
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _phase = const _Sending());
    final backend = ref.read(walletBackendProvider);
    final outbox = ref.read(outboxProvider.notifier);
    // Saved from inside the signing step: the wallet may lock and close this screen while the
    // network is still answering, and a transfer that was sent must never be forgotten.
    Future<void> remember(String hash, {bool uncertain = false}) => outbox.add(
      OutboxEntry(
        hash: hash,
        assetId: a.id,
        mode: mode,
        kind: TxKind.transfer,
        from: from,
        to: to,
        amount: amount,
        createdAt: DateTime.now(),
        status: TxStatus.pending,
        idempotencyKey: newIdempotencyKey(),
        fee: fee.fee,
        feeAsset: fee.feeAsset,
        paymentRequestId: _request?.publicId,
        uncertain: uncertain,
      ),
    );
    try {
      final hash = await authorize<String>(
        context,
        ref,
        reason: l.sendAuthReason(
          formatCrypto(amount, a, maxFraction: a.decimals),
        ),
        action: (mnemonic) async {
          final key = await derivePrivateKey(mnemonic, a.chain);
          try {
            if (!sameAddress(a.chain, addressFromKey(a.chain, key), from)) {
              throw const ChainException('KEY_MISMATCH');
            }
            final hash = await backend.send(
              id: a.id,
              from: from,
              to: to,
              amount: amount,
              fee: fee,
              privateKey: key,
            );
            await remember(hash);
            return hash;
          } on BroadcastUnknown catch (e) {
            await remember(e.hash, uncertain: true);
            rethrow;
          } finally {
            wipe(key);
          }
        },
      );
      if (!mounted) return;
      if (hash == null) {
        setState(() => _phase = const _Form());
        return;
      }
      ref.refreshWallet();
      setState(() => _phase = _Sent(hash, amount));
    } on BroadcastUnknown catch (e) {
      if (mounted) setState(() => _phase = _Unknown(e.hash));
    } catch (e) {
      if (mounted) setState(() => _phase = _Failed(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final a = _info;
    final phase = _phase;
    return Scaffold(
      appBar: AppBar(
        title: Text(a == null ? l.sendPickTitle : l.sendTitle(a.symbol)),
        automaticallyImplyLeading: phase is! _Sending,
      ),
      body: switch (phase) {
        _Sending() => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(l.resultSending),
            ],
          ),
        ),
        _Sent(:final hash, :final amount) => _SentView(
          asset: a!,
          hash: hash,
          amount: amount,
        ),
        _Unknown(:final hash) => _UnknownView(asset: a!, hash: hash),
        _Failed(:final error) => _FailedView(
          error: error,
          onRetry: () => setState(() => _phase = const _Form()),
        ),
        _Form() => a == null ? _pickList(l) : _form(l, a),
      },
    );
  }

  Widget _pickList(AppLocalizations l) {
    final mode = ref.watch(settingsProvider.select((s) => s.mode));
    return ListView(
      children: [
        if (_requestLoading) const LinearProgressIndicator(),
        if (_requestError != null)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Notice(_requestError!, tone: NoticeTone.danger),
          ),
        for (final asset in assetsForMode(mode))
          ListTile(
            leading: AssetAvatar(asset),
            title: Text('${asset.symbol} · ${asset.name}'),
            subtitle: Text(
              asset.canSend ? asset.network : l.sendBtcReceiveOnly,
              style: const TextStyle(color: MvxColors.muted),
            ),
            enabled: asset.canSend,
            onTap: () {
              setState(() => _asset = asset.id);
              _scheduleFee();
            },
          ),
      ],
    );
  }

  Widget _form(AppLocalizations l, AssetInfo a) {
    final mode = ref.watch(settingsProvider.select((s) => s.mode));
    final settings = ref.watch(settingsProvider);
    final prices = ref.watch(pricesProvider).value;
    final balance = _balanceOf(a.id);
    final addressError = _addressError(l);
    final amountError = _amountError(l);
    final locked = _request != null;
    final price = prices?.price(a.id, settings.fiat);
    final amount = _validAmount;
    final ready =
        _sendable &&
        _validTo != null &&
        amount != null &&
        _fee != null &&
        _feeFor == _feeInput &&
        addressError == null &&
        amountError == null;
    if (!assetsForMode(mode).any((x) => x.id == a.id)) {
      return PageBody(
        children: [Notice(l.sendNotInMode, tone: NoticeTone.warning)],
      );
    }
    if (!a.canSend) {
      return PageBody(children: [Notice(l.sendBtcReceiveOnly)]);
    }
    return PageBody(
      bottom: PrimaryButton(
        label: l.commonContinue,
        onPressed: ready ? _review : null,
      ),
      children: [
        PickerTile(
          label: l.sendNetworkSelect,
          value: '${a.symbol} · ${a.network}',
          leading: AssetAvatar(a, size: 36),
          onTap: locked
              ? null
              : () async {
                  final picked = await pickAsset(
                    context,
                    ref,
                    title: l.sendPickTitle,
                    sendableOnly: true,
                  );
                  if (picked != null &&
                      picked.asset != null &&
                      picked.asset != _asset) {
                    setState(() {
                      _asset = picked.asset;
                      _fee = null;
                      _amount.clear();
                    });
                    _scheduleFee();
                  }
                },
        ),
        if (_requestLoading)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          ),
        if (_requestError != null) ...[
          const SizedBox(height: 12),
          Notice(_requestError!, tone: NoticeTone.danger),
        ],
        if (_request != null) ...[
          const SizedBox(height: 12),
          Notice(
            [
              l.payRequestFrom(_request!.merchantName ?? _request!.publicId),
              if (_request!.memo != null) _request!.memo!,
              l.payFromQr,
            ].join('\n'),
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _to,
          readOnly: locked,
          autocorrect: false,
          enableSuggestions: false,
          maxLines: 2,
          minLines: 1,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
          decoration: InputDecoration(
            labelText: l.sendRecipient,
            errorText: addressError,
            errorMaxLines: 3,
            suffixIcon: locked
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: l.sendPaste,
                        icon: const Icon(Icons.content_paste_rounded),
                        onPressed: () async {
                          final data = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          final text = data?.text?.trim();
                          if (text == null || text.isEmpty) return;
                          if (checkAddress(a.chain, text) is AddressOk) {
                            _to.text = text;
                          } else {
                            _applyScan(text);
                          }
                        },
                      ),
                      IconButton(
                        tooltip: l.sendScan,
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        onPressed: () async {
                          final raw = await context.push<String>(
                            '/scan?pick=1',
                          );
                          if (raw != null && mounted) _applyScan(raw);
                        },
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _amount,
          readOnly: locked,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            TextInputFormatter.withFunction((oldV, newV) {
              final s = sanitizeAmountInput(newV.text, a.decimals);
              return TextEditingValue(
                text: s,
                selection: TextSelection.collapsed(offset: s.length),
              );
            }),
          ],
          decoration: InputDecoration(
            labelText: l.sendAmount,
            suffixText: a.symbol,
            errorText: amountError,
            errorMaxLines: 3,
            helperText: price != null && amount != null
                ? '≈ ${formatFiat(toDouble(amount, a.decimals) * price, settings.fiat, context.localeTag)}'
                : null,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              '${l.sendAvailable}: ${balance == null ? '—' : formatCrypto(balance, a, maxFraction: a.decimals)}',
              style: const TextStyle(color: MvxColors.muted),
            ),
            const Spacer(),
            if (!locked)
              TextButton(
                onPressed: _fee == null ? null : _max,
                child: Text(l.sendMax),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            title: Text(l.sendFeeEstimate),
            trailing: _feeLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : _fee != null
                ? Text(
                    formatCrypto(
                      _fee!.fee,
                      assetInfo(_fee!.feeAsset),
                      maxFraction: 8,
                    ),
                  )
                : _feeFailed
                ? TextButton(
                    onPressed: _estimateFee,
                    child: Text(l.commonRetry),
                  )
                : null,
            subtitle: _feeFailed
                ? Text(
                    l.sendFeeUnavailable,
                    style: const TextStyle(color: MvxColors.danger),
                  )
                : null,
          ),
        ),
        if (_fee?.tron?.activation == true) ...[
          const SizedBox(height: 12),
          Notice(l.confirmActivation, tone: NoticeTone.warning),
        ],
        const SizedBox(height: 12),
        Text(
          l.sendNetwork(a.network),
          style: const TextStyle(color: MvxColors.subtle, fontSize: 12),
        ),
      ],
    );
  }
}

class _ConfirmSheet extends StatefulWidget {
  const _ConfirmSheet({
    required this.asset,
    required this.from,
    required this.to,
    required this.amount,
    required this.fee,
    required this.lookalike,
    required this.request,
    required this.unresolved,
  });

  /// An earlier transfer of the same coin whose outcome is not known yet.
  final OutboxEntry? unresolved;
  final AssetInfo asset;
  final String from;
  final String to;
  final BigInt amount;
  final FeeEstimate fee;
  final String? lookalike;
  final ApiPublicPaymentRequest? request;

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  bool _checked = false;
  bool _repeatChecked = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final a = widget.asset;
    final feeInfo = assetInfo(widget.fee.feeAsset);
    final self = sameAddress(a.chain, widget.to, widget.from);
    final energy = widget.fee.tron?.energy;
    final unresolved = widget.unresolved;
    final canConfirm =
        (widget.lookalike == null || _checked) &&
        (unresolved == null || _repeatChecked);
    final contract = a.contract;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.confirmTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            InfoRow(l.confirmAsset, '${a.symbol} · ${a.name}'),
            InfoRow(l.confirmNetwork, a.network),
            InfoRow(
              l.confirmAction,
              contract == null
                  ? l.confirmActionCoin
                  : l.confirmActionToken(contract),
            ),
            InfoRow(l.confirmTo, widget.to),
            InfoRow(
              l.sendAmount,
              formatCrypto(widget.amount, a, maxFraction: a.decimals),
            ),
            InfoRow(
              l.confirmFee,
              formatCrypto(
                widget.fee.fee,
                feeInfo,
                maxFraction: feeInfo.decimals,
              ),
            ),
            if (energy != null && energy > BigInt.zero)
              InfoRow('', l.confirmEnergy(energy.toString())),
            if (widget.fee.feeAsset == a.id)
              InfoRow(
                l.confirmTotal,
                formatCrypto(
                  widget.amount + widget.fee.fee,
                  a,
                  maxFraction: a.decimals,
                ),
              ),
            if (widget.request != null)
              InfoRow(
                l.payRequestLabel,
                widget.request!.merchantName ?? widget.request!.publicId,
              ),
            if (self) ...[const SizedBox(height: 8), Notice(l.confirmSelfSend)],
            if (widget.fee.tron?.activation == true) ...[
              const SizedBox(height: 8),
              Notice(l.confirmActivation, tone: NoticeTone.warning),
            ],
            if (widget.lookalike != null) ...[
              const SizedBox(height: 8),
              Notice(
                '${l.confirmLookalikeTitle}\n${l.confirmLookalikeText(widget.lookalike!)}',
                tone: NoticeTone.danger,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _checked,
                onChanged: (v) => setState(() => _checked = v ?? false),
                title: Text(l.confirmLookalikeCheck),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ],
            if (unresolved != null) ...[
              const SizedBox(height: 8),
              Notice(
                l.confirmUnresolved(
                  formatCrypto(unresolved.amount, a, maxFraction: a.decimals),
                  shortAddress(unresolved.to),
                ),
                tone: NoticeTone.danger,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _repeatChecked,
                onChanged: (v) => setState(() => _repeatChecked = v ?? false),
                title: Text(l.confirmUnresolvedCheck),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: canConfirm ? () => Navigator.pop(context, true) : null,
              child: Text(l.confirmConfirm),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.commonCancel),
            ),
          ],
        ),
      ),
    );
  }
}

class _SentView extends ConsumerWidget {
  const _SentView({
    required this.asset,
    required this.hash,
    required this.amount,
  });
  final AssetInfo asset;
  final String hash;
  final BigInt amount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final demo =
        ref.watch(settingsProvider.select((s) => s.mode)) == AppMode.demo;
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
          l.resultSent,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          formatCrypto(amount, asset, maxFraction: asset.decimals),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        if (!demo) ...[
          MvxCard(
            padding: const EdgeInsets.all(16),
            child: Consumer(
              builder: (_, ref, _) {
                // Follows the network while the screen is open.
                final entry = ref.watch(
                  outboxProvider.select(
                    (o) => o.where((e) => e.hash == hash).firstOrNull,
                  ),
                );
                return TxProgress(
                  status: entry?.status ?? TxStatus.pending,
                  confirmations: entry?.confirmations,
                  required: entry?.requiredConfirmations,
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
        InfoRow(l.txHash, hash, copy: true),
        const SizedBox(height: 8),
        Notice(
          demo ? l.txDemoHash : l.resultPendingNote,
          tone: demo ? NoticeTone.demo : NoticeTone.info,
        ),
        if (!demo)
          TextButton.icon(
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: Text(l.resultOpenExplorer),
            onPressed: () => launchUrl(
              Uri.parse(asset.chain.explorerTx(hash)),
              mode: LaunchMode.externalApplication,
            ),
          ),
      ],
    );
  }
}

/// Neither success nor failure: says so, and offers no "try again" that could pay twice.
class _UnknownView extends StatelessWidget {
  const _UnknownView({required this.asset, required this.hash});
  final AssetInfo asset;
  final String hash;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PageBody(
      bottom: FilledButton(
        onPressed: () => context.go('/history'),
        child: Text(l.resultUnknownHistory),
      ),
      children: [
        const SizedBox(height: 24),
        const ResultMark(ResultTone.waiting),
        const SizedBox(height: 16),
        Text(
          l.resultUnknown,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Notice(l.resultUnknownText, tone: NoticeTone.warning),
        const SizedBox(height: 12),
        InfoRow(l.txHash, hash, copy: true),
        TextButton.icon(
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: Text(l.resultOpenExplorer),
          onPressed: () => launchUrl(
            Uri.parse(asset.chain.explorerTx(hash)),
            mode: LaunchMode.externalApplication,
          ),
        ),
      ],
    );
  }
}

class _FailedView extends StatelessWidget {
  const _FailedView({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PageBody(
      bottom: FilledButton(onPressed: onRetry, child: Text(l.resultRetry)),
      children: [
        const SizedBox(height: 24),
        const ResultMark(ResultTone.failure),
        const SizedBox(height: 16),
        Text(
          l.resultError,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Text(
          describeError(l, error),
          textAlign: TextAlign.center,
          style: const TextStyle(height: 1.4),
        ),
      ],
    );
  }
}

class ReceiveScreen extends ConsumerStatefulWidget {
  const ReceiveScreen({super.key, this.assetCode});
  final String? assetCode;

  @override
  ConsumerState<ReceiveScreen> createState() => _ReceiveScreenState();
}

class _ReceiveScreenState extends ConsumerState<ReceiveScreen> {
  late AssetId? _asset = AssetId.parse(widget.assetCode);
  final _amount = TextEditingController();
  String? _link;
  String? _amountError;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _createLink(AssetInfo a, String address) {
    final l = context.l10n;
    try {
      final v = toBaseUnits(_amount.text, a.decimals);
      if (v <= BigInt.zero) throw const AmountException('zero');
      setState(() {
        _amountError = null;
        _link = buildPaymentLink(
          a.id,
          address,
          amount: fromBaseUnits(v, a.decimals),
        );
      });
    } on AmountException {
      setState(() => _amountError = l.sendErrorsAmountFormat);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final mode = ref.watch(settingsProvider.select((s) => s.mode));
    final addresses = ref.watch(sessionProvider.select((s) => s.addresses));
    final assetId = _asset;
    if (assetId == null || addresses == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.receivePickTitle)),
        body: ListView(
          children: [
            for (final a in assetsForMode(mode))
              ListTile(
                leading: AssetAvatar(a),
                title: Text('${a.symbol} · ${a.name}'),
                subtitle: Text(
                  a.network,
                  style: const TextStyle(color: MvxColors.muted),
                ),
                onTap: () => setState(() => _asset = a.id),
              ),
          ],
        ),
      );
    }
    final a = assetInfo(assetId);
    final address = addresses.forChain(a.chain);
    final data = _link ?? address;
    return Scaffold(
      appBar: AppBar(title: Text(l.receiveTitle(a.symbol))),
      body: PageBody(
        children: [
          PickerTile(
            label: l.sendNetworkSelect,
            value: '${a.symbol} · ${a.network}',
            leading: AssetAvatar(a, size: 36),
            onTap: () async {
              final picked = await pickAsset(
                context,
                ref,
                title: l.receivePickTitle,
              );
              if (picked?.asset != null) {
                setState(() {
                  _asset = picked!.asset;
                  _link = null;
                  _amount.clear();
                });
              }
            },
          ),
          const SizedBox(height: 20),
          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(MvxRadius.card),
              ),
              child: QrImageView(
                data: data,
                size: 220,
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
                semanticsLabel: l.receiveQrLabel,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            l.receiveYourAddress,
            style: const TextStyle(color: MvxColors.muted),
          ),
          const SizedBox(height: 6),
          SelectableText(
            address,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l.receiveNetworkOnly(a.network),
            style: const TextStyle(color: MvxColors.subtle, fontSize: 12),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.copy_rounded),
            label: Text(l.commonCopy),
            onPressed: () =>
                copyToClipboard(context, address, message: l.receiveCopied),
          ),
          const SizedBox(height: 16),
          Notice(
            a.id == AssetId.usdtNile
                ? l.receiveUsdtWarning
                : l.receiveWarning(a.symbol, a.network),
            tone: NoticeTone.warning,
          ),
          SectionTitle(l.payRequestAmount),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l.payAmountLabel(a.symbol),
              errorText: _amountError,
            ),
            onChanged: (_) => setState(() => _link = null),
          ),
          const SizedBox(height: 12),
          if (_link == null)
            OutlinedButton(
              onPressed: _amount.text.isEmpty
                  ? null
                  : () => _createLink(a, address),
              child: Text(l.payCreateRequest),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => copyToClipboard(
                      context,
                      _link!,
                      message: l.payLinkCopied,
                    ),
                    child: Text(l.payCopyLink),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextButton(
                    onPressed: () => setState(() {
                      _link = null;
                      _amount.clear();
                    }),
                    child: Text(l.payClear),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// QR scanner. With [pick] the raw text is returned to the caller; otherwise the scan opens the
/// send screen for the payment it describes.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key, this.pick = false});
  final bool pick;

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _manual = TextEditingController();
  bool _handled = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _manual.dispose();
    super.dispose();
  }

  void _handle(String raw) {
    if (_handled) return;
    final text = raw.trim();
    if (text.isEmpty) return;
    if (widget.pick) {
      _handled = true;
      context.pop(text);
      return;
    }
    final l = context.l10n;
    switch (resolveScan(text)) {
      case ScanToRequest(:final publicId):
        _handled = true;
        context.pushReplacement(
          Uri(path: '/send', queryParameters: {'pr': publicId}).toString(),
        );
      case ScanToPayment(:final request):
        _handled = true;
        context.pushReplacement(sendLocation(request));
      case ScanRejected(:final error):
        Haptics.error();
        setState(() => _error = paymentParseMessage(l, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(widget.pick ? l.scanTitle : l.payScanTitle)),
      body: PageBody(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(MvxRadius.card),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _controller,
                    onDetect: (capture) {
                      for (final b in capture.barcodes) {
                        final v = b.rawValue;
                        if (v != null) {
                          _handle(v);
                          break;
                        }
                      }
                    },
                    errorBuilder: (context, error) => ColoredBox(
                      color: MvxColors.surface2,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            error.errorCode ==
                                    MobileScannerErrorCode.permissionDenied
                                ? l.scanPermission
                                : l.errorsGeneric,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          border: Border.all(color: MvxColors.accent, width: 3),
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l.payScanHint,
            textAlign: TextAlign.center,
            style: const TextStyle(color: MvxColors.muted),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Notice(_error!, tone: NoticeTone.danger),
          ],
          const SizedBox(height: 20),
          TextField(
            controller: _manual,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: l.payManualLabel,
              suffixIcon: IconButton(
                tooltip: l.sendPaste,
                icon: const Icon(Icons.content_paste_rounded),
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (data?.text != null) _manual.text = data!.text!.trim();
                },
              ),
            ),
            onSubmitted: _handle,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => _handle(_manual.text),
            child: Text(l.commonContinue),
          ),
        ],
      ),
    );
  }
}
