import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/security/pin_policy.dart';
import '../../core/security/vault.dart';
import '../../platform/device_security.dart';
import '../../state/activity_state.dart';
import '../../state/core_providers.dart';
import '../../ui/format.dart';
import '../../ui/motion.dart';
import '../../ui/pin_pad.dart';
import '../../ui/widgets.dart';

/// Asks for the PIN (or biometrics, if enabled) and runs [action] with the decrypted recovery
/// phrase. Returns the action's result, or null if the user closed the sheet. Errors thrown by
/// [action] are rethrown to the caller.
///
/// The phrase exists only for the duration of [action]; derive what you need, then drop it.
Future<T?> authorize<T>(
  BuildContext context,
  WidgetRef ref, {
  required String reason,
  required Future<T> Function(String mnemonic) action,
}) {
  final vault = ref.read(vaultProvider);
  return _showAuthSheet<T>(
    context,
    reason: reason,
    pinAttempt: (pin) => vault.withMnemonic(pin, action),
    bioAttempt: () => vault.withMnemonicBiometric(action),
  );
}

/// Asks for the PIN and returns it once the vault accepts it, or null if the sheet was closed.
/// Used where the PIN itself is needed (enabling biometrics derives the key from it).
Future<String?> confirmPin(
  BuildContext context,
  WidgetRef ref, {
  required String reason,
}) {
  final vault = ref.read(vaultProvider);
  return _showAuthSheet<String>(
    context,
    reason: reason,
    pinAttempt: (pin) async => switch (await vault.verifyPin(pin)) {
      VaultOk() => VaultOk(pin),
      VaultWrongPin(:final attempts, :final lockedUntil) => VaultWrongPin(
        attempts: attempts,
        lockedUntil: lockedUntil,
      ),
      VaultLocked(:final until) => VaultLocked(until),
      VaultBiometricUnavailable() => const VaultBiometricUnavailable(),
    },
  );
}

Future<T?> _showAuthSheet<T>(
  BuildContext context, {
  required String reason,
  required Future<VaultResult<T>> Function(String pin) pinAttempt,
  Future<VaultResult<T>> Function()? bioAttempt,
}) async {
  final outcome = await showMvxSheet<_Outcome<T>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AuthSheet<T>(
      reason: reason,
      pinAttempt: pinAttempt,
      bioAttempt: bioAttempt,
    ),
  );
  if (outcome == null) return null;
  if (outcome.error != null) {
    Error.throwWithStackTrace(
      outcome.error!,
      outcome.stackTrace ?? StackTrace.current,
    );
  }
  return outcome.value;
}

class _Outcome<T> {
  const _Outcome.value(this.value) : error = null, stackTrace = null;
  const _Outcome.error(this.error, this.stackTrace) : value = null;
  final T? value;
  final Object? error;
  final StackTrace? stackTrace;
}

class _AuthSheet<T> extends ConsumerStatefulWidget {
  const _AuthSheet({
    required this.reason,
    required this.pinAttempt,
    this.bioAttempt,
  });
  final String reason;
  final Future<VaultResult<T>> Function(String pin) pinAttempt;
  final Future<VaultResult<T>> Function()? bioAttempt;

  @override
  ConsumerState<_AuthSheet<T>> createState() => _AuthSheetState<T>();
}

class _AuthSheetState<T> extends ConsumerState<_AuthSheet<T>> {
  String? _error;
  bool _bioEnabled = false;
  bool _bioBusy = false;
  BiometricKind _bioKind = BiometricKind.none;
  Timer? _ticker;
  DateTime? _lockedUntil;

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
    final enabled =
        widget.bioAttempt != null && await vault.biometricsEnabled();
    final kind = enabled
        ? await ref.read(biometricGateProvider).available()
        : BiometricKind.none;
    final lock = await vault.lockState();
    if (!mounted) return;
    setState(() {
      _bioEnabled = enabled && kind != BiometricKind.none;
      _bioKind = kind;
    });
    if (lock.lockedUntil != null) {
      _showLock(lock.lockedUntil!);
    } else if (_bioEnabled) {
      unawaited(_biometric());
    }
  }

  void _showLock(DateTime until) {
    _lockedUntil = until;
    _ticker?.cancel();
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
    setState(() {});
  }

  Future<void> _finish(VaultResult<T> result) async {
    if (!mounted) return;
    final l = context.l10n;
    switch (result) {
      case VaultOk<T>(:final value):
        _close(_Outcome<T>.value(value));
      case VaultWrongPin<T>(:final attempts, :final lockedUntil):
        unawaited(
          ref
              .read(securityLogProvider.notifier)
              .record(SecurityEvent.pinFailed),
        );
        if (lockedUntil != null) {
          _showLock(lockedUntil);
        } else {
          setState(() => _error = l.pinWrong(attemptsBeforeLock(attempts)));
        }
      case VaultLocked<T>(:final until):
        _showLock(until);
      case VaultBiometricUnavailable<T>():
        setState(() => _error = l.unlockBiometricFailed);
    }
  }

  /// The wallet can lock while [action] runs; the router has then already removed this sheet, and a
  /// plain pop would close whatever screen is there now.
  void _close(_Outcome<T> outcome) {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pop(outcome);
    }
  }

  Future<void> _run(Future<VaultResult<T>> Function() attempt) async {
    try {
      await _finish(await attempt());
    } catch (e, st) {
      _close(_Outcome<T>.error(e, st));
    }
  }

  Future<void> _pin(String pin) => _run(() => widget.pinAttempt(pin));

  Future<void> _biometric() async {
    if (_bioBusy) return;
    _bioBusy = true;
    try {
      await _run(widget.bioAttempt!);
    } finally {
      _bioBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final locked = _lockedUntil;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: SingleChildScrollView(
        child: PinPad(
          title: l.pinEnterTitle,
          subtitle: widget.reason,
          enabled: locked == null,
          error: locked != null
              ? l.pinLocked(formatCountdown(locked.difference(DateTime.now())))
              : _error,
          onBiometric: _bioEnabled ? _biometric : null,
          biometricIcon: _bioKind == BiometricKind.face
              ? Icons.face_rounded
              : Icons.fingerprint_rounded,
          onCompleted: _pin,
        ),
      ),
    );
  }
}
