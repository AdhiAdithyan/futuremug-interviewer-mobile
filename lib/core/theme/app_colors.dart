import 'package:flutter/material.dart';

/// Brand tokens. Primary blue #2563EB from the spec, deepened with a navy
/// so headers and hero areas have weight.
abstract final class AppColors {
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryDark = Color(0xFF1D4ED8);
  static const Color navy = Color(0xFF0F1B3D);
  static const Color navySoft = Color(0xFF1E2F5C);
  static const Color primaryContainer = Color(0xFFDBEAFE);
  static const Color primarySoft = Color(0xFFEFF5FF);
  static const Color onPrimaryContainer = Color(0xFF1E3A8A);
  static const Color accent = Color(0xFF14B8A6);

  static const Color success = Color(0xFF16A34A);
  static const Color successContainer = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningDark = Color(0xFFB45309);
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorContainer = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF0284C7);
  static const Color infoContainer = Color(0xFFE0F2FE);
  static const Color violet = Color(0xFF7C3AED);
  static const Color violetContainer = Color(0xFFEDE9FE);

  static const Color background = Color(0xFFF4F6FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE6EAF2);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color neutralContainer = Color(0xFFF1F4F9);

  /// Hero / header gradient.
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, Color(0xFF1E3A8A), primary],
    stops: [0, 0.55, 1],
  );

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3B82F6), primaryDark],
  );

  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x0D0F172A), blurRadius: 24, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x080F172A), blurRadius: 4, offset: Offset(0, 1)),
  ];

  static const List<BoxShadow> raisedShadow = [
    BoxShadow(color: Color(0x262563EB), blurRadius: 24, offset: Offset(0, 10)),
  ];
}

/// Spacing (4 px base) and radii.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 18;
  static const double radiusCard = 22;

  static const double maxContentWidth = 720;
}
