import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// MONVEX palette, shared with the web app (`apps/web/src/app/globals.css`).
abstract final class MvxColors {
  static const bg = Color(0xFF070809);
  static const surface = Color(0xFF121316);
  static const surface2 = Color(0xFF1B1D21);
  static const surface3 = Color(0xFF26292E);
  static const border = Color(0xFF2B2E34);
  static const text = Color(0xFFF5F6F7);
  static const muted = Color(0xFF8B9098);
  static const subtle = Color(0xFF80858D);
  static const accent = Color(0xFFFF5B37);
  static const accentStrong = Color(0xFFFF7556);
  static const accentInk = Color(0xFF160604);
  static const success = Color(0xFF3DD68C);
  static const danger = Color(0xFFFF5D5D);
  static const warning = Color(0xFFF5B53D);
  static const demo = Color(0xFFB59CFF);
}

abstract final class MvxRadius {
  static const card = 22.0;
  static const control = 16.0;
  static const small = 12.0;
  static const sheet = 28.0;
}

/// Spacing scale. Screens use [page] at the sides.
abstract final class MvxSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const page = 20.0;
  static const xl = 24.0;
}

/// Digits of equal width, so amounts line up in lists and do not jump when they change.
const tabularFigures = [FontFeature.tabularFigures()];

abstract final class MvxDecor {
  /// Raised surface: lit slightly from above, hairline edge, soft shadow.
  static final card = BoxDecoration(
    borderRadius: BorderRadius.circular(MvxRadius.card),
    gradient: const LinearGradient(
      colors: [Color(0xFF17181C), MvxColors.surface],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ),
    border: Border.all(color: const Color(0x14FFFFFF)),
    boxShadow: const [
      BoxShadow(
        color: Color(0x59000000),
        blurRadius: 24,
        offset: Offset(0, 10),
      ),
    ],
  );

  /// The balance card. [tint] is the brand colour, or violet for the demo wallet.
  static BoxDecoration hero(Color tint) => BoxDecoration(
    borderRadius: BorderRadius.circular(MvxRadius.sheet),
    gradient: RadialGradient(
      center: const Alignment(-0.9, -1.1),
      radius: 1.7,
      colors: [
        Color.alphaBlend(tint.withValues(alpha: 0.30), MvxColors.surface),
        const Color(0xFF17181C),
        MvxColors.surface,
      ],
      stops: const [0, 0.62, 1],
    ),
    border: Border.all(color: const Color(0x1FFFFFFF)),
    boxShadow: [
      BoxShadow(
        color: tint.withValues(alpha: 0.10),
        blurRadius: 40,
        offset: const Offset(0, 16),
      ),
    ],
  );
}

/// Fill of filled buttons: a slight gradient that gives way under the finger.
ButtonLayerBuilder _buttonFill(Color top, Color bottom) =>
    (context, states, child) {
      final off = states.contains(WidgetState.disabled);
      final down = states.contains(WidgetState.pressed);
      return AnimatedScale(
        scale: down && !MvxMotion.reduced(context) ? 0.975 : 1,
        duration: MvxMotion.fast,
        curve: MvxMotion.enter,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MvxRadius.control),
            gradient: LinearGradient(
              colors: off
                  ? const [MvxColors.surface2, MvxColors.surface2]
                  : down
                  ? [bottom, bottom]
                  : [top, bottom],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: child,
        ),
      );
    };

