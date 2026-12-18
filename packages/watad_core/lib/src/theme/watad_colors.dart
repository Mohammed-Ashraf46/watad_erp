import 'package:flutter/material.dart';
import 'watad_theme_enums.dart';

/// A calm corporate semantic tone with primary stroke/text color and subtle
/// tinted surface/border colors (`~9%` fill, `~25%` border).
@immutable
class WatadSemanticPalette {
  const WatadSemanticPalette({
    required this.primary,
    required this.tintBg,
    required this.tintBorder,
  });

  factory WatadSemanticPalette.fromPrimary(Color primary) {
    return WatadSemanticPalette(
      primary: primary,
      tintBg: primary.withAlpha(23),
      tintBorder: primary.withAlpha(64),
    );
  }

  final Color primary;
  final Color tintBg;
  final Color tintBorder;

  static WatadSemanticPalette lerp(
    WatadSemanticPalette a,
    WatadSemanticPalette b,
    double t,
  ) {
    return WatadSemanticPalette(
      primary: Color.lerp(a.primary, b.primary, t) ?? a.primary,
      tintBg: Color.lerp(a.tintBg, b.tintBg, t) ?? a.tintBg,
      tintBorder: Color.lerp(a.tintBorder, b.tintBorder, t) ?? a.tintBorder,
    );
  }
}

/// Typed semantic color tokens for Watad ERP.
///
/// Screens should read colors exclusively via `context.watadColors` rather than
/// hardcoding hex values.
@immutable
class WatadColors extends ThemeExtension<WatadColors> {
  const WatadColors({
    required this.canvas,
    required this.surface,
    required this.panel,
    required this.surfaceHover,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentHover,
    required this.accentSubtle,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.scrim,
    required this.tableHeader,
    required this.tableRowAlt,
    required this.tableRowHover,
    required this.emerald,
    required this.teal,
    required this.blue,
    required this.indigo,
    required this.amber,
    required this.rose,
  });

  final Color canvas;
  final Color surface;
  final Color panel;
  final Color surfaceHover;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentHover;
  final Color accentSubtle;
  final Color onAccent;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color scrim;
  final Color tableHeader;
  final Color tableRowAlt;
  final Color tableRowHover;

  // Semantic color-coding palettes
  final WatadSemanticPalette emerald;
  final WatadSemanticPalette teal;
  final WatadSemanticPalette blue;
  final WatadSemanticPalette indigo;
  final WatadSemanticPalette amber;
  final WatadSemanticPalette rose;

  /// Builds a [WatadColors] palette for the given [mode] and [accent].
  factory WatadColors.fromPreset(WatadThemeMode mode, WatadAccent accent) {
    final accentColor = accent.primary;
    final accentHover = accent.hover;

    switch (mode) {
      case WatadThemeMode.enterpriseDark:
        return WatadColors(
          canvas: const Color(0xFF0F1115),
          surface: const Color(0xFF161920),
          panel: const Color(0xFF1C2029),
          surfaceHover: const Color(0xFF232834),
          border: const Color(0xFF272C38),
          borderStrong: const Color(0xFF363D4E),
          textPrimary: const Color(0xFFF1F5F9),
          textSecondary: const Color(0xFF94A3B8),
          textMuted: const Color(0xFF64748B),
          accent: accentColor,
          accentHover: accentHover,
          accentSubtle: accentColor.withAlpha(36),
          onAccent: const Color(0xFFFFFFFF),
          success: const Color(0xFF10B981),
          warning: const Color(0xFFF59E0B),
          danger: const Color(0xFFF43F5E),
          info: const Color(0xFF3B82F6),
          scrim: const Color(0x99000000),
          tableHeader: const Color(0xFF191D26),
          tableRowAlt: const Color(0xFF13161C),
          tableRowHover: const Color(0xFF202530),
          emerald: WatadSemanticPalette.fromPrimary(const Color(0xFF10B981)),
          teal: WatadSemanticPalette.fromPrimary(const Color(0xFF14B8A6)),
          blue: WatadSemanticPalette.fromPrimary(const Color(0xFF3B82F6)),
          indigo: WatadSemanticPalette.fromPrimary(const Color(0xFF6366F1)),
          amber: WatadSemanticPalette.fromPrimary(const Color(0xFFF59E0B)),
          rose: WatadSemanticPalette.fromPrimary(const Color(0xFFF43F5E)),
        );

      case WatadThemeMode.enterpriseLight:
        return WatadColors(
          canvas: const Color(0xFFF5F6F8),
          surface: const Color(0xFFFFFFFF),
          panel: const Color(0xFFF8FAFC),
          surfaceHover: const Color(0xFFEEF1F6),
          border: const Color(0xFFE2E5EC),
          borderStrong: const Color(0xFFCBD2DF),
          textPrimary: const Color(0xFF0F172A),
          textSecondary: const Color(0xFF475569),
          textMuted: const Color(0xFF64748B),
          accent: accentColor,
          accentHover: accentHover,
          accentSubtle: accentColor.withAlpha(24),
          onAccent: const Color(0xFFFFFFFF),
          success: const Color(0xFF059669),
          warning: const Color(0xFFD97706),
          danger: const Color(0xFFE11D48),
          info: const Color(0xFF2563EB),
          scrim: const Color(0x660F172A),
          tableHeader: const Color(0xFFF1F3F7),
          tableRowAlt: const Color(0xFFFAFBFD),
          tableRowHover: const Color(0xFFEDF1F7),
          emerald: WatadSemanticPalette.fromPrimary(const Color(0xFF059669)),
          teal: WatadSemanticPalette.fromPrimary(const Color(0xFF0D9488)),
          blue: WatadSemanticPalette.fromPrimary(const Color(0xFF2563EB)),
          indigo: WatadSemanticPalette.fromPrimary(const Color(0xFF4F46E5)),
          amber: WatadSemanticPalette.fromPrimary(const Color(0xFFD97706)),
          rose: WatadSemanticPalette.fromPrimary(const Color(0xFFE11D48)),
        );

      case WatadThemeMode.highContrastPos:
        return WatadColors(
          canvas: const Color(0xFF000000),
          surface: const Color(0xFF0A0A0A),
          panel: const Color(0xFF141414),
          surfaceHover: const Color(0xFF1F1F1F),
          border: const Color(0xFF3F3F46),
          borderStrong: const Color(0xFF71717A),
          textPrimary: const Color(0xFFFFFFFF),
          textSecondary: const Color(0xFFE4E4E7),
          textMuted: const Color(0xFFA1A1AA),
          accent: accentColor,
          accentHover: accentHover,
          accentSubtle: accentColor.withAlpha(56),
          onAccent: const Color(0xFFFFFFFF),
          success: const Color(0xFF22C55E),
          warning: const Color(0xFFFACC15),
          danger: const Color(0xFFF43F5E),
          info: const Color(0xFF60A5FA),
          scrim: const Color(0xB3000000),
          tableHeader: const Color(0xFF121212),
          tableRowAlt: const Color(0xFF050505),
          tableRowHover: const Color(0xFF1E1E1E),
          emerald: WatadSemanticPalette.fromPrimary(const Color(0xFF10B981)),
          teal: WatadSemanticPalette.fromPrimary(const Color(0xFF14B8A6)),
          blue: WatadSemanticPalette.fromPrimary(const Color(0xFF3B82F6)),
          indigo: WatadSemanticPalette.fromPrimary(const Color(0xFF818CF8)),
          amber: WatadSemanticPalette.fromPrimary(const Color(0xFFFBBF24)),
          rose: WatadSemanticPalette.fromPrimary(const Color(0xFFFB7185)),
        );
    }
  }

