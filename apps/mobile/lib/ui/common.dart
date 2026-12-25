import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/core_providers.dart';
import 'theme.dart';
import 'widgets.dart';

class MonvexLogo extends StatelessWidget {
  const MonvexLogo({super.key, this.size = 56, this.wordmark = true});
  final double size;
  final bool wordmark;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'MONVEX',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [MvxColors.accentStrong, MvxColors.accent],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(size * 0.3),
            ),
            child: Text(
              'M',
              style: TextStyle(
                color: MvxColors.accentInk,
                fontSize: size * 0.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (wordmark) ...[
            SizedBox(width: size * 0.25),
            Text(
              'MONVEX',
              style: TextStyle(
                fontSize: size * 0.42,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Numbered recovery phrase, hidden behind a blur until [revealed].
class PhraseGrid extends StatelessWidget {
  const PhraseGrid({
    super.key,
    required this.words,
    required this.revealed,
    this.onReveal,
  });
  final List<String> words;
  final bool revealed;
  final VoidCallback? onReveal;

  @override
  Widget build(BuildContext context) {
    final grid = GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: words.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: 46,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemBuilder: (_, i) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: MvxColors.surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: MvxColors.border),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                '${i + 1}',
                style: const TextStyle(color: MvxColors.subtle),
              ),
            ),
            Expanded(
              child: Text(
                revealed ? words[i] : '••••••',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (revealed) return grid;
    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(child: Opacity(opacity: 0.35, child: grid)),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(160, 48)),
          onPressed: onReveal,
          icon: const Icon(Icons.visibility_rounded),
          label: Text(context.l10n.seedReveal),
        ),
      ],
    );
  }
}

/// Keeps FLAG_SECURE on while this widget is mounted (Android).
class SecureScreenScope extends ConsumerStatefulWidget {
  const SecureScreenScope({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<SecureScreenScope> createState() => _SecureScreenScopeState();
}

class _SecureScreenScopeState extends ConsumerState<SecureScreenScope> {
  late final _secure = ref.read(secureScreenProvider);

  @override
  void initState() {
    super.initState();
    _secure.enable();
  }

  @override
  void dispose() {
    _secure.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Scrollable page body with a bottom action that stays above the keyboard.
class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.children,
    this.bottom,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 20),
  });
  final List<Widget> children;
  final Widget? bottom;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(padding: padding, children: children),
          ),
          if (bottom != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: bottom,
            ),
        ],
      ),
    );
  }
}
