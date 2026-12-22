import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_mode.dart';
import '../../config/assets.dart';
import '../../config/constants.dart';
import '../../core/api/models.dart';
import '../../core/chain/models.dart';
import '../../core/crypto/mnemonic.dart';
import '../../core/security/pin_policy.dart';
import '../../core/security/vault.dart';
import '../../l10n/app_localizations.dart';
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
import '../auth/authorize.dart';

const _languages = {
  'en': 'English',
  'ru': 'Русский',
  'zh': '中文',
  'ar': 'العربية',
};

String fiatName(AppLocalizations l, Fiat f) => switch (f) {
  Fiat.usd => l.currencyUSD,
  Fiat.eur => l.currencyEUR,
  Fiat.aed => l.currencyAED,
  Fiat.cny => l.currencyCNY,
  Fiat.kzt => l.currencyKZT,
};

String modeName(AppLocalizations l, AppMode m) => switch (m) {
  AppMode.demo => l.modeNameDEMO,
  AppMode.testnet => l.modeNameTESTNET,
  AppMode.production => l.modeNamePRODUCTION,
};

String _autoLockLabel(AppLocalizations l, int seconds) =>
    seconds == 0 ? l.settingsLockNow : l.settingsLockMin(seconds ~/ 60);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    final user = ref.watch(accountProvider).value;
    Widget tile(
      IconData icon,
      String title, {
      String? value,
      VoidCallback? onTap,
      Color? color,
    }) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: IconTile(icon, color: color),
      title: Text(title, style: TextStyle(color: color)),
      subtitle: value == null
          ? null
          : Text(value, style: const TextStyle(color: MvxColors.muted)),
      trailing: onTap == null
          ? null
          : const Icon(Icons.chevron_right_rounded, color: MvxColors.subtle),
      onTap: onTap,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          MvxGroup(
            children: [
              tile(
                Icons.account_circle_outlined,
                l.settingsProfile,
                value: user?.email ?? l.settingsAccountHint,
                onTap: () => context.push('/settings/account'),
              ),
            ],
          ),
          SectionTitle(l.settingsGeneral),
          MvxGroup(
            children: [
              tile(
                Icons.payments_outlined,
                l.settingsCurrency,
                value: '${settings.fiat.code} · ${fiatName(l, settings.fiat)}',
                onTap: () => context.push('/settings/currency'),
              ),
              tile(
                Icons.translate_rounded,
                l.settingsLanguage,
                value: settings.locale == null
                    ? l.languageSystem
                    : _languages[settings.locale] ?? settings.locale,
                onTap: () => context.push('/settings/language'),
              ),
              tile(
                Icons.science_outlined,
                l.settingsMode,
                value: modeName(l, settings.mode),
                onTap: () => context.push('/settings/mode'),
              ),
              tile(
                Icons.notifications_none_rounded,
                l.settingsNotifications,
                onTap: () => context.push('/notifications'),
              ),
            ],
          ),
          SectionTitle(l.settingsSecurity),
          MvxGroup(
            children: [
              tile(
                Icons.shield_outlined,
                l.securityTitle,
                value: l.securityRowHint,
                onTap: () => context.push('/settings/security'),
              ),
              tile(
                Icons.key_rounded,
                l.settingsShowSeed,
                onTap: () => context.push('/settings/phrase'),
              ),
              tile(
                Icons.lock_outline_rounded,
                l.lockWalletNow,
                onTap: () => ref.read(sessionProvider.notifier).lock(),
              ),
              tile(
                Icons.delete_outline_rounded,
                l.settingsDeleteWallet,
                color: MvxColors.danger,
                onTap: () => context.push('/settings/delete'),
              ),
            ],
          ),
          SectionTitle(l.settingsAbout),
          ListTile(
            leading: const IconTile(Icons.info_outline_rounded),
            title: Text('$appName · ${modeName(l, settings.mode)}'),
            subtitle: Text(
              l.settingsLegacyNote,
              style: const TextStyle(color: MvxColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceList<T> extends StatelessWidget {
  const _ChoiceList({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelect,
  });
  final String title;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          MvxGroup(
            indent: 20,
            children: [
              for (final e in options.entries)
                ListTile(
                  title: Text(e.value),
                  selected: e.key == selected,
                  selectedColor: MvxColors.text,
                  trailing: AnimatedOpacity(
                    opacity: e.key == selected ? 1 : 0,
                    duration: MvxMotion.of(context, MvxMotion.base),
                    child: const Icon(
                      Icons.check_rounded,
                      color: MvxColors.accent,
                    ),
                  ),
                  onTap: () {
                    Haptics.select();
                    onSelect(e.key);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class CurrencyScreen extends ConsumerWidget {
  const CurrencyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return _ChoiceList<Fiat>(
      title: l.settingsCurrency,
      options: {
        for (final f in Fiat.values) f: '${f.code} · ${fiatName(l, f)}',
      },
      selected: ref.watch(settingsProvider.select((s) => s.fiat)),
      onSelect: (f) => ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(fiat: f)),
    );
  }
}

class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return _ChoiceList<String?>(
      title: l.settingsLanguage,
      options: {null: l.languageSystem, ..._languages},
      selected: ref.watch(settingsProvider.select((s) => s.locale)),
      onSelect: (code) => ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(locale: () => code)),
    );
  }
}

class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});

  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  bool _bioOn = false;
  BiometricKind _bioKind = BiometricKind.none;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final on = await ref.read(vaultProvider).biometricsEnabled();
    final kind = await ref.read(biometricGateProvider).available();
    if (mounted) {
      setState(() {
        _bioOn = on;
        _bioKind = kind;
      });
    }
  }

  Future<void> _toggleBio(bool enable) async {
    final l = context.l10n;
    final vault = ref.read(vaultProvider);
    final log = ref.read(securityLogProvider.notifier);
    setState(() => _busy = true);
    try {
      if (!enable) {
        await vault.disableBiometrics();
        unawaited(log.record(SecurityEvent.bioOff));
      } else {
        final pin = await confirmPin(context, ref, reason: l.biometricsPrompt);
        if (pin == null || !mounted) return;
        if (await ref
                .read(biometricGateProvider)
                .confirmEnrolment(l.biometricsPrompt) &&
            await vault.enableBiometrics(pin) is VaultOk) {
          unawaited(log.record(SecurityEvent.bioOn));
        } else if (mounted) {
          showSnack(context, l.biometricsFailed);
        }
      }
    } finally {
      await _load();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAutoLock() async {
    final l = context.l10n;
    final current = ref.read(settingsProvider).autoLockSeconds;
    final picked = await showMvxSheet<int>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in SecurityConfig.autoLockOptions)
              ListTile(
                title: Text(_autoLockLabel(l, s)),
                trailing: s == current
                    ? const Icon(Icons.check_rounded, color: MvxColors.accent)
                    : null,
                onTap: () => Navigator.pop(c, s),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      await ref
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(autoLockSeconds: picked));
    }
  }

  String _eventName(AppLocalizations l, SecurityEvent e) => switch (e) {
    SecurityEvent.created => l.securityEventCreated,
    SecurityEvent.unlockPin => l.securityEventUnlockPin,
    SecurityEvent.unlockBio => l.securityEventUnlockBio,
    SecurityEvent.pinFailed => l.securityEventPinFailed,
    SecurityEvent.pinChanged => l.securityEventPinChanged,
    SecurityEvent.seedViewed => l.securityEventSeedViewed,
    SecurityEvent.bioOn => l.securityEventBioOn,
    SecurityEvent.bioOff => l.securityEventBioOff,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    final log = ref.watch(securityLogProvider);
    final bioAvailable = _bioKind != BiometricKind.none;
    final checks = <(String, bool)>[
      (l.securityCheckPin, true),
      (bioAvailable ? l.securityCheckBio : l.securityCheckBioNA, _bioOn),
      (l.securityCheckAutoLock, settings.autoLockSeconds <= 60),
      (l.securityCheckHide, settings.hideBalances),
    ];
    final score = checks.where((c) => c.$2).length;
    final (levelText, levelColor) = score >= 4
        ? (l.securityLevelHigh, MvxColors.success)
        : score >= 2
        ? (l.securityLevelMedium, MvxColors.warning)
        : (l.securityLevelLow, MvxColors.danger);
    return Scaffold(
      appBar: AppBar(title: Text(l.securityTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: MvxCard(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          l.securityLevel,
                          style: const TextStyle(color: MvxColors.muted),
                        ),
                        const Spacer(),
                        Text(
                          levelText,
                          style: TextStyle(
                            color: levelColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final (text, ok) in checks)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Icon(
                              ok
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 18,
                              color: ok ? MvxColors.success : MvxColors.subtle,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(text)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SectionTitle(l.securityLogin),
          MvxGroup(
            indent: 56,
            children: [
              ListTile(
                leading: const Icon(Icons.pin_outlined),
                title: Text(l.settingsChangePin),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/settings/security/pin'),
              ),
              SwitchListTile(
                secondary: Icon(
                  _bioKind == BiometricKind.face
                      ? Icons.face_rounded
                      : Icons.fingerprint_rounded,
                ),
                title: Text(l.settingsBiometrics),
                subtitle: bioAvailable
                    ? null
                    : Text(l.settingsBiometricsUnavailable),
                value: _bioOn,
                onChanged: !bioAvailable || _busy ? null : _toggleBio,
              ),
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text(l.settingsAutoLock),
                subtitle: Text(_autoLockLabel(l, settings.autoLockSeconds)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _pickAutoLock,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Notice(l.securityBiometricNote),
          ),
          SectionTitle(l.securityPrivacy),
          MvxGroup(
            indent: 56,
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.visibility_off_outlined),
                title: Text(l.securityHideOnStart),
                value: settings.hideBalances,
                onChanged: (v) => ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(hideBalances: v)),
              ),
              ListTile(
                leading: const Icon(Icons.no_photography_outlined),
                title: Text(l.securityScreenshots),
                subtitle: Text(l.securityScreenshotsValue),
              ),
            ],
          ),
          SectionTitle(l.securityRecovery),
          MvxGroup(
            children: [
              ListTile(
                leading: const Icon(Icons.key_rounded),
                title: Text(l.settingsShowSeed),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/settings/phrase'),
              ),
            ],
          ),
          SectionTitle(l.securityActivity),
          if (log.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                l.securityNoActivity,
                style: const TextStyle(color: MvxColors.muted),
              ),
            )
          else
            for (final e in log.take(20))
              ListTile(
                dense: true,
                leading: Icon(
                  e.event == SecurityEvent.pinFailed
                      ? Icons.error_outline_rounded
                      : Icons.history_rounded,
                  color: e.event == SecurityEvent.pinFailed
                      ? MvxColors.danger
                      : MvxColors.muted,
                ),
                title: Text(_eventName(l, e.event)),
                trailing: Text(
                  formatDateTime(e.at, context.localeTag),
                  style: const TextStyle(color: MvxColors.subtle, fontSize: 12),
                ),
              ),
        ],
      ),
    );
  }
}

