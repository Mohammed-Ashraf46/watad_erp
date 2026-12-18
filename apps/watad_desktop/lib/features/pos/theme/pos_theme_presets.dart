import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

import '../models/pos_models.dart';

/// User-selectable eye-comfortable Sales Mode POS color themes.
enum PosThemePreset {
  watadBlue('أزرق وتد', Color(0xFF1D4ED8)),
  calmEmerald('أخضر زمردي', Color(0xFF047857)),
  oceanTeal('تيل هادئ', Color(0xFF0F766E)),
  warmSand('رملي دافئ', Color(0xFFB45309)),
  darkSlate('ليلي فحمي', Color(0xFF38BDF8)),
  midnightEmerald('ليلي زمردي', Color(0xFF10B981));

  const PosThemePreset(this.labelAr, this.swatchColor);
  final String labelAr;
  final Color swatchColor;
}

/// Immutable solid-matte palette driving the entire POS cockpit and scoped
/// local `ThemeData` isolation so global app Dark/Light mode never leaks into
/// POS inputs or surfaces.
@immutable
class PosPalette {
  const PosPalette({
    required this.isDark,
    required this.isReturnLocked,
    required this.canvas,
    required this.surface,
    required this.panel,
    required this.topBarBg,
    required this.topBarBorder,
    required this.topBarForeground,
    required this.inputFill,
    required this.inputHoverFill,
    required this.inputBorder,
    required this.border,
    required this.borderStrong,
    required this.primary,
    required this.onPrimary,
    required this.heroCardBg,
    required this.heroCardBorder,
    required this.scannerRing,
    required this.selectedRowBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.danger,
    required this.changeSuccessText,
    required this.changeSuccessBg,
  });

  final bool isDark;
  final bool isReturnLocked;
  final Color canvas;
  final Color surface;
  final Color panel;
  final Color topBarBg;
  final Color topBarBorder;
  final Color topBarForeground;
  final Color inputFill;
  final Color inputHoverFill;
  final Color inputBorder;
  final Color border;
  final Color borderStrong;
  final Color primary;
  final Color onPrimary;
  final Color heroCardBg;
  final Color heroCardBorder;
  final Color scannerRing;
  final Color selectedRowBg;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color danger;
  final Color changeSuccessText;
  final Color changeSuccessBg;

