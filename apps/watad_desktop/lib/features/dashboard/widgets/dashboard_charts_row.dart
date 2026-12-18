import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../models/dashboard_models.dart';
import 'dashboard_formatters.dart';

/// Row 2: Primary Interactive Chart (65%) + Donut Statistics Card (35%).
class DashboardChartsRow extends StatelessWidget {
  const DashboardChartsRow({
    super.key,
    required this.snapshot,
    required this.chartMode,
    required this.donutMode,
    required this.onChartModeChanged,
    required this.onDonutModeChanged,
  });

  final DashboardSnapshot snapshot;
  final DashboardChartMode chartMode;
  final DashboardDonutMode donutMode;
  final ValueChanged<DashboardChartMode> onChartModeChanged;
  final ValueChanged<DashboardDonutMode> onDonutModeChanged;

  @override
  Widget build(BuildContext context) {
    final spacing = context.watadSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final primaryCard = _PrimaryChartCard(
          snapshot: snapshot,
          chartMode: chartMode,
          onChartModeChanged: onChartModeChanged,
        );
        final donutCard = _DonutStatsCard(
          snapshot: snapshot,
          donutMode: donutMode,
          onDonutModeChanged: onDonutModeChanged,
        );

        if (!isWide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              primaryCard,
              SizedBox(height: spacing.md),
              donutCard,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 65, child: primaryCard),
            SizedBox(width: spacing.md),
            Expanded(flex: 35, child: donutCard),
          ],
        );
      },
    );
  }
}

class _PrimaryChartCard extends StatefulWidget {
  const _PrimaryChartCard({
    required this.snapshot,
    required this.chartMode,
    required this.onChartModeChanged,
  });

  final DashboardSnapshot snapshot;
  final DashboardChartMode chartMode;
  final ValueChanged<DashboardChartMode> onChartModeChanged;

  @override
  State<_PrimaryChartCard> createState() => _PrimaryChartCardState();
}