enum _ChangeStage { current, next, confirm }

class ChangePinScreen extends ConsumerStatefulWidget {
  const ChangePinScreen({super.key});

  @override
  ConsumerState<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends ConsumerState<ChangePinScreen> {
  _ChangeStage _stage = _ChangeStage.current;
  String? _current;
  String? _next;
  String? _error;

  Future<void> _onPin(String pin) async {
    final l = context.l10n;
    final vault = ref.read(vaultProvider);
    switch (_stage) {
      case _ChangeStage.current:
        final r = await vault.verifyPin(pin);
        if (!mounted) return;
        switch (r) {
          case VaultOk():
            setState(() {
              _current = pin;
              _error = null;
              _stage = _ChangeStage.next;
            });
          case VaultWrongPin(:final attempts, :final lockedUntil):
            unawaited(
              ref
                  .read(securityLogProvider.notifier)
                  .record(SecurityEvent.pinFailed),
            );
            setState(
              () => _error = lockedUntil != null
                  ? l.pinLocked(
                      formatCountdown(lockedUntil.difference(DateTime.now())),
                    )
                  : l.pinWrong(attemptsBeforeLock(attempts)),
            );
          case VaultLocked(:final until):
            setState(
              () => _error = l.pinLocked(
                formatCountdown(until.difference(DateTime.now())),
              ),
            );
          case VaultBiometricUnavailable():
            break;
        }
      case _ChangeStage.next:
        if (isWeakPin(pin)) {
          setState(() => _error = l.pinWeak);
          return;
        }
        setState(() {
          _next = pin;
          _error = null;
          _stage = _ChangeStage.confirm;
        });
      case _ChangeStage.confirm:
        if (pin != _next) {
          setState(() {
            _next = null;
            _error = l.pinMismatch;
            _stage = _ChangeStage.next;
          });
          return;
        }
        final r = await vault.changePin(_current!, pin);
        _current = null;
        _next = null;
        if (!mounted) return;
        if (r is VaultOk) {
          unawaited(
            ref
                .read(securityLogProvider.notifier)
                .record(SecurityEvent.pinChanged),
          );
          showSnack(context, l.changePinDone);
          context.pop();
        } else {
          setState(() {
            _error = l.errorsGeneric;
            _stage = _ChangeStage.current;
          });
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.changePinTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: PinPad(
              key: ValueKey(_stage),
              title: switch (_stage) {
                _ChangeStage.current => l.changePinCurrent,
                _ChangeStage.next => l.changePinNew,
                _ChangeStage.confirm => l.pinConfirmTitle,
              },
              error: _error,
              onCompleted: _onPin,
            ),
          ),
        ),
      ),
    );
  }
}

