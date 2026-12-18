import 'package:material_ui/material_ui.dart';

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
  static const card = 20.0;
  static const control = 16.0;
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: MvxColors.accent,
    onPrimary: MvxColors.accentInk,
    secondary: MvxColors.accentStrong,
    onSecondary: MvxColors.accentInk,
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
    ),
    cardTheme: CardThemeData(
      color: MvxColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MvxRadius.card),
        side: const BorderSide(color: MvxColors.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: controlShape,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: controlShape,
        foregroundColor: MvxColors.text,
        side: const BorderSide(color: MvxColors.border),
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
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: MvxColors.surface,
      indicatorColor: MvxColors.surface3,
      surfaceTintColor: Colors.transparent,
      height: 68,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: MvxColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: MvxColors.surface2,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: const DividerThemeData(color: MvxColors.border, space: 1),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: MvxColors.surface3,
      contentTextStyle: TextStyle(color: MvxColors.text),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: MvxColors.muted,
      contentPadding: EdgeInsets.symmetric(horizontal: 20),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: MvxColors.surface2,
      selectedColor: MvxColors.surface3,
      side: BorderSide(color: MvxColors.border),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: MvxColors.accent,
    ),
  );
}
