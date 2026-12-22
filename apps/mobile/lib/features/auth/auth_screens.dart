import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/constants.dart';
import '../../core/api/api_client.dart';
import '../../core/security/pin_policy.dart';
import '../../core/security/vault.dart';
import '../../platform/device_security.dart';
import '../../state/activity_state.dart';
import '../../state/core_providers.dart';
import '../../state/wallet_state.dart';
import '../../ui/common.dart';
import '../../ui/format.dart';
import '../../ui/motion.dart';
import '../../ui/pin_pad.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'authorize.dart';

class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key});

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  String? _error;
  DateTime? _lockedUntil;
  Timer? _ticker;
  bool _bio = false;
  bool _bioBusy = false;
  BiometricKind _kind = BiometricKind.none;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _prepare() async {
    final vault = ref.read(vaultProvider);
    final lock = await vault.lockState();
    final enabled = await vault.biometricsEnabled();
    final kind = enabled
        ? await ref.read(biometricGateProvider).available()
        : BiometricKind.none;
    if (!mounted) return;
    setState(() {
      _bio = kind != BiometricKind.none;
      _kind = kind;
    });
    if (lock.lockedUntil != null) {
      _setLock(lock.lockedUntil!);
    } else if (_bio) {
      unawaited(_biometric());
    }
  }

  void _setLock(DateTime until) {
    _ticker?.cancel();
    setState(() => _lockedUntil = until);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (DateTime.now().isAfter(until)) {
        _ticker?.cancel();
        setState(() {
          _lockedUntil = null;
          _error = null;
        });
      } else {
        setState(() {});
      }
    });
  }

  void _handle(VaultResult<void> r, SecurityEvent onSuccess) {
    final log = ref.read(securityLogProvider.notifier);
    switch (r) {
      case VaultOk():
        unawaited(log.record(onSuccess));
        ref.read(sessionProvider.notifier).unlock();
      case VaultWrongPin(:final attempts, :final lockedUntil):
        unawaited(log.record(SecurityEvent.pinFailed));
        if (lockedUntil != null) {
          _setLock(lockedUntil);
        } else {
          setState(
            () => _error = context.l10n.pinWrong(attemptsBeforeLock(attempts)),
          );
        }
      case VaultLocked(:final until):
        _setLock(until);
      case VaultBiometricUnavailable():
        setState(() => _error = context.l10n.unlockBiometricFailed);
        unawaited(_recheckBiometrics());
    }
  }

  /// A cancelled prompt can be repeated; a removed key cannot.
  Future<void> _recheckBiometrics() async {
    final on = await ref.read(vaultProvider).biometricsEnabled();
    if (mounted && !on) setState(() => _bio = false);
  }

  Future<void> _pin(String pin) async {
    final r = await ref.read(vaultProvider).verifyPin(pin);
    if (mounted) _handle(r, SecurityEvent.unlockPin);
  }

  Future<void> _biometric() async {
    if (_bioBusy) return;
    _bioBusy = true;
    try {
      final r = await ref
          .read(vaultProvider)
          .withMnemonicBiometric((_) async {});
      if (mounted) _handle(r, SecurityEvent.unlockBio);
    } finally {
      _bioBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final locked = _lockedUntil;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const MonvexLogo(size: 44),
                const SizedBox(height: 32),
                PinPad(
                  title: l.unlockTitle,
                  enabled: locked == null,
                  error: locked != null
                      ? l.pinLocked(
                          formatCountdown(locked.difference(DateTime.now())),
                        )
                      : _error,
                  onBiometric: _bio ? _biometric : null,
                  biometricIcon: _kind == BiometricKind.face
                      ? Icons.face_rounded
                      : Icons.fingerprint_rounded,
                  onCompleted: _pin,
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.push('/reset'),
                  child: Text(l.unlockForgot),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Removes the wallet from this phone. From Settings it needs the PIN; from "Forgot PIN" it needs
/// only the typed confirmation word, because the PIN is exactly what the user lost.
class DeleteWalletScreen extends ConsumerStatefulWidget {
  const DeleteWalletScreen({super.key, required this.requirePin});
  final bool requirePin;

  @override
  ConsumerState<DeleteWalletScreen> createState() => _DeleteWalletScreenState();
}

class _DeleteWalletScreenState extends ConsumerState<DeleteWalletScreen> {
  final _word = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      if (widget.requirePin) {
        final ok = await authorize<bool>(
          context,
          ref,
          reason: l.resetPinReason,
          action: (_) async => true,
        );
        if (ok != true) return;
      }
      await ref.read(sessionProvider.notifier).erase();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final word = SecurityConfig.resetWords[lang] ?? 'DELETE';
    final matches = _word.text.trim().toUpperCase() == word.toUpperCase();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.requirePin ? l.resetTitle : l.resetForgotTitle),
      ),
      body: PageBody(
        bottom: FilledButton(
          style: dangerButtonStyle,
          onPressed: matches && !_busy ? _delete : null,
          child: Text(l.resetConfirm),
        ),
        children: [
          Text(
            widget.requirePin ? l.resetText : l.resetForgotText,
            style: const TextStyle(height: 1.4),
          ),
          const SizedBox(height: 16),
          Notice(l.resetWarning, tone: NoticeTone.danger),
          const SizedBox(height: 20),
          Text(l.resetTypeWord(word)),
          const SizedBox(height: 8),
          TextField(
            controller: _word,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.characters,
          ),
        ],
      ),
    );
  }
}

