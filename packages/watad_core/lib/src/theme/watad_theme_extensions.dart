import 'package:flutter/material.dart';
import 'watad_colors.dart';
import 'watad_spacing.dart';

/// Convenience extensions for accessing Watad theme tokens and tabular typography.
extension WatadThemeContextExtension on BuildContext {
  WatadColors get watadColors =>
      Theme.of(this).extension<WatadColors>() ??
      (throw StateError('WatadColors extension not registered on ThemeData'));

  WatadSpacing get watadSpacing =>
      Theme.of(this).extension<WatadSpacing>() ??
      (throw StateError('WatadSpacing extension not registered on ThemeData'));

  /// Returns a [TextStyle] with `FontFeature.tabularFigures()` enabled for
  /// crisp numeric/financial column alignment.
  TextStyle tabularStyle([TextStyle? base]) {
    final resolved = base ?? Theme.of(this).textTheme.bodyMedium ?? const TextStyle();
    return resolved.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
