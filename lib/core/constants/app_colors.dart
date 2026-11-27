import 'package:flutter/material.dart';

/// Centralized color palette following an understated enterprise aesthetic.
abstract final class AppColors {
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF1F5F9);

  static const Color border = Color(0xFFE2E8F0);
  static const Color borderStrong = Color(0xFFCBD5E1);

  static const Color primary = Color(0xFF0F172A);
  static const Color primarySoft = Color(0xFF1E293B);
  static const Color secondary = Color(0xFF0D9488);
  static const Color secondarySurface = Color(0xFFF0FDFA);
  static const Color secondaryBorder = Color(0xFF99F6E4);

  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF334155);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textHint = Color(0xFF94A3B8);

  static const Color error = Color(0xFFDC2626);
  static const Color errorSurface = Color(0xFFFEF2F2);
  static const Color success = Color(0xFF059669);
  static const Color successSurface = Color(0xFFECFDF5);
  static const Color warning = Color(0xFFD97706);
}