class _NameSheet extends ConsumerStatefulWidget {
  const _NameSheet(this.initial);
  final String initial;

  @override
  ConsumerState<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends ConsumerState<_NameSheet> {
  late final _name = TextEditingController(text: widget.initial);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref.read(accountProvider.notifier).rename(_name.text.trim());
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = describeError(context.l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final name = _name.text.trim();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.accountEditName,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: 80,
            onChanged: (_) => setState(() => _error = null),
            decoration: InputDecoration(
              labelText: l.accountName,
              errorText: _error,
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: l.commonSave,
            busy: _busy,
            onPressed: name.isEmpty || name == widget.initial ? null : _save,
          ),
        ],
      ),
    );
  }
}

/// Optional MONVEX account: registration, sign-in and profile. The wallet never depends on it.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _signUp = false;
  bool _busy = false;
  String? _error;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l = context.l10n;
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = l.accountInvalidEmail);
      return;
    }
    if (_signUp && _password.text.length < 10) {
      setState(() => _error = l.accountWeakPassword);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = ref.read(accountProvider.notifier);
      if (_signUp) {
        await account.signUp(
          email,
          _password.text,
          _name.text.trim().isEmpty ? null : _name.text.trim(),
        );
      } else {
        await account.signIn(email, _password.text);
      }
      _password.clear();
    } on ApiException catch (e) {
      setState(
        () => _error = e.code == 'VALIDATION_ERROR' && _signUp
            ? l.accountWeakPassword
            : describeError(l, e),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final api = ref.watch(apiClientProvider);
    final account = ref.watch(accountProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.accountTitle)),
      body: !api.configured
          ? PageBody(
              children: [
                Notice(l.accountNotConfigured, tone: NoticeTone.warning),
              ],
            )
          : account.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) =>
                  ErrorPanel(e, onRetry: () => ref.invalidate(accountProvider)),
              data: (user) => user != null
                  ? PageBody(
                      bottom: OutlinedButton(
                        onPressed: () =>
                            ref.read(accountProvider.notifier).signOut(),
                        child: Text(l.accountSignOut),
                      ),
                      children: [
                        MvxCard(
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(14),
                            leading: const IconTile(
                              Icons.person_rounded,
                              size: 46,
                              color: MvxColors.accentStrong,
                            ),
                            title: Text(user.displayName ?? user.email),
                            subtitle: Text(l.accountSignedInAs(user.email)),
                            trailing: IconButton(
                              tooltip: l.accountEditName,
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => showMvxSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                useSafeArea: true,
                                builder: (_) =>
                                    _NameSheet(user.displayName ?? ''),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l.accountSubtitle,
                          style: const TextStyle(
                            color: MvxColors.muted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    )
                  : PageBody(
                      bottom: PrimaryButton(
                        label: _signUp ? l.accountSignUp : l.accountSignIn,
                        busy: _busy,
                        onPressed: _submit,
                      ),
                      children: [
                        Text(
                          l.accountSubtitle,
                          style: const TextStyle(
                            color: MvxColors.muted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(
                              value: false,
                              label: Text(l.accountSignIn),
                            ),
                            ButtonSegment(
                              value: true,
                              label: Text(l.accountSignUp),
                            ),
                          ],
                          selected: {_signUp},
                          onSelectionChanged: (s) => setState(() {
                            _signUp = s.first;
                            _error = null;
                          }),
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.email],
                          decoration: InputDecoration(
                            labelText: l.accountEmail,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _password,
                          obscureText: true,
                          autofillHints: [
                            _signUp
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                          decoration: InputDecoration(
                            labelText: l.accountPassword,
                            helperText: _signUp ? l.accountPasswordHint : null,
                          ),
                        ),
                        if (_signUp) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _name,
                            decoration: InputDecoration(
                              labelText: l.accountDisplayName,
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Notice(_error!, tone: NoticeTone.danger),
                        ],
                      ],
                    ),
            ),
    );
  }
}
