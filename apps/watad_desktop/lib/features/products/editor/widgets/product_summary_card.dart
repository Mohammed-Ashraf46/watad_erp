import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../../../master_data/models/master_data_models.dart';
import '../product_editor_draft.dart';

/// Live 28% Sticky Summary Side Card (or compact collapsible strip on narrow
/// MDI windows) updating in real time as the user edits [ProductEditorController].
class ProductSummaryCard extends StatelessWidget {
  const ProductSummaryCard({
    super.key,
    required this.controller,
    required this.categories,
    this.compact = false,
  });

  final ProductEditorController controller;
  final List<WatadCategoryNode> categories;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final p = controller.draft;

    final cat = categories.cast<WatadCategoryNode?>().firstWhere(
          (c) => c?.id == p.categoryId,
          orElse: () => null,
        );
    final base = p.baseUnit;
    final effectivePrice = p.effectiveSalePrice(base);
    final activeCost = math.max(p.averageCost, p.lastNetCost);
    final profit = effectivePrice - activeCost;
    final margin = p.profitMarginPercent(base);
    final isBelowCost = p.isBelowCost(base) && !p.isPromoActive(base);
    final health = p.stockHealthStatus;
    final healthPal = health.colorKey.resolve(colors);
    final typePal = p.type.colorKey.resolve(colors);

    final primaryBarcode = base.barcodes.isNotEmpty
        ? base.barcodes.firstWhere((b) => b.isPrimary, orElse: () => base.barcodes.first).barcode
        : 'بدون باركود';

    final validationErrors = controller.validate();
    final allErrs = [
      for (final list in validationErrors.values) ...list,
    ];

    if (compact) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.border, width: 1),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Badge(p.itemCode.isEmpty ? '---' : p.itemCode, colors.blue, tabular: true),
                const SizedBox(width: 8),
                Text(
                  p.nameAr.isEmpty ? 'صنف بدون اسم' : p.nameAr,
                  style: textTheme.titleSmall,
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'السعر: ${effectivePrice.toStringAsFixed(2)} ج.م',
                  style: context.tabularStyle(textTheme.labelMedium),
                ),
                const SizedBox(width: 10),
                _Badge(
                  'هامش ${margin.toStringAsFixed(1)}%',
                  isBelowCost ? colors.rose : colors.emerald,
                  tabular: true,
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: typePal.tintBg,
                    border: Border.all(color: typePal.tintBorder, width: 1),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                  ),
                  child: Icon(
                    Icons.inventory_2_outlined,
                    size: 20,
                    color: typePal.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.nameAr.trim().isEmpty ? 'صنف جديد' : p.nameAr,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          _Badge(p.itemCode.isEmpty ? '---' : p.itemCode, colors.blue, tabular: true),
                          _Badge(p.type.labelAr, typePal),
                          if (cat != null)
                            _Badge(
                              cat.sectorNature.labelAr,
                              cat.sectorNature.colorKey.resolve(colors),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(height: 1, thickness: 1, color: colors.border),
            const SizedBox(height: 14),
            // Barcodes summary
            _SummaryRow(
              label: 'الباركود الأساسي',
              value: primaryBarcode,
              colors: colors,
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'الوحدات / النكهات',
              value: '${p.units.length} وحدة • ${p.totalBarcodesCount} باركود',
              colors: colors,
            ),
            const SizedBox(height: 14),
            Divider(height: 1, thickness: 1, color: colors.border),
            const SizedBox(height: 14),
            // Financial Snapshot
            Text(
              'الملخص المالي (الوحدة الأساسية)',
              style: textTheme.labelSmall?.copyWith(
                color: colors.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'سعر البيع الفعلي',
              value: '${effectivePrice.toStringAsFixed(2)} ج.م',
              colors: colors,
            ),
            const SizedBox(height: 6),
            _SummaryRow(
              label: 'أساس التكلفة',
              value: '${activeCost.toStringAsFixed(2)} ج.م',
              colors: colors,
            ),
            const SizedBox(height: 6),
            _SummaryRow(
              label: 'الربح التقديري',
              value: '${profit.toStringAsFixed(2)} ج.م',
              colors: colors,
              valueColor:
                  isBelowCost ? colors.rose.primary : colors.emerald.primary,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'نسبة الهامش',
                  style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
                const Spacer(),
                _Badge(
                  '${margin.toStringAsFixed(1)}%',
                  isBelowCost ? colors.rose : colors.emerald,
                  tabular: true,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(height: 1, thickness: 1, color: colors.border),
            const SizedBox(height: 14),
            // Stock Health
            Row(
              children: [
                Text(
                  'إجمالي المخزون',
                  style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
                const Spacer(),
                Text(
                  p.totalStock % 1 == 0
                      ? p.totalStock.toStringAsFixed(0)
                      : p.totalStock.toStringAsFixed(2),
                  style: context.tabularStyle(textTheme.bodySmall),
                ),
                const SizedBox(width: 6),
                _Badge(health.labelAr, healthPal),
              ],
            ),
            if (allErrs.isNotEmpty || isBelowCost) ...[
              const SizedBox(height: 14),
              Divider(height: 1, thickness: 1, color: colors.border),
              const SizedBox(height: 12),
              Text(
                'قائمة التحقق والتنبيهات',
                style: textTheme.labelSmall?.copyWith(
                  color: colors.rose.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              for (final err in allErrs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 13,
                        color: colors.rose.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          err,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.rose.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (isBelowCost)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_outlined,
                      size: 13,
                      color: colors.amber.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'سعر البيع أقل من التكلفة النشطة.',
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.amber.primary,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    required this.colors,
    this.valueColor,
  });

  final String label;
  final String value;
  final WatadColors colors;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: colors.textMuted),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.tabularStyle(
              Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: valueColor ?? colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, this.palette, {this.tabular = false});

  final String label;
  final WatadSemanticPalette palette;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: 10,
          color: palette.primary,
          fontWeight: FontWeight.w700,
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: tabular ? context.tabularStyle(style) : style,
      ),
    );
  }
}
