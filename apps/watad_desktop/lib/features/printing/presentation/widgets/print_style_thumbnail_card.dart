import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

import '../../models/print_models.dart';

/// Miniature 120fps pure-Flutter preview card illustrating a [PrintDesignStyle]
/// combined with [colorTheme] and [sketchPattern], giving unmistakable visual
/// differentiation across Banner, Dual Split, Starburst, Ribbon, Festive & Barcode layouts.
class PrintStyleThumbnailCard extends StatelessWidget {
  const PrintStyleThumbnailCard({
    super.key,
    required this.style,
    required this.colorTheme,
    required this.sketchPattern,
    required this.selected,
    required this.onTap,
  });

  final PrintDesignStyle style;
  final PrintColorTheme colorTheme;
  final PrintSketchPattern sketchPattern;
  final bool selected;
  final VoidCallback onTap;

  IconData _sketchIcon(PrintSketchPattern pattern) => switch (pattern) {
        PrintSketchPattern.christmas => Icons.ac_unit_rounded,
        PrintSketchPattern.ramadan => Icons.nights_stay_outlined,
        PrintSketchPattern.supermarket => Icons.shopping_cart_outlined,
        PrintSketchPattern.freshBotanical => Icons.eco_outlined,
        PrintSketchPattern.saleEnergy => Icons.percent_rounded,
        PrintSketchPattern.geometricPattern => Icons.grid_4x4_rounded,
        PrintSketchPattern.auto || PrintSketchPattern.none => Icons.layers_clear,
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final primary = Color(colorTheme.primaryInt);
    final secondary = Color(colorTheme.secondaryInt);
    final accent = Color(colorTheme.accentInt);
    final tint = Color(colorTheme.tintSurfaceInt);
    final effectiveSketch = sketchPattern.resolveEffective(colorTheme);

    return Tooltip(
      message: style.descriptionAr,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        borderRadius: BorderRadius.circular(spacing.borderRadius),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: selected ? colors.accentSubtle : colors.surface,
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            border: Border.all(
              color: selected ? primary : colors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Miniature Mock Layout Canvas
              Container(
                height: 62,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: _hasOuterBorder(style)
                        ? primary
                        : const Color(0xFFCBD5E1),
                    width: _hasOuterBorder(style) ? 1.6 : 0.8,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    if (effectiveSketch != PrintSketchPattern.none) ...[
                      PositionedDirectional(
                        end: 5,
                        bottom: 4,
                        child: Icon(
                          _sketchIcon(effectiveSketch),
                          size: 16,
                          color: primary.withValues(alpha: 0.22),
                        ),
                      ),
                      PositionedDirectional(
                        start: 5,
                        top: 14,
                        child: Icon(
                          _sketchIcon(effectiveSketch),
                          size: 12,
                          color: accent.withValues(alpha: 0.24),
                        ),
                      ),
                    ],
                    _buildMiniPreviewBody(
                      primary: primary,
                      secondary: secondary,
                      accent: accent,
                      tint: tint,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                style.labelAr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: selected ? primary : colors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _hasOuterBorder(PrintDesignStyle s) =>
      s == PrintDesignStyle.barcodeFramedPill ||
      s == PrintDesignStyle.ticketFestiveFrame ||
      s == PrintDesignStyle.signStarburstPoster ||
      s == PrintDesignStyle.signRibbonLuxury ||
      s == PrintDesignStyle.signFestiveCelebration;

  Widget _miniBarcodeStrip() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 11; i++)
            Container(
              width: i.isEven ? 1.5 : 2.5,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 0.7),
              color: const Color(0xFF0F172A),
            ),
        ],
      );

  Widget _buildMiniPreviewBody({
    required Color primary,
    required Color secondary,
    required Color accent,
    required Color tint,
  }) {
    switch (style) {
      case PrintDesignStyle.ticketSplitDual:
      case PrintDesignStyle.signModernSplit:
        return Row(
          children: [
            Container(
              width: 34,
              color: primary,
              padding: const EdgeInsets.all(4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(height: 4, width: 22, color: Colors.white70),
                  Container(height: 7, width: 20, color: accent),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(height: 4.5, width: 52, color: Colors.black38),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: tint,
                        border: Border.all(color: primary, width: 1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Container(height: 8, width: 32, color: primary),
                    ),
                    _miniBarcodeStrip(),
                  ],
                ),
              ),
            ),
          ],
        );

      case PrintDesignStyle.ticketMinimalClean:
        return Row(
          children: [
            Container(width: 4, color: primary),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(height: 4.5, width: 64, color: Colors.black38),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _miniBarcodeStrip(),
                        Container(height: 11, width: 28, color: primary),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

      case PrintDesignStyle.ticketStarburstDeal:
      case PrintDesignStyle.signStarburstPoster:
        return Column(
          children: [
            Container(
              height: 11,
              color: primary,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(height: 3.5, width: 40, color: Colors.white70),
                  Container(height: 3.5, width: 16, color: Colors.white54),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(height: 4, width: 54, color: Colors.black38),
                        Container(
                          height: 17,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: tint,
                            border: Border.all(color: primary, width: 1),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          alignment: Alignment.center,
                          child: Container(height: 8, width: 34, color: primary),
                        ),
                        _miniBarcodeStrip(),
                      ],
                    ),
                    PositionedDirectional(
                      end: 0,
                      top: 6,
                      child: Container(
                        width: 15,
                        height: 15,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: secondary, width: 1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

      case PrintDesignStyle.signRibbonLuxury:
      case PrintDesignStyle.ticketFestiveFrame:
      case PrintDesignStyle.signFestiveCelebration:
        final isRibbon = style == PrintDesignStyle.signRibbonLuxury;
        return Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            border: Border.all(color: accent, width: 0.8),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Column(
            children: [
              isRibbon
                  ? Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Container(
                        height: 10,
                        width: 72,
                        decoration: BoxDecoration(
                          color: primary,
                          border: Border.all(color: accent, width: 0.8),
                        ),
                      ),
                    )
                  : Container(
                      height: 12,
                      color: primary,
                      alignment: Alignment.center,
                      child: Container(height: 4, width: 42, color: accent),
                    ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(height: 4, width: 54, color: Colors.black26),
                      Container(
                        height: 13,
                        width: 58,
                        decoration: BoxDecoration(
                          color: tint,
                          border: Border.all(color: primary, width: 0.8),
                        ),
                        alignment: Alignment.center,
                        child: Container(height: 6, width: 28, color: primary),
                      ),
                      _miniBarcodeStrip(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

      case PrintDesignStyle.barcodePromoRibbon:
        return Container(
          color: tint.withValues(alpha: 0.55),
          padding: const EdgeInsets.all(5),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(height: 4.5, width: 48, color: Colors.black45),
                  Container(height: 7, width: 18, color: accent),
                ],
              ),
              _miniBarcodeStrip(),
              Align(
                alignment: AlignmentDirectional.bottomEnd,
                child: Container(height: 7, width: 28, color: primary),
              ),
            ],
          ),
        );

      case PrintDesignStyle.barcodeFramedPill:
      case PrintDesignStyle.barcodeClassic:
        return Padding(
          padding: const EdgeInsets.all(5),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(height: 4, width: 60, color: Colors.black38),
              _miniBarcodeStrip(),
              Align(
                alignment: AlignmentDirectional.bottomEnd,
                child: Container(
                  height: 8,
                  width: 30,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(
                      style == PrintDesignStyle.barcodeFramedPill ? 3 : 0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

      default:
        // Header Band / Mega Banner / Hypermarket Classic
        return Column(
          children: [
            Container(
              height: 13,
              color: primary,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(height: 4, width: 38, color: Colors.white70),
                  Container(height: 6, width: 16, color: accent),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(height: 4, width: 60, color: Colors.black26),
                    Container(
                      height: 14,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      color: tint,
                      alignment: Alignment.center,
                      child: Container(height: 7, width: 34, color: secondary),
                    ),
                    _miniBarcodeStrip(),
                  ],
                ),
              ),
            ),
          ],
        );
    }
  }
}
