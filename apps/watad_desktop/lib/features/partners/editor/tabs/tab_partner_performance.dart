import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../../models/partner_models.dart';
import '../partner_editor_draft.dart';

/// Tab 5: ملخص الأداء والتارجت (Visible ONLY when editing an existing partner).
class TabPartnerPerformance extends StatefulWidget {
  const TabPartnerPerformance({
    super.key,
    required this.controller,
  });

  final PartnerEditorController controller;

  @override
  State<TabPartnerPerformance> createState() => _TabPartnerPerformanceState();
}

class _TabPartnerPerformanceState extends State<TabPartnerPerformance> {
  late bool _viewAsSupplier;

  @override
  void initState() {
    super.initState();
    _viewAsSupplier = widget.controller.draft.isSupplier;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final d = widget.controller.draft;
    final perf = d.performance;

    final showSupplier = d.isDualRole ? _viewAsSupplier : d.isSupplier;

    final monthlyActual =
        showSupplier ? perf.monthlyPurchases : perf.monthlySales;
    final yearlyActual =
        showSupplier ? perf.yearlyPurchases : perf.yearlySales;
    final monthlyTarget = showSupplier
        ? d.rebateAgreement.monthlyTarget
        : perf.monthlyTargetSales;
    final yearlyTarget = showSupplier
        ? d.rebateAgreement.yearlyTarget
        : perf.yearlyTargetSales;
    final monthlyPct = showSupplier
        ? d.monthlyPurchaseTargetPercent
        : d.monthlySalesTargetPercent;
    final yearlyPct = showSupplier
        ? d.yearlyPurchaseTargetPercent
        : d.yearlySalesTargetPercent;

    final lastTxStr = perf.lastTransactionDate != null
        ? '${perf.lastTransactionDate!.year}-${perf.lastTransactionDate!.month.toString().padLeft(2, '0')}-${perf.lastTransactionDate!.day.toString().padLeft(2, '0')}'
        : 'لا توجد حركات';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (d.isDualRole) ...[
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: colors.panel,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SegBtn(
                      label: 'أداء المشتريات كمورد',
                      selected: _viewAsSupplier,
                      onTap: () => setState(() => _viewAsSupplier = true),
                    ),
                  ),
                  Expanded(
                    child: _SegBtn(
                      label: 'أداء المبيعات كعميل',
                      selected: !_viewAsSupplier,
                      onTap: () => setState(() => _viewAsSupplier = false),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          const WatadFormSection(title: 'ملخص الأداء الشهري والسنوي'),
          const SizedBox(height: 14),

          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 600;
              final cardW = isNarrow
                  ? (constraints.maxWidth - 10) / 2
                  : (constraints.maxWidth - 30) / 4;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _PerfKpi(
                    width: cardW,
                    label: showSupplier
                        ? 'مشتريات الشهر الحالي'
                        : 'مبيعات الشهر الحالي',
                    value: '${WatadPartner.formatNumber(monthlyActual)} ج.م',
                    sub: '${perf.monthlyOrdersCount} فاتورة',
                    palette: colors.blue,
                  ),
                  _PerfKpi(
                    width: cardW,
                    label: showSupplier
                        ? 'مشتريات السنة الحالية'
                        : 'مبيعات السنة الحالية',
                    value: '${WatadPartner.formatNumber(yearlyActual)} ج.م',
                    sub: '${perf.yearlyOrdersCount} فاتورة',
                    palette: colors.emerald,
                  ),
                  if (showSupplier) ...[
                    _PerfKpi(
                      width: cardW,
                      label: 'إجمالي الخصومات المكتسبة',
                      value:
                          '${WatadPartner.formatNumber(perf.totalDiscountsEarned)} ج.م',
                      sub: 'خصومات فواتير + تعجيل',
                      palette: colors.teal,
                    ),
                    _PerfKpi(
                      width: cardW,
                      label: 'البونص المتوقع بنهاية السنة',
                      value:
                          '${WatadPartner.formatNumber(d.estimatedYearlyBonusAmount)} ج.م',
                      sub:
                          'نسبة ${d.rebateAgreement.targetBonusPercent.toStringAsFixed(1)}%',
                      palette: colors.indigo,
                    ),
                  ] else ...[
                    _PerfKpi(
                      width: cardW,
                      label: 'استهلاك حد الائتمان',
                      value: '${d.creditUsagePercent.toStringAsFixed(1)}%',
                      sub: d.allowCredit
                          ? 'الحد ${WatadPartner.formatNumber(d.creditLimit, decimals: 0)} ج.م'
                          : 'نقدي فقط',
                      palette:
                          d.isOverCreditLimit ? colors.rose : colors.amber,
                    ),
                    _PerfKpi(
                      width: cardW,
                      label: 'تاريخ آخر حركة',
                      value: lastTxStr,
                      sub: 'حساب ${d.isActive ? 'نشط' : 'موقوف'}',
                      palette: colors.indigo,
                    ),
                  ],
                ],
              );
            },
          ),

          if (monthlyTarget > 0 || yearlyTarget > 0) ...[
            const SizedBox(height: 22),
            const WatadFormSection(title: 'متابعة تحقيق التارجت'),
            const SizedBox(height: 14),
            if (monthlyTarget > 0) ...[
              _TargetTrackerCard(
                title: 'التارجت الشهري',
                actual: monthlyActual,
                target: monthlyTarget,
                percent: monthlyPct,
              ),
              const SizedBox(height: 12),
            ],
            if (yearlyTarget > 0)
              _TargetTrackerCard(
                title: 'التارجت السنوي',
                actual: yearlyActual,
                target: yearlyTarget,
                percent: yearlyPct,
              ),
          ],

          const SizedBox(height: 22),
          const WatadFormSection(title: 'ملخص الشروط والخصومات النشطة'),
          const SizedBox(height: 12),

          Container(
            padding: EdgeInsets.all(spacing.md),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border, width: 1),
              borderRadius: BorderRadius.circular(spacing.borderRadius),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (showSupplier) ...[
                  _TermPill(
                    label:
                        'خصم فاتورة: ${d.rebateAgreement.invoiceDiscountPercent.toStringAsFixed(1)}%',
                    palette: colors.blue,
                  ),
                  _TermPill(
                    label:
                        'تعجيل سداد: ${d.rebateAgreement.earlyPaymentDiscountPercent.toStringAsFixed(1)}%',
                    palette: colors.teal,
                  ),
                  _TermPill(
                    label:
                        'بونص تارجت: ${d.rebateAgreement.targetBonusPercent.toStringAsFixed(1)}%',
                    palette: colors.emerald,
                  ),
                  _TermPill(
                    label: 'السداد: ${d.paymentPolicy.labelAr}',
                    palette: colors.indigo,
                  ),
                ] else ...[
                  _TermPill(
                    label: 'شريحة التسعير: ${d.priceTier.labelAr}',
                    palette: colors.blue,
                  ),
                  _TermPill(
                    label:
                        'خصم ثابت: ${d.fixedDiscountPercent.toStringAsFixed(1)}%',
                    palette: colors.emerald,
                  ),
                  _TermPill(
                    label: d.allowCredit ? 'الآجل مفعّل' : 'نقدي فقط',
                    palette: d.allowCredit ? colors.amber : colors.teal,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SegBtn extends StatelessWidget {
  const _SegBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(3),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? colors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? colors.indigo.primary : colors.textSecondary,
              ),
        ),
      ),
    );
  }
}

