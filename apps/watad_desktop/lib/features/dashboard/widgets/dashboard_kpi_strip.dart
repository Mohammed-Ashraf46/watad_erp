import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../models/dashboard_models.dart';

/// Responsive 5-card semantic KPI strip that adapts from 5 columns down to
/// narrow floating MDI widths (`>= 420px`) with zero overflow.
class DashboardKpiStrip extends StatelessWidget {
  const DashboardKpiStrip({
    super.key,
    required this.kpis,
  });

  final List<KpiMetric> kpis;

  @override
  Widget build(BuildContext context) {
    final spacing = context.watadSpacing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final columns = w >= 1150
            ? 5
            : w >= 820
                ? 3
                : w >= 520
                    ? 2
                    : 1;

        final gap = spacing.sm;
        final cardWidth = (w - (gap * (columns - 1))) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final metric in kpis)
              SizedBox(
                width: cardWidth,
                child: _SemanticKpiCard(metric: metric),
              ),
          ],
        );
      },
    );
  }
}

class _SemanticKpiCard extends StatelessWidget {
  const _SemanticKpiCard({required this.metric});

  final KpiMetric metric;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final palette = metric.tone.resolve(colors);
    final deltaPalette =
        metric.isPositiveDelta ? colors.emerald : colors.rose;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(spacing.borderRadius - 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(height: 3, color: palette.primary),
            Padding(
              padding: EdgeInsets.all(spacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: palette.tintBg,
                          border: Border.all(
                            color: palette.tintBorder,
                            width: 1,
                          ),
                          borderRadius:
                              BorderRadius.circular(spacing.borderRadius - 1),
                        ),
                        child: Icon(
                          metric.icon,
                          size: 14,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          metric.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: deltaPalette.tintBg,
                          border: Border.all(
                            color: deltaPalette.tintBorder,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              metric.isPositiveDelta
                                  ? Icons.arrow_upward
                                  : Icons.arrow_downward,
                              size: 10,
                              color: deltaPalette.primary,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              metric.deltaPercent,
                              style: context.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: deltaPalette.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: spacing.sm),
                  Text(
                    metric.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tabularStyle(
                      textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    metric.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tabularStyle(
                      textTheme.labelSmall?.copyWith(color: colors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
