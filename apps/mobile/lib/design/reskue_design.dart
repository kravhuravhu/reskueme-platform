import 'package:flutter/material.dart';

import '../theme/reskue_theme.dart';

abstract final class ReskueSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}

abstract final class ReskueRadius {
  static const double control = 14;
  static const double card = 20;
  static const double hero = 28;
}

abstract final class ReskueMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 240);
}

class ReskuePalette {
  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color text;
  final Color secondaryText;
  final Color border;
  final Color borderStrong;
  final Color successTint;
  final Color warningTint;
  final Color dangerTint;

  const ReskuePalette({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.text,
    required this.secondaryText,
    required this.border,
    required this.borderStrong,
    required this.successTint,
    required this.warningTint,
    required this.dangerTint,
  });

  factory ReskuePalette.of(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const ReskuePalette(
        background: Color(0xFF0F1217),
        surface: Color(0xFF171B22),
        surfaceRaised: Color(0xFF1D222A),
        text: Color(0xFFF5F7FA),
        secondaryText: Color(0xFFA8B1BF),
        border: Color(0xFF2A313B),
        borderStrong: Color(0xFF3A4451),
        successTint: Color(0x332E7D32),
        warningTint: Color(0x30F9A825),
        dangerTint: Color(0x337A1B24),
      );
    }

    return const ReskuePalette(
      background: Color(0xFFF5F7F9),
      surface: Colors.white,
      surfaceRaised: Color(0xFFFBFCFD),
      text: Color(0xFF171B20),
      secondaryText: Color(0xFF667181),
      border: Color(0xFFE5E9EE),
      borderStrong: Color(0xFFD4DAE2),
      successTint: Color(0x142E7D32),
      warningTint: Color(0x1AF9A825),
      dangerTint: Color(0x147A1B24),
    );
  }
}

extension ReskueTextStyles on BuildContext {
  ReskuePalette get reskuePalette => ReskuePalette.of(this);

  TextStyle get reskueTitleLarge => TextStyle(
        color: reskuePalette.text,
        fontSize: 26,
        height: 1.12,
        letterSpacing: -0.65,
        fontWeight: FontWeight.w800,
      );

  TextStyle get reskueTitleMedium => TextStyle(
        color: reskuePalette.text,
        fontSize: 18,
        height: 1.2,
        letterSpacing: -0.25,
        fontWeight: FontWeight.w700,
      );

  TextStyle get reskueBody => TextStyle(
        color: reskuePalette.text,
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w500,
      );

  TextStyle get reskueCaption => TextStyle(
        color: reskuePalette.secondaryText,
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w500,
      );
}

Color reskueStatusColor(String status) {
  switch (status) {
    case 'PENDING_VERIFICATION':
      return ReskueColors.pending;
    case 'DISPATCH_CONFIRMED':
    case 'PARTNER_ASSIGNED':
    case 'UNIT_EN_ROUTE':
      return ReskueColors.success;
    case 'UNIT_ON_SCENE':
      return const Color(0xFF176B3A);
    case 'ESCALATED_NO_RESPONSE':
      return ReskueColors.alertMaroon;
    case 'FALSE_ALARM':
    case 'RESOLVED':
      return const Color(0xFF667181);
    default:
      return ReskueColors.alertMaroon;
  }
}