  @override
  WatadColors copyWith({
    Color? canvas,
    Color? surface,
    Color? panel,
    Color? surfaceHover,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentHover,
    Color? accentSubtle,
    Color? onAccent,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? scrim,
    Color? tableHeader,
    Color? tableRowAlt,
    Color? tableRowHover,
    WatadSemanticPalette? emerald,
    WatadSemanticPalette? teal,
    WatadSemanticPalette? blue,
    WatadSemanticPalette? indigo,
    WatadSemanticPalette? amber,
    WatadSemanticPalette? rose,
  }) {
    return WatadColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      panel: panel ?? this.panel,
      surfaceHover: surfaceHover ?? this.surfaceHover,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentHover: accentHover ?? this.accentHover,
      accentSubtle: accentSubtle ?? this.accentSubtle,
      onAccent: onAccent ?? this.onAccent,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      scrim: scrim ?? this.scrim,
      tableHeader: tableHeader ?? this.tableHeader,
      tableRowAlt: tableRowAlt ?? this.tableRowAlt,
      tableRowHover: tableRowHover ?? this.tableRowHover,
      emerald: emerald ?? this.emerald,
      teal: teal ?? this.teal,
      blue: blue ?? this.blue,
      indigo: indigo ?? this.indigo,
      amber: amber ?? this.amber,
      rose: rose ?? this.rose,
    );
  }

  @override
  WatadColors lerp(ThemeExtension<WatadColors>? other, double t) {
    if (other is! WatadColors) return this;
    return WatadColors(
      canvas: Color.lerp(canvas, other.canvas, t) ?? canvas,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      panel: Color.lerp(panel, other.panel, t) ?? panel,
      surfaceHover: Color.lerp(surfaceHover, other.surfaceHover, t) ?? surfaceHover,
      border: Color.lerp(border, other.border, t) ?? border,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t) ?? borderStrong,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentHover: Color.lerp(accentHover, other.accentHover, t) ?? accentHover,
      accentSubtle: Color.lerp(accentSubtle, other.accentSubtle, t) ?? accentSubtle,
      onAccent: Color.lerp(onAccent, other.onAccent, t) ?? onAccent,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      info: Color.lerp(info, other.info, t) ?? info,
      scrim: Color.lerp(scrim, other.scrim, t) ?? scrim,
      tableHeader: Color.lerp(tableHeader, other.tableHeader, t) ?? tableHeader,
      tableRowAlt: Color.lerp(tableRowAlt, other.tableRowAlt, t) ?? tableRowAlt,
      tableRowHover: Color.lerp(tableRowHover, other.tableRowHover, t) ?? tableRowHover,
      emerald: WatadSemanticPalette.lerp(emerald, other.emerald, t),
      teal: WatadSemanticPalette.lerp(teal, other.teal, t),
      blue: WatadSemanticPalette.lerp(blue, other.blue, t),
      indigo: WatadSemanticPalette.lerp(indigo, other.indigo, t),
      amber: WatadSemanticPalette.lerp(amber, other.amber, t),
      rose: WatadSemanticPalette.lerp(rose, other.rose, t),
    );
  }
}
