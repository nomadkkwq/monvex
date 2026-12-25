import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crypto/mnemonic.dart';
import '../../core/security/pin_policy.dart';
import '../../core/security/vault.dart';
import '../../platform/device_security.dart';
import '../../state/activity_state.dart';
import '../../state/core_providers.dart';
import '../../state/wallet_state.dart';
import '../../ui/common.dart';
import '../../ui/pin_pad.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Step 1 of creating a wallet: the user confirms they understand what the phrase is.
class CreateWarningScreen extends ConsumerStatefulWidget {
  const CreateWarningScreen({super.key});

  @override
  ConsumerState<CreateWarningScreen> createState() =>
      _CreateWarningScreenState();
}

class _CreateWarningScreenState extends ConsumerState<CreateWarningScreen> {
  final _checked = [false, false, false];
  String? _error;

  void _continue() {
    try {
      ref
          .read(walletDraftProvider.notifier)
          .set(WalletDraft(createMnemonic(), imported: false));
      context.push('/create/phrase');
    } on UnsupportedError {
      setState(() => _error = context.l10n.errorsNoSecureRandom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final items = [l.createWarningC1, l.createWarningC2, l.createWarningC3];
    return Scaffold(
      appBar: AppBar(),
      body: PageBody(
        bottom: PrimaryButton(
          label: l.createWarningShow,
          onPressed: _checked.every((c) => c) ? _continue : null,
        ),
        children: [
          Text(
            l.createWarningTitle,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 24),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: CheckboxListTile(
                  value: _checked[i],
                  onChanged: (v) => setState(() => _checked[i] = v ?? false),
                  title: Text(items[i]),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ),
            ),
          if (_error != null) Notice(_error!, tone: NoticeTone.danger),
        ],
      ),
    );
  }
}

/// Step 2: shows the new phrase once, with screenshots blocked on Android.
class SeedPhraseScreen extends ConsumerStatefulWidget {
  const SeedPhraseScreen({super.key, this.regenerated = false});
  final bool regenerated;

  @override
  ConsumerState<SeedPhraseScreen> createState() => _SeedPhraseScreenState();
}

class _SeedPhraseScreenState extends ConsumerState<SeedPhraseScreen> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final draft = ref.watch(walletDraftProvider);
    if (draft == null) return const _DraftMissing();
    return SecureScreenScope(
      child: Scaffold(
        appBar: AppBar(title: Text(l.seedTitle)),
        body: PageBody(
          bottom: PrimaryButton(
            label: l.seedDone,
            onPressed: _revealed ? () => context.push('/create/verify') : null,
          ),
          children: [
            if (widget.regenerated) ...[
              Notice(l.seedRegenerated, tone: NoticeTone.warning),
              const SizedBox(height: 12),
            ],
            Text(
              l.seedInstructions,
              style: const TextStyle(color: MvxColors.muted, height: 1.4),
            ),
            const SizedBox(height: 20),
            PhraseGrid(
              words: splitWords(draft.mnemonic),
              revealed: _revealed,
              onReveal: () => setState(() => _revealed = true),
            ),
            const SizedBox(height: 20),
            Notice(
              l.seedNoPhoto,
              tone: NoticeTone.warning,
              icon: Icons.no_photography_outlined,
            ),
          ],
        ),
      ),
    );
  }
}

/// Step 3: three words must be picked correctly. A mistake creates a new phrase, as in the
/// legacy app, so a phrase that was written down wrongly is never used.
class SeedVerifyScreen extends ConsumerStatefulWidget {
  const SeedVerifyScreen({super.key});

  @override
  ConsumerState<SeedVerifyScreen> createState() => _SeedVerifyScreenState();
}

class _SeedVerifyScreenState extends ConsumerState<SeedVerifyScreen> {
  List<VerifyQuestion>? _questions;
  final Map<int, String> _answers = {};

  @override
  void initState() {
    super.initState();
    final draft = ref.read(walletDraftProvider);
    if (draft != null) {
      _questions = buildVerifyQuestions(splitWords(draft.mnemonic));
    }
  }

