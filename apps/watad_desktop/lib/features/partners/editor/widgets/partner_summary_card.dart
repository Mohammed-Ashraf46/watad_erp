import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../../models/partner_models.dart';
import '../partner_editor_draft.dart';

/// Live Summary Side Card (28% column on wide screens >= 1080px).
class PartnerSummaryCard extends StatelessWidget {
  const PartnerSummaryCard({
    super.key,
    required this.controller,
  });

  final PartnerEditorController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final d = controller.draft;
    final supGroup = controller.groupById(d.supplierGroupId);
    final cusGroup = controller.groupById(d.customerGroupId);
    final dupPhoneName = controller.duplicatePhonePartnerName;
    final errors = controller.validate();

    final rolePalette = switch (d.role) {
      PartnerRole.supplier => colors.indigo,
      PartnerRole.customer => colors.blue,
      PartnerRole.both => colors.teal,
    };

    return Container(
      color: colors.panel,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Identity Card
            Container(
              padding: EdgeInsets.all(spacing.md),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _SummaryBadge(
                        label: d.code.isEmpty ? '---' : d.code,
                        palette: colors.blue,
                        tabular: true,
                      ),
                      _SummaryBadge(
                        label: d.role.labelAr,
                        palette: rolePalette,
                      ),
                      if (!d.isActive)
                        _SummaryBadge(
                          label: 'موقوف',
                          palette: colors.rose,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    d.nameAr.trim().isEmpty
                        ? 'شريك تجاري جديد'
                        : d.nameAr,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (d.tradeName.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      d.tradeName,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                  if (d.extraDescription.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      d.extraDescription,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                  if ((d.isSupplier && supGroup != null) ||
                      (d.isCustomer && cusGroup != null)) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (d.isSupplier && supGroup != null)
                          _SummaryBadge(
                            label:
                                'مجموعة الموردين: ${supGroup.code} ${supGroup.nameAr}',
                            palette: colors.indigo,
                          ),
                        if (d.isCustomer && cusGroup != null)
                          _SummaryBadge(
                            label:
                                'مجموعة العملاء: ${cusGroup.code} ${cusGroup.nameAr}',
                            palette: colors.emerald,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Key Terms Snapshot
            if (d.isSupplier) ...[
              Container(
                padding: EdgeInsets.all(spacing.md),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.border, width: 1),
                  borderRadius: BorderRadius.circular(spacing.borderRadius),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('ملخص شروط التوريد', style: textTheme.titleSmall),
                    const SizedBox(height: 8),
                    _KeyValueLine(
                      label: 'سياسة السداد',
                      value: d.paymentPolicy == PaymentPolicy.credit
                          ? '${d.paymentPolicy.labelAr} (${d.paymentDays} يوم)'
                          : d.paymentPolicy.labelAr,
                    ),
                    const SizedBox(height: 4),
                    _KeyValueLine(
                      label: 'خصم الفاتورة الثابت',
                      value:
                          '${d.rebateAgreement.invoiceDiscountPercent.toStringAsFixed(1)}%',
                      tabular: true,
                    ),
                    if (d.rebateAgreement.yearlyTarget > 0) ...[
                      const SizedBox(height: 8),
                      _MiniProgress(
                        label: 'تحقيق التارجت السنوي',
                        percent: d.yearlyPurchaseTargetPercent,
                        palette: d.yearlyPurchaseTargetPercent >= 100
                            ? colors.emerald
                            : colors.blue,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            if (d.isCustomer) ...[
              Container(
                padding: EdgeInsets.all(spacing.md),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.border, width: 1),
                  borderRadius: BorderRadius.circular(spacing.borderRadius),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('ملخص شروط العميل', style: textTheme.titleSmall),
                    const SizedBox(height: 8),
                    _KeyValueLine(
                      label: 'شريحة التسعير',
                      value: d.priceTier.labelAr,
                    ),
                    const SizedBox(height: 4),
                    _KeyValueLine(
                      label: 'الخصم الثابت',
                      value: '${d.fixedDiscountPercent.toStringAsFixed(1)}%',
                      tabular: true,
                    ),
                    if (d.allowCredit && d.creditLimit > 0) ...[
                      const SizedBox(height: 8),
                      _MiniProgress(
                        label: 'استهلاك حد الائتمان',
                        percent: d.creditUsagePercent,
                        palette: d.isOverCreditLimit
                            ? colors.rose
                            : colors.amber,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            // Balances Card
            Container(
              padding: EdgeInsets.all(spacing.md),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('الأرصدة الحالية', style: textTheme.titleSmall),
                  const SizedBox(height: 8),
                  if (d.isSupplier)
                    _KeyValueLine(
                      label: 'مستحق للمورد (دائن)',
                      value:
                          '${WatadPartner.formatNumber(d.payableBalance)} ج.م',
                      tabular: true,
                      valueColor: colors.indigo.primary,
                    ),
                  if (d.isSupplier && d.isCustomer) const SizedBox(height: 6),
                  if (d.isCustomer)
                    _KeyValueLine(
                      label: 'مستحق على العميل (مدين)',
                      value:
                          '${WatadPartner.formatNumber(d.receivableBalance)} ج.م',
                      tabular: true,
                      valueColor: d.isOverCreditLimit
                          ? colors.rose.primary
                          : colors.amber.primary,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Live Validation Checklist
            Container(
              padding: EdgeInsets.all(spacing.md),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('قائمة التحقق السريع', style: textTheme.titleSmall),
                  const SizedBox(height: 8),
                  _CheckItem(
                    ok: d.nameAr.trim().isNotEmpty,
                    label: d.nameAr.trim().isNotEmpty
                        ? 'الاسم الكامل مكتمل'
                        : 'الاسم الكامل / اسم الشركة مطلوب',
                  ),
                  const SizedBox(height: 6),
                  _CheckItem(
                    ok: !errors.containsKey(PartnerEditorTab.identity) ||
                        d.code.trim().isNotEmpty,
                    label: RegExp(r'^\d+$').hasMatch(d.code.trim())
                        ? 'الكود الرقمي صالح (${d.code})'
                        : 'الكود الرقمي يجب أن يكون أرقاماً فقط',
                  ),
                  if (dupPhoneName != null) ...[
                    const SizedBox(height: 6),
                    _CheckItem(
                      ok: false,
                      isWarning: true,
                      label: 'رقم الموبايل مسجل مسبقاً لدى: $dupPhoneName',
                    ),
                  ],
                  if (d.isCustomer && d.allowCredit && d.creditLimit <= 0) ...[
                    const SizedBox(height: 6),
                    const _CheckItem(
                      ok: false,
                      isWarning: true,
                      label: 'البيع الآجل مفعّل وحد الائتمان يساوي 0',
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact collapsible summary strip for narrow / floating MDI (< 1080px).
class PartnerCompactSummaryStrip extends StatefulWidget {
  const PartnerCompactSummaryStrip({
    super.key,
    required this.controller,
  });

  final PartnerEditorController controller;

  @override
  State<PartnerCompactSummaryStrip> createState() =>
      _PartnerCompactSummaryStripState();
}

class _PartnerCompactSummaryStripState
    extends State<PartnerCompactSummaryStrip> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final d = widget.controller.draft;

    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(bottom: BorderSide(color: colors.border, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'ملخص الشريك',
                          style: textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (d.isSupplier)
                          Text(
                            'دائن: ${WatadPartner.formatNumber(d.payableBalance)} ج.م',
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: colors.indigo.primary,
                              ),
                            ),
                          ),
                        if (d.isCustomer)
                          Text(
                            'مدين: ${WatadPartner.formatNumber(d.receivableBalance)} ج.م',
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: colors.amber.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: PartnerSummaryCard(controller: widget.controller),
            ),
        ],
      ),
    );
  }
}

class _SummaryBadge extends StatelessWidget {
  const _SummaryBadge({
    required this.label,
    required this.palette,
    this.tabular = false,
  });

  final String label;
  final WatadSemanticPalette palette;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: palette.primary,
          fontWeight: FontWeight.w600,
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label, style: tabular ? context.tabularStyle(style) : style),
    );
  }
}

class _KeyValueLine extends StatelessWidget {
  const _KeyValueLine({
    required this.label,
    required this.value,
    this.tabular = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool tabular;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final vStyle = textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: valueColor ?? colors.textPrimary,
    );

    return Wrap(
      spacing: 8,
      runSpacing: 2,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
        ),
        Text(value, style: tabular ? context.tabularStyle(vStyle) : vStyle),
      ],
    );
  }
}

class _MiniProgress extends StatelessWidget {
  const _MiniProgress({
    required this.label,
    required this.percent,
    required this.palette,
  });

  final String label;
  final double percent;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
              ),
            ),
            Text(
              '${percent.toStringAsFixed(1)}%',
              style: context.tabularStyle(
                textTheme.labelSmall?.copyWith(
                  color: palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: (percent / 100).clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: colors.panel,
            valueColor: AlwaysStoppedAnimation<Color>(palette.primary),
          ),
        ),
      ],
    );
  }
}

class _CheckItem extends StatelessWidget {
  const _CheckItem({
    required this.ok,
    required this.label,
    this.isWarning = false,
  });

  final bool ok;
  final String label;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final palette = ok
        ? colors.emerald
        : (isWarning ? colors.amber : colors.rose);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          ok
              ? Icons.check_circle_outline
              : (isWarning
                  ? Icons.warning_amber_outlined
                  : Icons.error_outline),
          size: 14,
          color: palette.primary,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.primary,
                ),
          ),
        ),
      ],
    );
  }
}