/// For actions that destroy something.
final dangerButtonStyle = ButtonStyle(
  backgroundBuilder: _buttonFill(const Color(0xFFFF7A7A), MvxColors.danger),
  foregroundColor: const WidgetStateProperty.fromMap({
    WidgetState.disabled: MvxColors.subtle,
    WidgetState.any: Color(0xFF1A0505),
  }),
  shadowColor: const WidgetStatePropertyAll(Colors.transparent),
);

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: MvxColors.accent,
    onPrimary: MvxColors.accentInk,
    secondary: MvxColors.accentStrong,
    onSecondary: MvxColors.accentInk,
    secondaryContainer: MvxColors.surface3,
    onSecondaryContainer: MvxColors.text,
    surface: MvxColors.surface,
    onSurface: MvxColors.text,
    surfaceContainerLowest: MvxColors.bg,
    surfaceContainerLow: MvxColors.surface,
    surfaceContainer: MvxColors.surface,
    surfaceContainerHigh: MvxColors.surface2,
    surfaceContainerHighest: MvxColors.surface3,
    onSurfaceVariant: MvxColors.muted,
    outline: MvxColors.border,
    outlineVariant: MvxColors.border,
    error: MvxColors.danger,
    onError: Color(0xFF1A0505),
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: MvxColors.bg,
    splashFactory: InkSparkle.splashFactory,
  );
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(MvxRadius.control),
  );
  OutlineInputBorder inputBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(MvxRadius.control),
    borderSide: BorderSide(color: color),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: MvxColors.text,
      displayColor: MvxColors.text,
    ),
    appBarTheme: const AppBarThemeData(
      backgroundColor: MvxColors.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: MvxColors.text,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: MvxColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MvxRadius.card),
        side: const BorderSide(color: Color(0x14FFFFFF)),
      ),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        // Platform transitions keep the system gestures: edge swipe on iOS, predictive back on Android.
        ...const PageTransitionsTheme().builders,
        TargetPlatform.android: const PredictiveBackPageTransitionsBuilder(
          fallbackColor: MvxColors.bg,
        ),
      },
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            shape: controlShape,
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            disabledForegroundColor: MvxColors.subtle,
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ).copyWith(
            backgroundBuilder: _buttonFill(
              MvxColors.accentStrong,
              MvxColors.accent,
            ),
            // A faint glow of the brand colour under an active button.
            shadowColor: const WidgetStatePropertyAll(Color(0x66FF5B37)),
            elevation: const WidgetStateProperty.fromMap({
              WidgetState.disabled: 0,
              WidgetState.pressed: 0,
              WidgetState.any: 5,
            }),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: controlShape,
        foregroundColor: MvxColors.text,
        side: const BorderSide(color: Color(0x29FFFFFF)),
        backgroundColor: const Color(0x0AFFFFFF),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: MvxColors.accentStrong),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: MvxColors.surface2,
      border: inputBorder(MvxColors.border),
      enabledBorder: inputBorder(MvxColors.border),
      focusedBorder: inputBorder(MvxColors.accent),
      errorBorder: inputBorder(MvxColors.danger),
      focusedErrorBorder: inputBorder(MvxColors.danger),
      labelStyle: const TextStyle(color: MvxColors.muted),
      hintStyle: const TextStyle(color: MvxColors.subtle),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: MvxColors.bg,
      indicatorColor: MvxColors.accent.withValues(alpha: 0.16),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      iconTheme: WidgetStateProperty.fromMap({
        WidgetState.selected: const IconThemeData(
          color: MvxColors.accentStrong,
        ),
        WidgetState.any: const IconThemeData(color: MvxColors.muted),
      }),
      labelTextStyle: WidgetStateProperty.fromMap({
        WidgetState.selected: const TextStyle(
          color: MvxColors.text,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        WidgetState.any: const TextStyle(color: MvxColors.muted, fontSize: 12),
      }),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: MvxColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(MvxRadius.sheet),
        ),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: MvxColors.surface2,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0x12FFFFFF),
      space: 1,
      thickness: 1,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(MvxRadius.control)),
      ),
      backgroundColor: MvxColors.surface3,
      contentTextStyle: TextStyle(color: MvxColors.text),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: MvxColors.muted,
      contentPadding: EdgeInsets.symmetric(horizontal: 20),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: MvxColors.surface,
      selectedColor: MvxColors.accent.withValues(alpha: 0.18),
      checkmarkColor: MvxColors.accentStrong,
      labelStyle: const TextStyle(
        color: MvxColors.text,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: const TextStyle(
        color: MvxColors.text,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      side: const BorderSide(color: Color(0x1FFFFFFF)),
      shape: const StadiumBorder(),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: MvxColors.accent,
    ),
  );
}