  Future<void> _pick(VerifyQuestion q, String word) async {
    if (word != q.answer) {
      final l = context.l10n;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(l.verifyWrongRestart),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(l.commonContinue),
            ),
          ],
        ),
      );
      if (!mounted) return;
      ref
          .read(walletDraftProvider.notifier)
          .set(WalletDraft(createMnemonic(), imported: false));
      context.go('/create/phrase?regenerated=1');
      return;
    }
    setState(() => _answers[q.index] = word);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final questions = _questions;
    if (questions == null) return const _DraftMissing();
    final done = questions.every((q) => _answers[q.index] == q.answer);
    return SecureScreenScope(
      child: Scaffold(
        appBar: AppBar(title: Text(l.verifyTitle)),
        body: PageBody(
          bottom: PrimaryButton(
            label: l.commonContinue,
            onPressed: done ? () => context.push('/pin') : null,
          ),
          children: [
            Text(
              l.verifySubtitle,
              style: const TextStyle(color: MvxColors.muted, height: 1.4),
            ),
            const SizedBox(height: 20),
            for (final q in questions) ...[
              Text(
                l.verifyWordN(q.index + 1),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in q.options)
                    ChoiceChip(
                      label: Text(o),
                      selected: _answers[q.index] == o,
                      onSelected: _answers.containsKey(q.index)
                          ? null
                          : (_) => _pick(q, o),
                    ),
                ],
              ),
              const SizedBox(height: 20),
            ],
            TextButton(
              onPressed: () => context.pop(),
              child: Text(l.verifyBackToPhrase),
            ),
          ],
        ),
      ),
    );
  }
}