class _PerfKpi extends StatelessWidget {
  const _PerfKpi({
    required this.width,
    required this.label,
    required this.value,
    required this.sub,
    required this.palette,
  });

  final double width;
  final String label;
  final String value;
  final String sub;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.tabularStyle(
              textTheme.titleMedium?.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            sub,
            style: context.tabularStyle(
              textTheme.labelSmall?.copyWith(color: colors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetTrackerCard extends StatelessWidget {
  const _TargetTrackerCard({
    required this.title,
    required this.actual,
    required this.target,
    required this.percent,
  });

  final String title;
  final double actual;
  final double target;
  final double percent;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final achieved = percent >= 100;
    final remaining = (target - actual).clamp(0.0, double.infinity);
    final palette = achieved
        ? colors.emerald
        : (percent >= 80 ? colors.blue : colors.amber);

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
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title, style: textTheme.titleSmall),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (achieved)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.emerald.tintBg,
                        border: Border.all(
                          color: colors.emerald.tintBorder,
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'تم تحقيق التارجت',
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.emerald.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    Text(
                      'متبقي: ${WatadPartner.formatNumber(remaining, decimals: 0)} ج.م',
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(color: colors.textMuted),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Text(
                    '${percent.toStringAsFixed(1)}%',
                    style: context.tabularStyle(
                      textTheme.titleSmall?.copyWith(
                        color: palette.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (percent / 100).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: colors.panel,
              valueColor: AlwaysStoppedAnimation<Color>(palette.primary),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'المحقق: ${WatadPartner.formatNumber(actual)} ج.م من أصل ${WatadPartner.formatNumber(target)} ج.م',
            style: context.tabularStyle(
              textTheme.labelSmall?.copyWith(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _TermPill extends StatelessWidget {
  const _TermPill({
    required this.label,
    required this.palette,
  });

  final String label;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: context.tabularStyle(
          Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}