  /// Builds an isolated `ThemeData` for the POS widget tree and POS dialogs so
  /// global `ThemeMode.dark` never leaks dark input hover/fill colors into a
  /// Light POS preset (or vice versa).
  ThemeData buildThemeData(BuildContext context) {
    final base = WatadThemeBuilder.build(
      ThemeSettings(
        mode: isDark
            ? WatadThemeMode.enterpriseDark
            : WatadThemeMode.enterpriseLight,
        density: WatadDensity.compact,
      ),
    );
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final radius = BorderRadius.circular(8);

    return base.copyWith(
      brightness: brightness,
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      cardColor: surface,
      splashFactory: NoSplash.splashFactory,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: primary,
        onPrimary: onPrimary,
        secondary: primary,
        onSecondary: onPrimary,
        error: danger,
        onError: Colors.white,
        surface: surface,
        onSurface: textPrimary,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: primary.withValues(alpha: 0.24),
        selectionHandleColor: primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        hoverColor: inputHoverFill,
        focusColor: inputFill,
        hintStyle: TextStyle(color: textMuted),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: inputBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: inputBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: primary, width: 2),
        ),
      ),
    );
  }

  /// Strictly locked matte crimson/rose palette for Return Mode (`وضع الإرجاع`).
  static const PosPalette returnLockedRed = PosPalette(
    isDark: false,
    isReturnLocked: true,
    canvas: Color(0xFFFEF2F2),
    surface: Color(0xFFFFFFFF),
    panel: Color(0xFFFEE2E2),
    topBarBg: Color(0xFFB91C1C),
    topBarBorder: Color(0xFF991B1B),
    topBarForeground: Color(0xFFFFFFFF),
    inputFill: Color(0xFFFFFFFF),
    inputHoverFill: Color(0xFFFEF2F2),
    inputBorder: Color(0xFFFCA5A5),
    border: Color(0xFFFCA5A5),
    borderStrong: Color(0xFF991B1B),
    primary: Color(0xFFDC2626),
    onPrimary: Color(0xFFFFFFFF),
    heroCardBg: Color(0xFFFEE2E2),
    heroCardBorder: Color(0xFF991B1B),
    scannerRing: Color(0xFFDC2626),
    selectedRowBg: Color(0xFFFEE2E2),
    textPrimary: Color(0xFF450A0A),
    textSecondary: Color(0xFF7F1D1D),
    textMuted: Color(0xFF991B1B),
    success: Color(0xFF047857),
    warning: Color(0xFFB45309),
    danger: Color(0xFFB91C1C),
    changeSuccessText: Color(0xFF047857),
    changeSuccessBg: Color(0xFFECFDF5),
  );

  static const PosPalette _watadBlue = PosPalette(
    isDark: false,
    isReturnLocked: false,
    canvas: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    panel: Color(0xFFF1F5F9),
    topBarBg: Color(0xFFEFF6FF),
    topBarBorder: Color(0xFFBFDBFE),
    topBarForeground: Color(0xFF1E3A8A),
    inputFill: Color(0xFFFFFFFF),
    inputHoverFill: Color(0xFFF1F5F9),
    inputBorder: Color(0xFFCBD5E1),
    border: Color(0xFFE2E8F0),
    borderStrong: Color(0xFFCBD5E1),
    primary: Color(0xFF1D4ED8),
    onPrimary: Color(0xFFFFFFFF),
    heroCardBg: Color(0xFFEFF6FF),
    heroCardBorder: Color(0xFF93C5FD),
    scannerRing: Color(0xFF1D4ED8),
    selectedRowBg: Color(0xFFEFF6FF),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF64748B),
    success: Color(0xFF047857),
    warning: Color(0xFFB45309),
    danger: Color(0xFFDC2626),
    changeSuccessText: Color(0xFF047857),
    changeSuccessBg: Color(0xFFECFDF5),
  );

  static const PosPalette _calmEmerald = PosPalette(
    isDark: false,
    isReturnLocked: false,
    canvas: Color(0xFFF4FBF7),
    surface: Color(0xFFFFFFFF),
    panel: Color(0xFFEAF7F0),
    topBarBg: Color(0xFFECFDF5),
    topBarBorder: Color(0xFFA7F3D0),
    topBarForeground: Color(0xFF064E3B),
    inputFill: Color(0xFFFFFFFF),
    inputHoverFill: Color(0xFFF0FDF4),
    inputBorder: Color(0xFFA7F3D0),
    border: Color(0xFFD1FAE5),
    borderStrong: Color(0xFFA7F3D0),
    primary: Color(0xFF047857),
    onPrimary: Color(0xFFFFFFFF),
    heroCardBg: Color(0xFFECFDF5),
    heroCardBorder: Color(0xFF6EE7B7),
    scannerRing: Color(0xFF047857),
    selectedRowBg: Color(0xFFECFDF5),
    textPrimary: Color(0xFF06281E),
    textSecondary: Color(0xFF335C4D),
    textMuted: Color(0xFF52796A),
    success: Color(0xFF047857),
    warning: Color(0xFFB45309),
    danger: Color(0xFFDC2626),
    changeSuccessText: Color(0xFF047857),
    changeSuccessBg: Color(0xFFECFDF5),
  );

  static const PosPalette _oceanTeal = PosPalette(
    isDark: false,
    isReturnLocked: false,
    canvas: Color(0xFFF3FAFA),
    surface: Color(0xFFFFFFFF),
    panel: Color(0xFFE6F4F4),
    topBarBg: Color(0xFFF0FDFA),
    topBarBorder: Color(0xFF99F6E4),
    topBarForeground: Color(0xFF134E4A),
    inputFill: Color(0xFFFFFFFF),
    inputHoverFill: Color(0xFFE6FFFA),
    inputBorder: Color(0xFF99F6E4),
    border: Color(0xFFCCFBF1),
    borderStrong: Color(0xFF99F6E4),
    primary: Color(0xFF0F766E),
    onPrimary: Color(0xFFFFFFFF),
    heroCardBg: Color(0xFFF0FDFA),
    heroCardBorder: Color(0xFF5EEAD4),
    scannerRing: Color(0xFF0F766E),
    selectedRowBg: Color(0xFFF0FDFA),
    textPrimary: Color(0xFF0B2E2C),
    textSecondary: Color(0xFF365E5B),
    textMuted: Color(0xFF527C79),
    success: Color(0xFF047857),
    warning: Color(0xFFB45309),
    danger: Color(0xFFDC2626),
    changeSuccessText: Color(0xFF047857),
    changeSuccessBg: Color(0xFFECFDF5),
  );

  static const PosPalette _warmSand = PosPalette(
    isDark: false,
    isReturnLocked: false,
    canvas: Color(0xFFFAF8F5),
    surface: Color(0xFFFFFDF9),
    panel: Color(0xFFF3EFE8),
    topBarBg: Color(0xFFF5EFE6),
    topBarBorder: Color(0xFFE2D4C0),
    topBarForeground: Color(0xFF451A03),
    inputFill: Color(0xFFFFFDF9),
    inputHoverFill: Color(0xFFFDF8F0),
    inputBorder: Color(0xFFD6CCBC),
    border: Color(0xFFE7E0D4),
    borderStrong: Color(0xFFD6CCBC),
    primary: Color(0xFFB45309),
    onPrimary: Color(0xFFFFFFFF),
    heroCardBg: Color(0xFFFEF3C7),
    heroCardBorder: Color(0xFFFCD34D),
    scannerRing: Color(0xFFB45309),
    selectedRowBg: Color(0xFFFEF3C7),
    textPrimary: Color(0xFF292524),
    textSecondary: Color(0xFF57534E),
    textMuted: Color(0xFF78716C),
    success: Color(0xFF047857),
    warning: Color(0xFFB45309),
    danger: Color(0xFFDC2626),
    changeSuccessText: Color(0xFF047857),
    changeSuccessBg: Color(0xFFECFDF5),
  );

  static const PosPalette _darkSlate = PosPalette(
    isDark: true,
    isReturnLocked: false,
    canvas: Color(0xFF0F172A),
    surface: Color(0xFF1E293B),
    panel: Color(0xFF162032),
    topBarBg: Color(0xFF020617),
    topBarBorder: Color(0xFF334155),
    topBarForeground: Color(0xFFF8FAFC),
    inputFill: Color(0xFF0F172A),
    inputHoverFill: Color(0xFF1E293B),
    inputBorder: Color(0xFF475569),
    border: Color(0xFF334155),
    borderStrong: Color(0xFF475569),
    primary: Color(0xFF38BDF8),
    onPrimary: Color(0xFF0F172A),
    heroCardBg: Color(0xFF172554),
    heroCardBorder: Color(0xFF0284C7),
    scannerRing: Color(0xFF38BDF8),
    selectedRowBg: Color(0xFF1E3A5F),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFFCBD5E1),
    textMuted: Color(0xFF94A3B8),
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    changeSuccessText: Color(0xFF34D399),
    changeSuccessBg: Color(0xFF064E3B),
  );

  static const PosPalette _midnightEmerald = PosPalette(
    isDark: true,
    isReturnLocked: false,
    canvas: Color(0xFF0B1311),
    surface: Color(0xFF13201C),
    panel: Color(0xFF0F1A17),
    topBarBg: Color(0xFF050A08),
    topBarBorder: Color(0xFF1E352D),
    topBarForeground: Color(0xFFECFDF5),
    inputFill: Color(0xFF0B1311),
    inputHoverFill: Color(0xFF13201C),
    inputBorder: Color(0xFF2B4C41),
    border: Color(0xFF1E352D),
    borderStrong: Color(0xFF2B4C41),
    primary: Color(0xFF10B981),
    onPrimary: Color(0xFF052E16),
    heroCardBg: Color(0xFF064E3B),
    heroCardBorder: Color(0xFF10B981),
    scannerRing: Color(0xFF10B981),
    selectedRowBg: Color(0xFF0D3B2E),
    textPrimary: Color(0xFFECFDF5),
    textSecondary: Color(0xFFA7F3D0),
    textMuted: Color(0xFF6EE7B7),
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    changeSuccessText: Color(0xFF34D399),
    changeSuccessBg: Color(0xFF064E3B),
  );

  /// Always returns [returnLockedRed] when [mode] is [PosMode.returnMode],
  /// guaranteeing Return Mode can never inherit a non-red theme.
  static PosPalette resolve({
    required PosMode mode,
    required PosThemePreset salesPreset,
  }) {
    if (mode == PosMode.returnMode) return returnLockedRed;
    return switch (salesPreset) {
      PosThemePreset.watadBlue => _watadBlue,
      PosThemePreset.calmEmerald => _calmEmerald,
      PosThemePreset.oceanTeal => _oceanTeal,
      PosThemePreset.warmSand => _warmSand,
      PosThemePreset.darkSlate => _darkSlate,
      PosThemePreset.midnightEmerald => _midnightEmerald,
    };
  }
}