class ShowPhraseScreen extends ConsumerStatefulWidget {
  const ShowPhraseScreen({super.key});

  @override
  ConsumerState<ShowPhraseScreen> createState() => _ShowPhraseScreenState();
}

class _ShowPhraseScreenState extends ConsumerState<ShowPhraseScreen> {
  bool _ack = false;
  List<String>? _words;

  @override
  void dispose() {
    _words?.clear();
    super.dispose();
  }

  Future<void> _show() async {
    final l = context.l10n;
    final words = await authorize<List<String>>(
      context,
      ref,
      reason: l.showSeedAuthReason,
      action: (m) async => splitWords(m),
    );
    if (words == null || !mounted) return;
    unawaited(
      ref.read(securityLogProvider.notifier).record(SecurityEvent.seedViewed),
    );
    setState(() => _words = words);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final words = _words;
    return SecureScreenScope(
      child: Scaffold(
        appBar: AppBar(title: Text(l.showSeedTitle)),
        body: PageBody(
          bottom: words == null
              ? PrimaryButton(
                  label: l.showSeedShow,
                  onPressed: _ack ? _show : null,
                )
              : FilledButton(
                  onPressed: () => context.pop(),
                  child: Text(l.commonClose),
                ),
          children: [
            if (words == null) ...[
              Notice(
                '${l.showSeedWarningTitle}\n${l.showSeedWarningText}',
                tone: NoticeTone.danger,
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                value: _ack,
                onChanged: (v) => setState(() => _ack = v ?? false),
                title: Text(l.showSeedAck),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ] else ...[
              PhraseGrid(words: words, revealed: true),
              const SizedBox(height: 16),
              Notice(
                l.seedNoPhoto,
                tone: NoticeTone.warning,
                icon: Icons.no_photography_outlined,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ModeScreen extends ConsumerWidget {
  const ModeScreen({super.key});

  String _blocker(AppLocalizations l, String key) => switch (key) {
    'mainnetConfig' => l.modeBlockerMainnetConfig,
    'backend' => l.modeBlockerBackend,
    'licensedPartners' => l.modeBlockerLicensedPartners,
    'keyProtection' => l.modeBlockerKeyProtection,
    'securityAudit' => l.modeBlockerSecurityAudit,
    'bundleId' => l.modeBlockerBundleId,
    'legal' => l.modeBlockerLegal,
    _ => key,
  };

  Future<void> _switch(
    BuildContext context,
    WidgetRef ref,
    AppMode mode,
  ) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.modeConfirmTitle(modeName(l, mode))),
        content: Text(l.modeConfirmText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.modeSwitch),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(settingsProvider.notifier).setMode(mode);
    if (context.mounted) showSnack(context, l.modeSwitched(modeName(l, mode)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final current = ref.watch(settingsProvider.select((s) => s.mode));
    final descriptions = {
      AppMode.testnet: l.modeDescTESTNET,
      AppMode.demo: l.modeDescDEMO,
      AppMode.production: l.modeDescPRODUCTION,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.modeTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            l.modeSubtitle,
            style: const TextStyle(color: MvxColors.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          for (final m in descriptions.keys) ...[
            MvxCard(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          modeName(l, m),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: switch (m) {
                              AppMode.demo => MvxColors.demo,
                              AppMode.testnet => MvxColors.warning,
                              AppMode.production => MvxColors.danger,
                            },
                          ),
                        ),
                        const Spacer(),
                        if (m == current)
                          Text(
                            l.modeCurrent,
                            style: const TextStyle(color: MvxColors.success),
                          )
                        else if (m == AppMode.production && !productionReady)
                          Text(
                            l.modeBlocked,
                            style: const TextStyle(color: MvxColors.danger),
                          )
                        else
                          TextButton(
                            onPressed: () => _switch(context, ref, m),
                            child: Text(l.modeSwitch),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      descriptions[m]!,
                      style: const TextStyle(
                        color: MvxColors.muted,
                        height: 1.4,
                      ),
                    ),
                    if (m == AppMode.production && !productionReady) ...[
                      const SizedBox(height: 12),
                      Text(
                        l.modeBlockersTitle,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      for (final b in productionBlockers)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.block_rounded,
                                size: 16,
                                color: MvxColors.danger,
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(_blocker(l, b))),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  String _text(AppLocalizations l, OutboxEntry e) {
    final a = assetInfo(e.assetId);
    final amount = formatCrypto(e.amount, a);
    if (e.status == TxStatus.failed) return l.notificationsFailed(amount);
    return switch (e.kind) {
      TxKind.transfer => l.notificationsOut(amount),
      TxKind.buy => l.notificationsBuy(amount),
      TxKind.sell => l.notificationsSell(amount),
      TxKind.swap => l.notificationsSwap(
        amount,
        e.counterAsset == null || e.counterAmount == null
            ? '—'
            : formatCrypto(e.counterAmount!, assetInfo(e.counterAsset!)),
      ),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final mode = ref.watch(settingsProvider.select((s) => s.mode));
    final local = ref
        .watch(outboxProvider)
        .where((e) => e.mode == mode)
        .toList();
    final user = ref.watch(accountProvider).value;
    final remote = ref.watch(apiNotificationsProvider);
    final api = ref.read(apiClientProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.notificationsTitle)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(apiNotificationsProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            SectionTitle(
              l.notificationsDevice,
              trailing: local.any((e) => !e.read)
                  ? TextButton(
                      onPressed: () =>
                          ref.read(outboxProvider.notifier).markAllRead(),
                      child: Text(l.notificationsMarkAll),
                    )
                  : null,
            ),
            if (local.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  l.notificationsEmpty,
                  style: const TextStyle(color: MvxColors.muted),
                ),
              )
            else
              for (final e in local.take(50))
                ListTile(
                  leading: Icon(
                    e.read
                        ? Icons.notifications_none_rounded
                        : Icons.notifications_active_rounded,
                    color: e.read ? MvxColors.subtle : MvxColors.accent,
                  ),
                  title: Text(_text(l, e)),
                  subtitle: Text(
                    formatDateTime(e.createdAt, context.localeTag),
                  ),
                  trailing: StatusPill(e.status),
                  onTap: () => context.push('/tx/${e.assetId.code}/${e.hash}'),
                ),
            SectionTitle(
              l.notificationsAccount,
              trailing:
                  user != null &&
                      (remote.value ?? const []).any((n) => n.readAt == null)
                  ? TextButton(
                      onPressed: () async {
                        await api.markAllRead();
                        ref.invalidate(apiNotificationsProvider);
                      },
                      child: Text(l.notificationsMarkAll),
                    )
                  : null,
            ),
            if (user == null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l.notificationsSignIn,
                      style: const TextStyle(color: MvxColors.muted),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => context.push('/settings/account'),
                      child: Text(l.accountSignIn),
                    ),
                  ],
                ),
              )
            else
              ...remote.when(
                loading: () => [const SkeletonList(rows: 2)],
                error: (e, _) => [
                  ErrorPanel(
                    e,
                    onRetry: () => ref.invalidate(apiNotificationsProvider),
                  ),
                ],
                data: (items) => items.isEmpty
                    ? [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            l.notificationsEmpty,
                            style: const TextStyle(color: MvxColors.muted),
                          ),
                        ),
                      ]
                    : [for (final n in items) _RemoteTile(n)],
              ),
          ],
        ),
      ),
    );
  }
}

class _RemoteTile extends ConsumerWidget {
  const _RemoteTile(this.n);
  final ApiNotification n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = n.readAt == null;
    return ListTile(
      leading: Icon(
        unread ? Icons.mark_email_unread_outlined : Icons.drafts_outlined,
        color: unread ? MvxColors.accent : MvxColors.subtle,
      ),
      title: Text(n.title),
      subtitle: Text(
        '${n.body}\n${formatDateTime(n.createdAt, context.localeTag)}',
      ),
      isThreeLine: true,
      onTap: unread
          ? () async {
              try {
                await ref.read(apiClientProvider).markRead(n.id);
                ref.invalidate(apiNotificationsProvider);
              } catch (e) {
                if (context.mounted) {
                  showSnack(context, describeError(context.l10n, e));
                }
              }
            }
          : null,
    );
  }
}
