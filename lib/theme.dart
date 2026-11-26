import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'models.dart';

ThemeData buildChatTheme(AppSettings s, Brightness b) {
  final bool miuix = s.uiStyle == UiStyle.miuix;
  final Color accent = s.accent;

  ColorScheme scheme = ColorScheme.fromSeed(seedColor: accent, brightness: b);
  if (miuix) {
    scheme = scheme.copyWith(
      primary: b == Brightness.light ? const Color(0xFF3482FF) : const Color(0xFF6AA8FF),
      onPrimary: Colors.white,
      surface: b == Brightness.light ? const Color(0xFFF7F8FA) : const Color(0xFF141414),
      onSurface: b == Brightness.light ? const Color(0xFF161616) : const Color(0xFFF2F2F2),
      surfaceContainer: b == Brightness.light ? Colors.white : const Color(0xFF1F1F1F),
      surfaceContainerHigh: b == Brightness.light ? const Color(0xFFF1F2F5) : const Color(0xFF272727),
      surfaceContainerHighest: b == Brightness.light ? const Color(0xFFE9EBEF) : const Color(0xFF303030),
      outline: b == Brightness.light ? const Color(0xFFD8DCE3) : const Color(0xFF444444),
      outlineVariant: b == Brightness.light ? const Color(0xFFE8EAEF) : const Color(0xFF333333),
    );
  }

  final ThemeData base = ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Colors.transparent,
    splashFactory: miuix ? NoSplash.splashFactory : InkSparkle.splashFactory,
    visualDensity: miuix ? VisualDensity.comfortable : VisualDensity.standard,
  );

  final TextTheme text = base.textTheme.apply(
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );

  final BorderRadius cardRadius = BorderRadius.circular(miuix ? 26 : 20);

  return base.copyWith(
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.6),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.45),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      iconTheme: IconThemeData(color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainer.withValues(alpha: 0.72),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: cardRadius),
      margin: EdgeInsets.zero,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.6),
      thickness: 0.7,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surfaceContainer.withValues(alpha: miuix ? 0.9 : 0.72),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: 0.65)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(miuix ? 18 : 16),
        borderSide: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(miuix ? 18 : 16),
        borderSide: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(miuix ? 18 : 16),
        borderSide: BorderSide(color: scheme.primary.withValues(alpha: 0.8), width: 1.2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(0, miuix ? 48 : 46),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(miuix ? 26 : 16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(0, miuix ? 46 : 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(miuix ? 24 : 16)),
        side: BorderSide(color: scheme.outline.withValues(alpha: 0.5)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      elevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primary.withValues(alpha: 0.14),
      labelTextStyle: WidgetStatePropertyAll<TextStyle?>(
        TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface.withValues(alpha: 0.94),
      contentTextStyle: TextStyle(color: scheme.onInverseSurface),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      modalBarrierColor: Colors.black.withValues(alpha: 0.32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}
