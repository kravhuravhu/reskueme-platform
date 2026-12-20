import 'package:flutter/material.dart';

class ReskueColors {
  static const alertMaroon = Color(0xFF7A1B24);
  static const alertDark = Color(0xFFB0303B);
  static const alertPressed = Color(0xFF4E0F16);

  static const bgLight = Color(0xFFF7F8FA);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const textLight = Color(0xFF1B1F24);
  static const textSecondaryLight = Color(0xFF5F6B7A);
  static const lineLight = Color(0xFFE4E8EE);

  static const bgDark = Color(0xFF0E1116);
  static const surfaceDark = Color(0xFF171B22);
  static const textDark = Color(0xFFE8EDF3);
  static const textSecondaryDark = Color(0xFF9AA6B5);
  static const lineDark = Color(0xFF262C36);

  static const success = Color(0xFF2E7D32);
  static const successText = Color(0xFF1E5A22);
  static const successTint = Color(0x1F2E7D32);
  static const successLine = Color(0x662E7D32);

  static const pending = Color(0xFFF9A825);
  static const pendingTint = Color(0x2EF9A825);
  static const pendingLine = Color(0x99F9A825);

  static const alertTint = Color(0x1A7A1B24);
  static const mutedTint = Color(0x1F5F6B7A);

  // Compatibility aliases used by the HTML-aligned mobile experience.
  static const Color sentGreen = success;
  static const Color pendingAmber = pending;
  static const Color bgAppLight = bgLight;
  static const Color bgAppDark = bgDark;
  static const Color textPrimaryLight = textLight;
  static const Color borderSubtleLight = lineLight;
  static const Color borderSubtleDark = lineDark;
  static const Color tintPending = pendingTint;
  static const Color tintProgress = successTint;
  static const Color tintClosed = mutedTint;
}

ThemeData buildReskueTheme({required bool dark}) {
  final bg = dark ? ReskueColors.bgDark : ReskueColors.bgLight;
  final surface = dark ? ReskueColors.surfaceDark : ReskueColors.surfaceLight;
  final onSurface = dark ? ReskueColors.textDark : ReskueColors.textLight;
  final primary = dark ? ReskueColors.alertDark : ReskueColors.alertMaroon;

  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: bg,
    colorScheme: ColorScheme(
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: primary,
      onPrimary: Colors.white,
      secondary: ReskueColors.success,
      onSecondary: Colors.white,
      error: primary,
      onError: Colors.white,
      surface: surface,
      onSurface: onSurface,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
  );
}
