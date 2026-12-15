import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../web_io.dart';

/// Colour tokens — "Comet" design (frontend/Flat Management — ui admin, ADR-029).
abstract final class AppColors {
  static const primary = Color(0xFF1F6FEB);
  static const primaryDark = Color(0xFF1450B8); // strong text on primarySoft, hover
  static const link = Color(0xFF1A5FD6);
  static const primaryGradientStart = primary;
  static const primarySoft = Color(0xFFEAF3FF);
  static const primaryMuted = Color(0xFFA6D2FF); // past bars, promo buttons
  static const primaryMid = Color(0xFF6DB3FF);
  static const primaryTint = Color(0xFFEEF5FF); // small text on primary
  static const navy = Color(0xFF1E2738); // dark cards, badges
  static const navyLine = Color(0xFF2B3A55);
  static const navyMuted = Color(0xFFC3CAD8); // text on navy
  static const background = Color(0xFFE9E8EC); // page behind the frame
  static const frame = Color(0xFFF6F6F8); // rounded frame around sidebar + content
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF6F6F8); // table header, search, segmented control
  static const chip = Color(0xFFF3F2F5); // grey pill buttons
  static const text = Color(0xFF16181D);
  static const textSecondary = Color(0xFF5E6270);
  static const textLabel = Color(0xFF3B3F4A);
  static const textMuted = Color(0xFF6A6E7B);
  static const border = Color(0xFFECEBEF); // card border
  static const inputBorder = Color(0xFFE3E2E7);
  static const divider = Color(0xFFF0EFF3);
  static const hatch = Color(0xFFD4D3D9);
  static const success = Color(0xFF1E7A4C);
  static const successSoft = Color(0xFFE3F3EA);
  static const warning = Color(0xFF8A5A0B);
  static const warningSoft = Color(0xFFFFF1DA);
  static const danger = Color(0xFFB42828);
  static const dangerSoft = Color(0xFFFBE7E7);
  static const neutral = Color(0xFF4F5360);
  static const neutralSoft = Color(0xFFF0EFF3);

  /// The design's hero surfaces are flat primary; kept as a gradient type for existing callers.
  static const primaryGradient = LinearGradient(colors: [primary, primary]);
}

/// Radius and shadow tokens.
abstract final class AppShape {
  static const frame = 32.0;
  static const panel = 28.0;
  static const xl = 24.0;
  static const card = 22.0;
  static const lg = 20.0;
  static const md = 14.0;
  static const sm = 12.0;

  static const cardShadow = <BoxShadow>[];
  static const frameShadow = [BoxShadow(color: Color(0x142E3E5C), blurRadius: 60, offset: Offset(0, 20))];
  static const raisedShadow = [BoxShadow(color: Color(0x471F6FEB), blurRadius: 30, offset: Offset(0, 14))];
  static const buttonShadow = [BoxShadow(color: Color(0x471F6FEB), blurRadius: 24, offset: Offset(0, 10))];
}

/// Poppins 400/500/600 from Google Fonts, as the design loads it. Call before runApp; on failure the
/// system font is used.
Future<void> loadPoppins() async {
  const base = 'https://fonts.gstatic.com/s/poppins/v24/';
  // Browser fetch, not NetworkAssetBundle: that uses dart:io and threw on web, crashing main().
  try {
    final loader = FontLoader('Poppins');
    for (final f in ['pxiEyp8kv8JHgFVrFJA.ttf', 'pxiByp8kv8JHgFVrLGT9V1s.ttf', 'pxiByp8kv8JHgFVrLEj6V1s.ttf']) {
      loader.addFont(fetchBytes(base + f));
    }
    await loader.load().timeout(const Duration(seconds: 4));
  } catch (_) {}
}

const _pill = StadiumBorder();

/// One ThemeData for every app.
ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    primaryContainer: AppColors.primarySoft,
    onPrimaryContainer: AppColors.primaryDark,
    secondary: AppColors.navy,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.chip,
    onSecondaryContainer: AppColors.text,
    error: AppColors.danger,
    onError: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textSecondary,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.surface,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surface,
    surfaceContainerHighest: AppColors.surfaceAlt,
    outline: AppColors.inputBorder,
    outlineVariant: AppColors.divider,
  );
  final radiusMd = BorderRadius.circular(AppShape.md);
  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: radiusMd, borderSide: BorderSide(color: c, width: w));
  const btnText = TextStyle(fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w500);

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Poppins',
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent, scrolledUnderElevation: 0),
    dividerColor: AppColors.divider,
    dividerTheme: const DividerThemeData(color: AppColors.divider, space: 1),
    textTheme: const TextTheme(
      displaySmall: TextStyle(fontSize: 34, fontWeight: FontWeight.w600, letterSpacing: -0.6, color: AppColors.text),
      headlineMedium: TextStyle(fontSize: 32, fontWeight: FontWeight.w600, letterSpacing: -0.6, color: AppColors.text),
      headlineSmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.text),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.text),
      titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.text),
      titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.text),
      bodyLarge: TextStyle(fontSize: 14, color: AppColors.text),
      bodyMedium: TextStyle(fontSize: 14, color: AppColors.text),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textLabel),
      bodySmall: TextStyle(fontSize: 12, color: AppColors.textMuted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      helperMaxLines: 3,
      errorMaxLines: 3,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: border(AppColors.inputBorder),
      enabledBorder: border(AppColors.inputBorder),
      focusedBorder: border(AppColors.primary, 1.5),
      errorBorder: border(AppColors.danger),
      focusedErrorBorder: border(AppColors.danger, 1.5),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textLabel),
      floatingLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textLabel),
      hintStyle: const TextStyle(fontSize: 14, color: AppColors.textMuted),
    ),
    // .btn — blue pill, 46 high, soft blue glow
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 46),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
        shape: _pill,
        textStyle: btnText,
        elevation: 0,
      ).copyWith(
        elevation: const WidgetStatePropertyAll(6),
        shadowColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? Colors.transparent : const Color(0x991F6FEB)),
      ),
    ),
    // .btn2 — white pill with a 1.5 px near-black outline
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 46),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        shape: _pill,
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.text, width: 1.5),
        textStyle: btnText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: _pill, foregroundColor: AppColors.link, textStyle: btnText),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: AppColors.text)),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.chip,
      selectedColor: AppColors.primarySoft,
      side: BorderSide.none,
      shape: _pill,
      labelStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 13, color: AppColors.text),
      secondaryLabelStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 13, color: AppColors.primaryDark, fontWeight: FontWeight.w500),
      checkmarkColor: AppColors.primaryDark,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: AppColors.surfaceAlt,
        selectedBackgroundColor: AppColors.surface,
        selectedForegroundColor: AppColors.text,
        foregroundColor: AppColors.textSecondary,
        side: const BorderSide(color: AppColors.surfaceAlt, width: 4),
        shape: _pill,
        textStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 12, fontWeight: FontWeight.w500),
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: AppColors.text,
      unselectedLabelColor: AppColors.textSecondary,
      indicatorColor: AppColors.primary,
      dividerColor: AppColors.divider,
      labelStyle: TextStyle(fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w500),
      unselectedLabelStyle: TextStyle(fontFamily: 'Poppins', fontSize: 14),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppShape.panel)),
      titleTextStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.text),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppShape.md)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.navy,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppShape.md)),
    ),
    dataTableTheme: const DataTableThemeData(
      headingTextStyle: TextStyle(fontFamily: 'Poppins', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textSecondary),
      dataTextStyle: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: AppColors.text),
      dividerThickness: 1,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary, linearTrackColor: AppColors.primarySoft),
  );
}
