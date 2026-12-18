import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../models/dashboard_models.dart';

/// Top action & filter bar for the operations dashboard.
class DashboardActionBar extends StatelessWidget {
  const DashboardActionBar({
    super.key,
    required this.selectedRange,
    required this.onSelectRange,
    required this.onOpenCashier,
    required this.onOpenPurchase,
    required this.onOpenNewProduct,
    required this.onCustomizeLayout,
    this.activeShiftCode,
    this.activeShiftSalesText,
  });

  final DashboardRange selectedRange;
  final ValueChanged<DashboardRange> onSelectRange;
  final VoidCallback onOpenCashier;
  final VoidCallback onOpenPurchase;
  final VoidCallback onOpenNewProduct;
  final VoidCallback onCustomizeLayout;
  final String? activeShiftCode;
  final String? activeShiftSalesText;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return Container(
      padding: EdgeInsets.all(spacing.sm),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 860;
          final filterCluster = Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _RangeSegmentedControl(
                selectedRange: selectedRange,
                onSelectRange: onSelectRange,
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                child: _ServerStatusBadge(
                  colors: colors,
                  spacing: spacing,
                  activeShiftCode: activeShiftCode,
                  activeShiftSalesText: activeShiftSalesText,
                  onTap: onOpenCashier,
                ),
              ),
            ],
          );

          final actionsCluster = Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _SemanticActionButton(
                label: 'فتح الكاشير',
                icon: Icons.point_of_sale_outlined,
                palette: colors.emerald,
                filled: true,
                onTap: onOpenCashier,
              ),
              _SemanticActionButton(
                label: 'فاتورة شراء',
                icon: Icons.shopping_cart_outlined,
                palette: colors.blue,
                onTap: onOpenPurchase,
              ),
              _SemanticActionButton(
                label: 'إضافة صنف',
                icon: Icons.add_box_outlined,
                palette: colors.indigo,
                onTap: onOpenNewProduct,
              ),
              _OutlineActionButton(
                label: 'تخصيص اللوحة',
                icon: Icons.tune_outlined,
                onTap: onCustomizeLayout,
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                filterCluster,
                const SizedBox(height: 8),
                actionsCluster,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: filterCluster),
              const SizedBox(width: 12),
              actionsCluster,
            ],
          );
        },
      ),
    );
  }
}

class _RangeSegmentedControl extends StatelessWidget {
  const _RangeSegmentedControl({
    required this.selectedRange,
    required this.onSelectRange,
  });

  final DashboardRange selectedRange;
  final ValueChanged<DashboardRange> onSelectRange;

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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final range in DashboardRange.values)
            InkWell(
              onTap: () => onSelectRange(range),
              borderRadius: BorderRadius.circular(spacing.borderRadius - 1),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: selectedRange == range
                      ? colors.accent
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(spacing.borderRadius - 1),
                ),
                child: Text(
                  range.labelAr,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: selectedRange == range
                            ? colors.onAccent
                            : colors.textSecondary,
                        fontWeight: selectedRange == range
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ServerStatusBadge extends StatelessWidget {
  const _ServerStatusBadge({
    required this.colors,
    required this.spacing,
    this.activeShiftCode,
    this.activeShiftSalesText,
    this.onTap,
  });

  final WatadColors colors;
  final WatadSpacing spacing;
  final String? activeShiftCode;
  final String? activeShiftSalesText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasActiveShift = activeShiftCode != null;
    final pal = hasActiveShift ? colors.emerald : colors.amber;
    final label = hasActiveShift
        ? 'وردية $activeShiftCode نشطة${activeShiftSalesText != null ? " • $activeShiftSalesText" : ""}'
        : 'لا توجد وردية مفتوحة • اضغط لفتح الكاشير';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: pal.tintBg,
          border: Border.all(color: pal.tintBorder, width: 1),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: pal.primary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: pal.primary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SemanticActionButton extends StatelessWidget {
  const _SemanticActionButton({
    required this.label,
    required this.icon,
    required this.palette,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final IconData icon;
  final WatadSemanticPalette palette;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: filled ? palette.primary : palette.tintBg,
          border: Border.all(
            color: filled ? palette.primary : palette.tintBorder,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: filled ? colors.onAccent : palette.primary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: filled ? colors.onAccent : palette.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OutlineActionButton extends StatelessWidget {
  const _OutlineActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: colors.panel,
          border: Border.all(color: colors.borderStrong, width: 1),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: colors.textSecondary),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