/// Restoring an existing wallet from a 12- or 24-word phrase.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final _text = TextEditingController();
  String? _error;

  void _onText() => setState(() => _error = null);

  @override
  void initState() {
    super.initState();
    _text.addListener(_onText);
  }

  @override
  void dispose() {
    // Detach first: clearing the phrase must not rebuild a widget that is going away.
    _text.removeListener(_onText);
    _text.clear();
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final l = context.l10n;
    final check = checkMnemonic(_text.text);
    switch (check) {
      case MnemonicOk(:final words):
        ref
            .read(walletDraftProvider.notifier)
            .set(WalletDraft(words.join(' '), imported: true));
        context.push('/pin');
      case MnemonicInvalid(:final error, :final index, :final words):
        setState(
          () => _error = switch (error) {
            MnemonicError.empty ||
            MnemonicError.count => l.importErrorCount(words.length),
            MnemonicError.word => l.importErrorWord((index ?? 0) + 1),
            MnemonicError.checksum => l.importErrorChecksum,
          },
        );
    }
  }

  void _applySuggestion(String word) {
    final words = splitWords(_text.text);
    if (words.isNotEmpty) words.removeLast();
    words.add(word);
    _text.text = '${words.join(' ')} ';
    _text.selection = TextSelection.collapsed(offset: _text.text.length);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final words = splitWords(_text.text);
    final endsWithSpace = _text.text.endsWith(' ');
    final suggestions = words.isEmpty || endsWithSpace
        ? const <String>[]
        : suggestWords(words.last);
    return SecureScreenScope(
      child: Scaffold(
        appBar: AppBar(title: Text(l.importTitle)),
        body: PageBody(
          bottom: PrimaryButton(
            label: l.commonContinue,
            onPressed: words.isEmpty ? null : _submit,
          ),
          children: [
            Text(
              l.importSubtitle,
              style: const TextStyle(color: MvxColors.muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              minLines: 4,
              maxLines: 6,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: l.importPlaceholder,
                errorText: _error,
                errorMaxLines: 3,
                suffixIcon: IconButton(
                  tooltip: l.sendPaste,
                  icon: const Icon(Icons.content_paste_rounded),
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (data?.text != null) _text.text = data!.text!.trim();
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${words.length} / 12 · 24',
              style: const TextStyle(color: MvxColors.subtle),
            ),
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final s in suggestions)
                    ActionChip(
                      label: Text(s),
                      onPressed: () => _applySuggestion(s),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            Notice(l.settingsLegacyNote),
          ],
        ),
      ),
    );
  }
}

enum _PinStage { enter, confirm, saving, biometrics }

/// Last step for both flows: choose a PIN, encrypt the phrase, optionally enable biometrics.
class PinSetupScreen extends ConsumerStatefulWidget {
  const PinSetupScreen({super.key});

  @override
  ConsumerState<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends ConsumerState<PinSetupScreen> {
  _PinStage _stage = _PinStage.enter;
  String? _first;
  String? _error;
  BiometricKind _bio = BiometricKind.none;
  bool _busy = false;

  Future<void> _onPin(String pin) async {
    final l = context.l10n;
    if (_stage == _PinStage.enter) {
      if (isWeakPin(pin)) {
        setState(() => _error = l.pinWeak);
        return;
      }
      setState(() {
        _first = pin;
        _error = null;
        _stage = _PinStage.confirm;
      });
      return;
    }
    if (pin != _first) {
      setState(() {
        _first = null;
        _error = l.pinMismatch;
        _stage = _PinStage.enter;
      });
      return;
    }
    await _save(pin);
  }

  Future<void> _save(String pin) async {
    final draft = ref.read(walletDraftProvider);
    if (draft == null) return;
    setState(() => _stage = _PinStage.saving);
    try {
      final addresses = await ref
          .read(vaultProvider)
          .create(mnemonic: draft.mnemonic, pin: pin);
      ref.read(walletDraftProvider.notifier).clear();
      unawaited(
        ref.read(securityLogProvider.notifier).record(SecurityEvent.created),
      );
      final bio = await ref.read(biometricGateProvider).available();
      if (!mounted) return;
      if (bio == BiometricKind.none) {
        ref.read(sessionProvider.notifier).walletReady(addresses);
        return;
      }
      setState(() {
        _bio = bio;
        _stage = _PinStage.biometrics;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _first = null;
        _error = context.l10n.pinCreateFailed;
        _stage = _PinStage.enter;
      });
    }
  }

  Future<void> _finish({required bool enableBio}) async {
    final l = context.l10n;
    setState(() => _busy = true);
    final vault = ref.read(vaultProvider);
    if (enableBio && _first != null) {
      final ok =
          await ref
              .read(biometricGateProvider)
              .confirmEnrolment(l.biometricsPrompt) &&
          await vault.enableBiometrics(_first!) is VaultOk;
      if (ok) {
        unawaited(
          ref.read(securityLogProvider.notifier).record(SecurityEvent.bioOn),
        );
      } else if (mounted) {
        showSnack(context, l.biometricsFailed);
      }
    }
    _first = null;
    final addresses = await vault.addresses();
    if (addresses != null) {
      ref.read(sessionProvider.notifier).walletReady(addresses);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (ref.watch(walletDraftProvider) == null &&
        _stage != _PinStage.biometrics) {
      return const _DraftMissing();
    }
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: _stage == _PinStage.enter),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: switch (_stage) {
              _PinStage.enter || _PinStage.confirm => PinPad(
                key: ValueKey(_stage),
                title: _stage == _PinStage.enter
                    ? l.pinSetTitle
                    : l.pinConfirmTitle,
                subtitle: _stage == _PinStage.enter
                    ? l.pinSetSubtitle
                    : l.pinConfirmSubtitle,
                error: _error,
                onCompleted: _onPin,
              ),
              _PinStage.saving => Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(l.pinCreating),
                ],
              ),
              _PinStage.biometrics => Column(
                children: [
                  Icon(
                    _bio == BiometricKind.face
                        ? Icons.face_rounded
                        : Icons.fingerprint_rounded,
                    size: 72,
                    color: MvxColors.accent,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l.biometricsTitle(
                      _bio == BiometricKind.face
                          ? l.biometricsFace
                          : l.biometricsFinger,
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l.biometricsSubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: MvxColors.muted),
                  ),
                  const SizedBox(height: 12),
                  Notice(l.securityBiometricNote),
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: l.biometricsEnable,
                    busy: _busy,
                    onPressed: () => _finish(enableBio: true),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy ? null : () => _finish(enableBio: false),
                    child: Text(l.biometricsLater),
                  ),
                ],
              ),
            },
          ),
        ),
      ),
    );
  }
}

class _DraftMissing extends StatelessWidget {
  const _DraftMissing();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: EmptyPanel(
        icon: Icons.restart_alt_rounded,
        title: context.l10n.errorsGeneric,
        action: FilledButton(
          onPressed: () => context.go('/onboarding'),
          child: Text(context.l10n.commonBack),
        ),
      ),
    );
  }
}
