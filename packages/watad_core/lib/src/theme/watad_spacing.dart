import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'watad_theme_enums.dart';

/// Typed spacing and density tokens for Watad ERP.
@immutable
class WatadSpacing extends ThemeExtension<WatadSpacing> {
  const WatadSpacing({
    required this.density,
    required this.xs,
    required this.sm,
    required this.md,
    required this.lg,
    required this.xl,
    required this.rowHeight,
    required this.cellPaddingH,
    required this.cellPaddingV,
    required this.controlHeight,
    required this.tabBarHeight,
    required this.borderRadius,
    required this.fontSizeScale,
  });

  final WatadDensity density;
  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;
  final double rowHeight;
  final double cellPaddingH;
  final double cellPaddingV;
  final double controlHeight;
  final double tabBarHeight;
  final double borderRadius;
  final double fontSizeScale;

  /// Creates density-aware spacing tokens for the given [density].
  factory WatadSpacing.fromDensity(WatadDensity density) {
    switch (density) {
      case WatadDensity.compact:
        return const WatadSpacing(
          density: WatadDensity.compact,
          xs: 4,
          sm: 6,
          md: 10,
          lg: 14,
          xl: 18,
          rowHeight: 32,
          cellPaddingH: 10,
          cellPaddingV: 4,
          controlHeight: 30,
          tabBarHeight: 38,
          borderRadius: 4,
          fontSizeScale: 0.94,
        );
      case WatadDensity.balanced:
        return const WatadSpacing(
          density: WatadDensity.balanced,
          xs: 4,
          sm: 8,
          md: 12,
          lg: 16,
          xl: 24,
          rowHeight: 40,
          cellPaddingH: 14,
          cellPaddingV: 8,
          controlHeight: 36,
          tabBarHeight: 40,
          borderRadius: 6,
          fontSizeScale: 1.0,
        );
      case WatadDensity.touch:
        return const WatadSpacing(
          density: WatadDensity.touch,
          xs: 6,
          sm: 10,
          md: 16,
          lg: 20,
          xl: 28,
          rowHeight: 50,
          cellPaddingH: 16,
          cellPaddingV: 12,
          controlHeight: 44,
          tabBarHeight: 42,
          borderRadius: 6,
          fontSizeScale: 1.06,
        );
    }
  }

  @override
  WatadSpacing copyWith({
    WatadDensity? density,
    double? xs,
    double? sm,
    double? md,
    double? lg,
    double? xl,
    double? rowHeight,
    double? cellPaddingH,
    double? cellPaddingV,
    double? controlHeight,
    double? tabBarHeight,
    double? borderRadius,
    double? fontSizeScale,
  }) {
    return WatadSpacing(
      density: density ?? this.density,
      xs: xs ?? this.xs,
      sm: sm ?? this.sm,
      md: md ?? this.md,
      lg: lg ?? this.lg,
      xl: xl ?? this.xl,
      rowHeight: rowHeight ?? this.rowHeight,
      cellPaddingH: cellPaddingH ?? this.cellPaddingH,
      cellPaddingV: cellPaddingV ?? this.cellPaddingV,
      controlHeight: controlHeight ?? this.controlHeight,
      tabBarHeight: tabBarHeight ?? this.tabBarHeight,
      borderRadius: borderRadius ?? this.borderRadius,
      fontSizeScale: fontSizeScale ?? this.fontSizeScale,
    );
  }

  @override
  WatadSpacing lerp(ThemeExtension<WatadSpacing>? other, double t) {
    if (other is! WatadSpacing) return this;
    return WatadSpacing(
      density: t < 0.5 ? density : other.density,
      xs: lerpDouble(xs, other.xs, t) ?? xs,
      sm: lerpDouble(sm, other.sm, t) ?? sm,
      md: lerpDouble(md, other.md, t) ?? md,
      lg: lerpDouble(lg, other.lg, t) ?? lg,
      xl: lerpDouble(xl, other.xl, t) ?? xl,
      rowHeight: lerpDouble(rowHeight, other.rowHeight, t) ?? rowHeight,
      cellPaddingH: lerpDouble(cellPaddingH, other.cellPaddingH, t) ?? cellPaddingH,
      cellPaddingV: lerpDouble(cellPaddingV, other.cellPaddingV, t) ?? cellPaddingV,
      controlHeight: lerpDouble(controlHeight, other.controlHeight, t) ?? controlHeight,
      tabBarHeight: lerpDouble(tabBarHeight, other.tabBarHeight, t) ?? tabBarHeight,
      borderRadius: lerpDouble(borderRadius, other.borderRadius, t) ?? borderRadius,
      fontSizeScale: lerpDouble(fontSizeScale, other.fontSizeScale, t) ?? fontSizeScale,
    );
  }
}
