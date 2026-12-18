import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../master_data/providers/units_provider.dart';
import '../../models/product_models.dart';
import '../product_editor_draft.dart';

/// Tab 3: التكاليف الأربعة والتسعير والعروض
class TabPricingCosts extends ConsumerStatefulWidget {
  const TabPricingCosts({
    super.key,
    required this.controller,
  });

  final ProductEditorController controller;

  @override
  ConsumerState<TabPricingCosts> createState() => _TabPricingCostsState();
}

class _TabPricingCostsState extends ConsumerState<TabPricingCosts> {
  late final TextEditingController _openingCostCtrl;
  late final TextEditingController _standardCostCtrl;

  @override
  void initState() {
    super.initState();
    final d = widget.controller.draft;
    _openingCostCtrl = TextEditingController(
      text: d.averageCost > 0 ? d.averageCost.toStringAsFixed(2) : '',
    );
    _standardCostCtrl = TextEditingController(
      text: d.standardCost > 0 ? d.standardCost.toStringAsFixed(2) : '',
    );
  }

  @override
  void dispose() {
    _openingCostCtrl.dispose();
    _standardCostCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final units = ref.watch(unitsProvider);
    final draft = widget.controller.draft;

    String unitNameOf(String unitId) {
      return units
          .firstWhere((u) => u.id == unitId, orElse: () => units.first)
          .nameAr;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'مؤشرات التكلفة الأربعة (للوحدة الأساسية)'),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 700 ? 4 : 2;
              const gap = 12.0;
              final itemW = (constraints.maxWidth - gap * (cols - 1)) / cols;

              return Wrap(
                spacing: gap,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: itemW,
                    child: WatadTextField(
                      controller: _openingCostCtrl,
                      label: widget.controller.isNewMode
                          ? 'التكلفة الافتتاحية (AVCO)'
                          : 'متوسط التكلفة (AVCO)',
                      hintText: '0.00',
                      readOnly: !widget.controller.isNewMode,
                      keyboardType: TextInputType.number,
                      textStyle: context.tabularStyle(
                        Theme.of(context).textTheme.bodySmall,
                      ),
                      onChanged: (v) {
                        final parsed = double.tryParse(v.trim()) ?? 0;
                        widget.controller.setOpeningCost(parsed);
                      },
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: _ReadOnlyCostCard(
                      label: 'آخر تكلفة صافية',
                      value: draft.lastNetCost,
                      palette: colors.blue,
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: _ReadOnlyCostCard(
                      label: 'تكلفة آخر طلبية',
                      value: draft.lastOrderCost,
                      palette: colors.indigo,
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: WatadTextField(
                      controller: _standardCostCtrl,
                      label: 'التكلفة القياسية (مرجعية)',
                      hintText: '0.00',
                      keyboardType: TextInputType.number,
                      textStyle: context.tabularStyle(
                        Theme.of(context).textTheme.bodySmall,
                      ),
                      onChanged: (v) {
                        final parsed = double.tryParse(v.trim()) ?? 0;
                        widget.controller.setStandardCost(parsed);
                      },
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          const WatadFormSection(title: 'تسعير الوحدات وحاسبة الهامش الثنائية'),
          const SizedBox(height: 16),
          for (final u in draft.units) ...[
            _UnitPricingCard(
              controller: widget.controller,
              unitConfig: u,
              unitName: unitNameOf(u.unitId),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _ReadOnlyCostCard extends StatelessWidget {
  const _ReadOnlyCostCard({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final double value;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return WatadLabeledField(
      label: label,
      child: Container(
        height: spacing.controlHeight + 4,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: AlignmentDirectional.centerStart,
        decoration: BoxDecoration(
          color: colors.panel,
          border: Border.all(color: palette.tintBorder, width: 1),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Text(
          '${value.toStringAsFixed(2)} ج.م',
          style: context.tabularStyle(
            Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ),
    );
  }
}

class _UnitPricingCard extends StatefulWidget {
  const _UnitPricingCard({
    required this.controller,
    required this.unitConfig,
    required this.unitName,
  });

  final ProductEditorController controller;
  final ProductUnitConfig unitConfig;
  final String unitName;

  @override
  State<_UnitPricingCard> createState() => _UnitPricingCardState();
}

class _UnitPricingCardState extends State<_UnitPricingCard> {
  late final TextEditingController _saleCtrl;
  late final TextEditingController _wholesaleCtrl;
  late final TextEditingController _marginCtrl;
  late final TextEditingController _promoCtrl;
  bool _promoEnabled = false;

  @override
  void initState() {
    super.initState();
    final u = widget.unitConfig;
    _saleCtrl = TextEditingController(
      text: u.salePrice > 0 ? u.salePrice.toStringAsFixed(2) : '',
    );
    _wholesaleCtrl = TextEditingController(
      text: u.wholesalePrice != null ? u.wholesalePrice!.toStringAsFixed(2) : '',
    );
    final m = widget.controller.draft.profitMarginPercent(u);
    _marginCtrl = TextEditingController(
      text: u.salePrice > 0 ? m.toStringAsFixed(1) : '',
    );
    _promoEnabled = u.promoPrice != null;
    _promoCtrl = TextEditingController(
      text: u.promoPrice != null ? u.promoPrice!.toStringAsFixed(2) : '',
    );
  }

  @override
  void dispose() {
    _saleCtrl.dispose();
    _wholesaleCtrl.dispose();
    _marginCtrl.dispose();
    _promoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final draft = widget.controller.draft;
    final u = widget.unitConfig;

    final scaledCost =
        math.max(draft.averageCost, draft.lastNetCost) * u.conversionFactor;
    final isPromo = draft.isPromoActive(u);
    final belowCost = draft.isBelowCost(u) && !isPromo && !draft.posControls.allowBelowCost;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(
          color: belowCost ? colors.rose.tintBorder : colors.border,
          width: 1,
        ),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                u.isBaseUnit
                    ? '${widget.unitName} (وحدة أساسية)'
                    : '${widget.unitName} × ${u.conversionFactor.toStringAsFixed(0)}',
                style: context.tabularStyle(textTheme.titleSmall),
              ),
              const Spacer(),
              Text(
                'التكلفة المحسوبة: ${scaledCost.toStringAsFixed(2)} ج.م',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: WatadTextField(
                  controller: _saleCtrl,
                  label: 'سعر البيع (قطاعي)',
                  hintText: '0.00',
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (v) {
                    final price = double.tryParse(v.trim()) ?? 0;
                    widget.controller.setUnitSalePrice(u.id, price);
                    final updatedUnit = widget.controller.draft.units
                        .firstWhere((item) => item.id == u.id);
                    final newMargin = widget.controller.draft
                        .profitMarginPercent(updatedUnit);
                    _marginCtrl.text = newMargin.toStringAsFixed(1);
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: WatadTextField(
                  controller: _marginCtrl,
                  label: 'هامش الربح % (ثنائي الاتجاه)',
                  hintText: '0.0',
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (v) {
                    final m = double.tryParse(v.trim());
                    if (m == null) return;
                    widget.controller.setUnitPriceFromMargin(u.id, m);
                    final updatedUnit = widget.controller.draft.units
                        .firstWhere((item) => item.id == u.id);
                    _saleCtrl.text = updatedUnit.salePrice.toStringAsFixed(2);
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: WatadTextField(
                  controller: _wholesaleCtrl,
                  label: 'سعر الجملة (اختياري)',
                  hintText: '0.00',
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (v) {
                    final p = double.tryParse(v.trim());
                    widget.controller.setUnitWholesalePrice(u.id, p);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Smart Rounding Chips
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'تقريب ذكي:',
                style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
              ),
              for (final step in [0.25, 0.50, 1.0])
                ActionChip(
                  label: Text(
                    step == 1.0
                        ? 'تقريب 1 ج.م'
                        : 'تقريب ${step.toStringAsFixed(2)}',
                    style: context.tabularStyle(textTheme.labelSmall),
                  ),
                  onPressed: () {
                    widget.controller.roundUnitSalePrice(u.id, step);
                    final updatedUnit = widget.controller.draft.units
                        .firstWhere((item) => item.id == u.id);
                    _saleCtrl.text = updatedUnit.salePrice.toStringAsFixed(2);
                    _marginCtrl.text = widget.controller.draft
                        .profitMarginPercent(updatedUnit)
                        .toStringAsFixed(1);
                  },
                ),
            ],
          ),
          if (belowCost) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colors.rose.tintBg,
                border: Border.all(color: colors.rose.tintBorder, width: 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'تحذير: سعر البيع أقل من التكلفة النشطة (${scaledCost.toStringAsFixed(2)} ج.م).',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(
                    color: colors.rose.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          WatadToggleRow(
            label: 'تفعيل عرض ترويجي مؤقت لهذه الوحدة',
            value: _promoEnabled,
            useSwitch: true,
            onChanged: (enabled) {
              setState(() => _promoEnabled = enabled);
              if (!enabled) {
                _promoCtrl.clear();
                widget.controller.setUnitPromo(unitConfigId: u.id);
              } else {
                final now = DateTime.now();
                final p = double.tryParse(_promoCtrl.text.trim()) ??
                    (u.salePrice * 0.9);
                _promoCtrl.text = p.toStringAsFixed(2);
                widget.controller.setUnitPromo(
                  unitConfigId: u.id,
                  promoPrice: p,
                  startDate: now,
                  endDate: now.add(const Duration(days: 7)),
                );
              }
            },
          ),
          if (_promoEnabled) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                SizedBox(
                  width: 160,
                  child: WatadTextField(
                    controller: _promoCtrl,
                    label: 'سعر العرض (ج.م)',
                    keyboardType: TextInputType.number,
                    textStyle: context.tabularStyle(textTheme.bodySmall),
                    onChanged: (v) {
                      final p = double.tryParse(v.trim());
                      widget.controller.setUnitPromo(
                        unitConfigId: u.id,
                        promoPrice: p,
                        startDate: u.promoStartDate,
                        endDate: u.promoEndDate,
                      );
                    },
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: u.promoStartDate ?? DateTime.now(),
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) {
                      widget.controller.setUnitPromo(
                        unitConfigId: u.id,
                        promoPrice: u.promoPrice,
                        startDate: picked,
                        endDate: u.promoEndDate,
                      );
                    }
                  },
                  icon: const Icon(Icons.date_range_outlined, size: 15),
                  label: Text(
                    u.promoStartDate != null
                        ? 'من ${u.promoStartDate!.toString().split(' ').first}'
                        : 'تاريخ البداية',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: u.promoEndDate ??
                          DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) {
                      widget.controller.setUnitPromo(
                        unitConfigId: u.id,
                        promoPrice: u.promoPrice,
                        startDate: u.promoStartDate,
                        endDate: picked,
                      );
                    }
                  },
                  icon: const Icon(Icons.event_outlined, size: 15),
                  label: Text(
                    u.promoEndDate != null
                        ? 'إلى ${u.promoEndDate!.toString().split(' ').first}'
                        : 'تاريخ النهاية',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
