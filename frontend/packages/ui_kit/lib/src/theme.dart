import 'package:flutter/material.dart';

/// Colour tokens, uiux.md §2.
abstract final class AppColors {
  static const primary = Color(0xFF3D7BF7);
  static const primaryDark = Color(0xFF2F66DB);
  static const primaryGradientStart = Color(0xFF4F8BFF);
  static const primarySoft = Color(0xFFEAF1FF);
  static const primaryMuted = Color(0xFFC9DAFD);
  static const background = Color(0xFFEEF2FA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF6F8FD);
  static const text = Color(0xFF1B2540);
  static const textMuted = Color(0xFF8A94A6);
  static const border = Color(0xFFE3E8F2);
  static const success = Color(0xFF1E9E5A);
  static const successSoft = Color(0xFFE6F6EE);
  static const warning = Color(0xFFC27C0E);
  static const warningSoft = Color(0xFFFFF4E0);
  static const danger = Color(0xFFD93D3D);
  static const dangerSoft = Color(0xFFFDECEC);
  static const neutral = Color(0xFF6B7385);
  static const neutralSoft = Color(0xFFEFF1F5);

  static const primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryGradientStart, primary],
  );
}

/// Radius and shadow tokens, uiux.md §2.
abstract final class AppShape {
  static const xl = 24.0;
  static const lg = 20.0;
  static const md = 14.0;
  static const sm = 10.0;

  static const cardShadow = [
    BoxShadow(color: Color(0x143D7BF7), blurRadius: 24, offset: Offset(0, 8)),
  ];
  static const raisedShadow = [
    BoxShadow(color: Color(0x4D3D7BF7), blurRadius: 28, offset: Offset(0, 12)),
  ];
}

/// One ThemeData for every app (uiux.md §10). ColorScheme is set by hand, not fromSeed,
/// so the exact blues are kept. Poppins is added as a bundled asset later (task board).
ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    primaryContainer: AppColors.primarySoft,
    onPrimaryContainer: AppColors.primary,
    secondary: AppColors.primary,
    onSecondary: Colors.white,
    error: AppColors.danger,
    onError: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    surfaceContainerLowest: AppColors.background,
    outline: AppColors.border,
  );
  final radiusMd = BorderRadius.circular(AppShape.md);
  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: radiusMd, borderSide: BorderSide(color: c, width: w));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    textTheme: const TextTheme(
      displaySmall: TextStyle(fontSize: 32, fontWeight: FontWeight.w600, color: AppColors.text),
      headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.text),
      titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.text),
      bodyMedium: TextStyle(fontSize: 14, color: AppColors.text),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      bodySmall: TextStyle(fontSize: 12, color: AppColors.textMuted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: border(AppColors.border),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.primary, 2),
      errorBorder: border(AppColors.danger),
      focusedErrorBorder: border(AppColors.danger, 2),
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: radiusMd),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: radiusMd)),
    ),
  );
}
