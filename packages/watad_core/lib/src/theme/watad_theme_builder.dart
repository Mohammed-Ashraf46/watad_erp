import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'watad_colors.dart';
import 'watad_spacing.dart';
import 'watad_theme_enums.dart';

/// Immutable theme configuration state for Watad ERP.
@immutable
class ThemeSettings {
  const ThemeSettings({
    this.mode = WatadThemeMode.enterpriseDark,
    this.accent = WatadAccent.corporateBlue,
    this.density = WatadDensity.balanced,
  });

  final WatadThemeMode mode;
  final WatadAccent accent;
  final WatadDensity density;

  ThemeSettings copyWith({
    WatadThemeMode? mode,
    WatadAccent? accent,
    WatadDensity? density,
  }) {
    return ThemeSettings(
      mode: mode ?? this.mode,
      accent: accent ?? this.accent,
      density: density ?? this.density,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ThemeSettings &&
        other.mode == mode &&
        other.accent == accent &&
        other.density == density;
  }

  @override
  int get hashCode => Object.hash(mode, accent, density);
}

/// Builds and caches a complete enterprise [ThemeData] from [ThemeSettings].
/// Memoization prevents rebuilding `GoogleFonts.cairoTextTheme` on unrelated
/// widget rebuilds.
abstract final class WatadThemeBuilder {
  static final Map<ThemeSettings, ThemeData> _themeCache =
      <ThemeSettings, ThemeData>{};

  static ThemeData build(ThemeSettings settings) {
    return _themeCache.putIfAbsent(settings, () => _buildUncached(settings));
  }

  static ThemeData _buildUncached(ThemeSettings settings) {
    final colors = WatadColors.fromPreset(settings.mode, settings.accent);
    final spacing = WatadSpacing.fromDensity(settings.density);
    final brightness = settings.mode.brightness;
    final scale = spacing.fontSizeScale;

    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
    );

    final cairoTheme = GoogleFonts.cairoTextTheme(baseTheme.textTheme).apply(
      bodyColor: colors.textPrimary,
      displayColor: colors.textPrimary,
    );

    final textTheme = cairoTheme.copyWith(
      headlineSmall: cairoTheme.headlineSmall?.copyWith(
        fontSize: 20 * scale,
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      titleLarge: cairoTheme.titleLarge?.copyWith(
        fontSize: 16 * scale,
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      titleMedium: cairoTheme.titleMedium?.copyWith(
        fontSize: 14 * scale,
        fontWeight: FontWeight.w600,
        color: colors.textPrimary,
      ),
      titleSmall: cairoTheme.titleSmall?.copyWith(
        fontSize: 13 * scale,
        fontWeight: FontWeight.w600,
        color: colors.textPrimary,
      ),
      bodyLarge: cairoTheme.bodyLarge?.copyWith(
        fontSize: 14 * scale,
        color: colors.textPrimary,
      ),
      bodyMedium: cairoTheme.bodyMedium?.copyWith(
        fontSize: 13 * scale,
        color: colors.textPrimary,
      ),
      bodySmall: cairoTheme.bodySmall?.copyWith(
        fontSize: 12 * scale,
        color: colors.textSecondary,
      ),
      labelLarge: cairoTheme.labelLarge?.copyWith(
        fontSize: 13 * scale,
        fontWeight: FontWeight.w600,
        color: colors.textPrimary,
      ),
      labelMedium: cairoTheme.labelMedium?.copyWith(
        fontSize: 12 * scale,
        fontWeight: FontWeight.w500,
        color: colors.textSecondary,
      ),
      labelSmall: cairoTheme.labelSmall?.copyWith(
        fontSize: 11 * scale,
        color: colors.textMuted,
      ),
    );

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.accent,
      onPrimary: colors.onAccent,
      secondary: colors.accentHover,
      onSecondary: colors.onAccent,
      error: colors.danger,
      onError: colors.onAccent,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      outline: colors.border,
      outlineVariant: colors.borderStrong,
    );

    return baseTheme.copyWith(
      colorScheme: colorScheme,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: colors.surfaceHover,
      scaffoldBackgroundColor: colors.canvas,
      canvasColor: colors.canvas,
      cardColor: colors.surface,
      dividerColor: colors.border,
      textTheme: textTheme,
      iconTheme: IconThemeData(
        color: colors.textSecondary,
        size: 18,
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 350),
        decoration: BoxDecoration(
          color: colors.panel,
          border: Border.all(color: colors.borderStrong, width: 1),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        textStyle: textTheme.labelSmall?.copyWith(color: colors.textPrimary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: colors.surface,
        contentPadding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          borderSide: BorderSide(color: colors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          borderSide: BorderSide(color: colors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          borderSide: BorderSide(color: colors.accent, width: 1),
        ),
        hintStyle: textTheme.bodySmall?.copyWith(color: colors.textMuted),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
        thumbColor: WidgetStatePropertyAll(colors.borderStrong),
      ),
      extensions: <ThemeExtension<dynamic>>[
        colors,
        spacing,
      ],
    );
  }
}
