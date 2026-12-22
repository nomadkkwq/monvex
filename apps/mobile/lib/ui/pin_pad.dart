import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// Six-digit PIN entry. Calls [onCompleted] when all digits are in, shows progress while it runs,
/// then clears. Never stores the PIN beyond this widget's state.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.onCompleted,
    this.title,
    this.subtitle,
    this.error,
    this.enabled = true,
    this.onBiometric,
    this.biometricIcon = Icons.fingerprint_rounded,
  });

  final Future<void> Function(String pin) onCompleted;
  final String? title;
  final String? subtitle;
  final String? error;
  final bool enabled;
  final VoidCallback? onBiometric;
  final IconData biometricIcon;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> with SingleTickerProviderStateMixin {
  /// Shakes the dots after a wrong PIN.
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: MvxMotion.slow,
    value: 1,
  );
  String _pin = '';
  bool _working = false;

  bool get _active => widget.enabled && !_working;

  void _tap(String digit) {
    if (!_active || _pin.length >= SecurityConfig.pinLength) return;
    Haptics.select();
    setState(() => _pin += digit);
    if (_pin.length == SecurityConfig.pinLength) _submit();
  }

  void _back() {
    if (!_active || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    setState(() => _working = true);
    try {
      await widget.onCompleted(_pin);
    } finally {
      if (mounted) {
        setState(() {
          _pin = '';
          _working = false;
        });
        // The screen above sets the error; it arrives here with the next frame.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || widget.error == null) return;
          Haptics.error();
          if (!MvxMotion.reduced(context)) _shake.forward(from: 0);
        });
      }
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.title != null)
          Semantics(
            header: true,
            child: Text(
              widget.title!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        if (widget.subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            widget.subtitle!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: MvxColors.muted),
          ),
        ],
        const SizedBox(height: 28),
        Semantics(
          label: '${_pin.length} / ${SecurityConfig.pinLength}',
          child: AnimatedBuilder(
            animation: _shake,
            builder: (_, child) => Transform.translate(
              offset: Offset(
                math.sin(_shake.value * math.pi * 6) * 9 * (1 - _shake.value),
                0,
              ),
              child: child,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < SecurityConfig.pinLength; i++)
                  AnimatedContainer(
                    duration: MvxMotion.of(context, MvxMotion.fast),
                    curve: MvxMotion.enter,
                    margin: const EdgeInsets.symmetric(horizontal: 9),
                    width: 14,
                    height: 14,
                    transformAlignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(
                      i < _pin.length ? 1.15 : 1,
                      i < _pin.length ? 1.15 : 1,
                      1,
                    ),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length
                          ? MvxColors.accent
                          : MvxColors.surface3,
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: Center(
            child: _working
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : widget.error == null
                ? null
                : Semantics(
                    liveRegion: true,
                    child: Text(
                      widget.error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: MvxColors.danger),
                    ),
                  ),
          ),
        ),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final d in row) _Key(label: d, onTap: () => _tap(d)),
            ],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            widget.onBiometric == null
                ? const SizedBox(width: 96, height: 84)
                : _Key(
                    icon: widget.biometricIcon,
                    semantics: l.pinUseBiometrics,
                    onTap: _active ? widget.onBiometric! : () {},
                  ),
            _Key(label: '0', onTap: () => _tap('0')),
            _Key(
              icon: Icons.backspace_outlined,
              semantics: l.pinDelete,
              onTap: _back,
            ),
          ],
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({this.label, this.icon, this.semantics, required this.onTap});
  final String? label;
  final IconData? icon;
  final String? semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Semantics(
        button: true,
        label: semantics ?? label,
        excludeSemantics: true,
        child: Pressable(
          scale: 0.9,
          child: Material(
            color: label == null ? Colors.transparent : MvxColors.surface,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox.square(
                dimension: 72,
                child: Center(
                  child: icon != null
                      ? Icon(icon, size: 26)
                      : Text(
                          label!,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