class _PrimaryChartCardState extends State<_PrimaryChartCard> {
  final ValueNotifier<int?> _hoveredIndex = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _hoveredIndex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final hourly = widget.snapshot.hourlySales;
    final comparison = widget.snapshot.salesVsPurchases;
    final count = widget.chartMode == DashboardChartMode.hourlySales
        ? hourly.length
        : comparison.length;

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('تحليل المبيعات والمشتريات', style: textTheme.titleSmall),
              _MiniSegmentedToggle<DashboardChartMode>(
                values: DashboardChartMode.values,
                selected: widget.chartMode,
                labelOf: (m) => m.labelAr,
                onChanged: (mode) {
                  _hoveredIndex.value = null;
                  widget.onChartModeChanged(mode);
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Legend / Hover Info Bar
          SizedBox(
            height: 22,
            child: ValueListenableBuilder<int?>(
              valueListenable: _hoveredIndex,
              builder: (context, hovered, _) {
                return Row(
                  children: [
                    if (widget.chartMode == DashboardChartMode.hourlySales) ...[
                      _LegendDot(
                        color: colors.emerald.primary,
                        label: 'المبيعات بالساعة (ج.م)',
                      ),
                      const Spacer(),
                      if (hovered != null &&
                          hovered >= 0 &&
                          hovered < hourly.length)
                        Text(
                          '${hourly[hovered].label}: ${DashboardFormatters.formatEgp(hourly[hovered].salesEgp)} (${hourly[hovered].invoiceCount} فاتورة)',
                          style: context.tabularStyle(
                            textTheme.labelSmall?.copyWith(
                              color: colors.emerald.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ] else ...[
                      _LegendDot(
                        color: colors.emerald.primary,
                        label: 'المبيعات',
                      ),
                      const SizedBox(width: 14),
                      _LegendDot(
                        color: colors.blue.primary,
                        label: 'المشتريات',
                      ),
                      const Spacer(),
                      if (hovered != null &&
                          hovered >= 0 &&
                          hovered < comparison.length)
                        Text(
                          '${comparison[hovered].label}: بيع ${DashboardFormatters.formatCompact(comparison[hovered].salesEgp)} • شراء ${DashboardFormatters.formatCompact(comparison[hovered].purchasesEgp)}',
                          style: context.tabularStyle(
                            textTheme.labelSmall?.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 210,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return MouseRegion(
                  onExit: (_) => _hoveredIndex.value = null,
                  onHover: (event) {
                    if (count == 0 || constraints.maxWidth <= 0) return;
                    const leftPad = 48.0;
                    const rightPad = 8.0;
                    final plotW = math.max(
                      1.0,
                      constraints.maxWidth - leftPad - rightPad,
                    );
                    final dx =
                        (event.localPosition.dx - leftPad).clamp(0.0, plotW - 1);
                    final idx =
                        ((dx / plotW) * count).floor().clamp(0, count - 1);
                    if (_hoveredIndex.value != idx) {
                      _hoveredIndex.value = idx;
                    }
                  },
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<int?>(
                      valueListenable: _hoveredIndex,
                      builder: (context, hovered, _) {
                        return CustomPaint(
                          size: Size(constraints.maxWidth, 210),
                          painter: _BarChartPainter(
                            chartMode: widget.chartMode,
                            hourly: hourly,
                            comparison: comparison,
                            hoveredIndex: hovered,
                            colors: colors,
                            axisTextStyle: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: colors.textMuted,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({
    required this.chartMode,
    required this.hourly,
    required this.comparison,
    required this.hoveredIndex,
    required this.colors,
    required this.axisTextStyle,
  });

  final DashboardChartMode chartMode;
  final List<HourlySalePoint> hourly;
  final List<ComparisonPoint> comparison;
  final int? hoveredIndex;
  final WatadColors colors;
  final TextStyle axisTextStyle;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 48.0;
    const rightPad = 8.0;
    const topPad = 8.0;
    const bottomPad = 24.0;

    final plotW = math.max(1.0, size.width - leftPad - rightPad);
    final plotH = math.max(1.0, size.height - topPad - bottomPad);

    double maxVal = 1.0;
    if (chartMode == DashboardChartMode.hourlySales) {
      for (final p in hourly) {
        if (p.salesEgp > maxVal) maxVal = p.salesEgp;
      }
    } else {
      for (final p in comparison) {
        if (p.salesEgp > maxVal) maxVal = p.salesEgp;
        if (p.purchasesEgp > maxVal) maxVal = p.purchasesEgp;
      }
    }
    maxVal *= 1.12;

    final gridPaint = Paint()
      ..color = colors.border
      ..strokeWidth = 1;

    // 4 horizontal gridlines + Y-axis labels
    const steps = 4;
    for (var i = 0; i <= steps; i++) {
      final y = topPad + plotH - (plotH * i / steps);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + plotW, y),
        gridPaint,
      );
      final val = maxVal * i / steps;
      _drawText(
        canvas,
        DashboardFormatters.formatCompact(val),
        Offset(0, y - 7),
        leftPad - 6,
        TextAlign.end,
      );
    }

    final count = chartMode == DashboardChartMode.hourlySales
        ? hourly.length
        : comparison.length;
    if (count == 0) return;

    final slotW = plotW / count;

    for (var i = 0; i < count; i++) {
      final slotLeft = leftPad + i * slotW;
      final isHovered = hoveredIndex == i;

      if (isHovered) {
        canvas.drawRect(
          Rect.fromLTWH(slotLeft, topPad, slotW, plotH),
          Paint()..color = colors.surfaceHover.withAlpha(140),
        );
      }

      if (chartMode == DashboardChartMode.hourlySales) {
        final p = hourly[i];
        final barW = math.min(26.0, slotW * 0.54);
        final barH = (p.salesEgp / maxVal) * plotH;
        final barLeft = slotLeft + (slotW - barW) / 2;
        final barTop = topPad + plotH - barH;

        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(barLeft, barTop, barW, barH),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          Paint()
            ..color = isHovered
                ? colors.emerald.primary
                : colors.emerald.primary.withAlpha(200),
        );
        _drawText(
          canvas,
          p.label,
          Offset(slotLeft, topPad + plotH + 6),
          slotW,
          TextAlign.center,
        );
      } else {
        final p = comparison[i];
        final barW = math.min(16.0, slotW * 0.3);
        const gap = 3.0;
        final groupW = barW * 2 + gap;
        final groupLeft = slotLeft + (slotW - groupW) / 2;

        final salesH = (p.salesEgp / maxVal) * plotH;
        final purchH = (p.purchasesEgp / maxVal) * plotH;

        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(groupLeft, topPad + plotH - salesH, barW, salesH),
            topLeft: const Radius.circular(2),
            topRight: const Radius.circular(2),
          ),
          Paint()..color = colors.emerald.primary,
        );
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(
              groupLeft + barW + gap,
              topPad + plotH - purchH,
              barW,
              purchH,
            ),
            topLeft: const Radius.circular(2),
            topRight: const Radius.circular(2),
          ),
          Paint()..color = colors.blue.primary,
        );

        _drawText(
          canvas,
          p.label,
          Offset(slotLeft, topPad + plotH + 6),
          slotW,
          TextAlign.center,
        );
      }
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    double maxWidth,
    TextAlign align,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: axisTextStyle),
      textDirection: TextDirection.rtl,
      textAlign: align,
      maxLines: 1,
    )..layout(minWidth: maxWidth, maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.chartMode != chartMode ||
        oldDelegate.hourly != hourly ||
        oldDelegate.comparison != comparison ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.colors != colors;
  }
}

class _DonutStatsCard extends StatefulWidget {
  const _DonutStatsCard({
    required this.snapshot,
    required this.donutMode,
    required this.onDonutModeChanged,
  });

  final DashboardSnapshot snapshot;
  final DashboardDonutMode donutMode;
  final ValueChanged<DashboardDonutMode> onDonutModeChanged;

  @override
  State<_DonutStatsCard> createState() => _DonutStatsCardState();
}

class _DonutStatsCardState extends State<_DonutStatsCard> {
  int? _hoveredSlice;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final slices = widget.donutMode == DashboardDonutMode.paymentMethods
        ? widget.snapshot.paymentSlices
        : widget.snapshot.departmentSlices;

    final total = slices.fold<double>(0, (sum, s) => sum + s.amountEgp);
    final activeSlice = (_hoveredSlice != null &&
            _hoveredSlice! >= 0 &&
            _hoveredSlice! < slices.length)
        ? slices[_hoveredSlice!]
        : null;

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('توزيع الإيرادات', style: textTheme.titleSmall),
              _MiniSegmentedToggle<DashboardDonutMode>(
                values: DashboardDonutMode.values,
                selected: widget.donutMode,
                labelOf: (m) => m.labelAr,
                onChanged: (mode) {
                  setState(() => _hoveredSlice = null);
                  widget.onDonutModeChanged(mode);
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: SizedBox(
              width: 142,
              height: 142,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      size: const Size(142, 142),
                      painter: _DonutRingPainter(
                        slices: slices,
                        hoveredIndex: _hoveredSlice,
                        colors: colors,
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        activeSlice?.label ?? 'الإجمالي',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        DashboardFormatters.formatCompact(
                          activeSlice?.amountEgp ?? total,
                        ),
                        style: context.tabularStyle(
                          textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < slices.length; i++)
            MouseRegion(
              onEnter: (_) => setState(() => _hoveredSlice = i),
              onExit: (_) => setState(() => _hoveredSlice = null),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: _hoveredSlice == i
                      ? colors.surfaceHover
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: slices[i].tone.resolve(colors).primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        slices[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${slices[i].percentage.toStringAsFixed(0)}%',
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DonutRingPainter extends CustomPainter {
  _DonutRingPainter({
    required this.slices,
    required this.hoveredIndex,
    required this.colors,
  });

  final List<CategorySlice> slices;
  final int? hoveredIndex;
  final WatadColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 10;
    const strokeWidth = 18.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final total = slices.fold<double>(0, (s, e) => s + e.amountEgp);
    if (total <= 0) return;

    var startAngle = -math.pi / 2;
    const gapAngle = 0.03;

    for (var i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final sweep = (slice.amountEgp / total) * (2 * math.pi) - gapAngle;
      if (sweep <= 0) continue;

      final isHovered = hoveredIndex == i;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isHovered ? strokeWidth + 3 : strokeWidth
        ..strokeCap = StrokeCap.butt
        ..color = slice.tone.resolve(colors).primary;

      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep + gapAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutRingPainter oldDelegate) {
    return oldDelegate.slices != slices ||
        oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.colors != colors;
  }
}

class _MiniSegmentedToggle<T> extends StatelessWidget {
  const _MiniSegmentedToggle({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final val in values)
            InkWell(
              onTap: () => onChanged(val),
              borderRadius: BorderRadius.circular(spacing.borderRadius - 2),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: val == selected ? colors.surface : Colors.transparent,
                  border: val == selected
                      ? Border.all(color: colors.borderStrong, width: 1)
                      : null,
                  borderRadius: BorderRadius.circular(spacing.borderRadius - 2),
                ),
                child: Text(
                  labelOf(val),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        color: val == selected
                            ? colors.textPrimary
                            : colors.textMuted,
                        fontWeight:
                            val == selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: context.watadColors.textSecondary,
              ),
        ),
      ],
    );
  }
}
