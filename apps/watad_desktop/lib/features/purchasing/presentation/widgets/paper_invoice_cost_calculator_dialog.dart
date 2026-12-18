import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:watad_core/watad_core.dart';

import '../../../products/models/product_models.dart';
import '../../models/purchase_invoice_models.dart';

@immutable
class PaperInvoiceCostCalculatorResult {
  const PaperInvoiceCostCalculatorResult({
    required this.unitNetCost,
    required this.breakdown,
    required this.receivedQty,
    required this.bonusQty,
  });

  final double unitNetCost;
  final PaperInvoiceCostBreakdown breakdown;
  final double receivedQty;
  final double bonusQty;
}

/// Interactive Paper Invoice Net Cost Calculator (`F4`).
/// Computes cascading discounts, fixed unit discount, tax, and live bonus
/// dilution per piece before writing net cost back to the invoice line.
class PaperInvoiceCostCalculatorDialog extends StatefulWidget {
  const PaperInvoiceCostCalculatorDialog({
    super.key,
    required this.productName,
    required this.unitName,
    required this.conversionFactor,
    required this.initialReceivedQty,
    required this.initialBonusQty,
    required this.initialUnitNetCost,
    required this.lastNetCostSnapshot,
    this.initialBreakdown,
  });

  final String productName;
  final String unitName;
  final double conversionFactor;
  final double initialReceivedQty;
  final double initialBonusQty;
  final double initialUnitNetCost;
  final double lastNetCostSnapshot;
  final PaperInvoiceCostBreakdown? initialBreakdown;

  @override
  State<PaperInvoiceCostCalculatorDialog> createState() =>
      _PaperInvoiceCostCalculatorDialogState();
}

class _PaperInvoiceCostCalculatorDialogState
    extends State<PaperInvoiceCostCalculatorDialog> {
  late final TextEditingController _grossCtrl;
  late final TextEditingController _d1Ctrl;
  late final TextEditingController _d2Ctrl;
  late final TextEditingController _fixedCtrl;
  late final TextEditingController _taxCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _bonusCtrl;

  @override
  void initState() {
    super.initState();
    final b = widget.initialBreakdown;
    _grossCtrl = TextEditingController(
      text: (b?.paperGrossUnitPrice ?? widget.initialUnitNetCost)
          .toStringAsFixed(2),
    );
    _d1Ctrl = TextEditingController(
      text: (b?.discount1Percent ?? 0).toStringAsFixed(
        (b?.discount1Percent ?? 0) % 1 == 0 ? 0 : 2,
      ),
    );
    _d2Ctrl = TextEditingController(
      text: (b?.discount2Percent ?? 0).toStringAsFixed(
        (b?.discount2Percent ?? 0) % 1 == 0 ? 0 : 2,
      ),
    );
    _fixedCtrl = TextEditingController(
      text: (b?.fixedDiscountPerUnit ?? 0).toStringAsFixed(
        (b?.fixedDiscountPerUnit ?? 0) % 1 == 0 ? 0 : 2,
      ),
    );
    _taxCtrl = TextEditingController(
      text: (b?.taxPercent ?? 0).toStringAsFixed(
        (b?.taxPercent ?? 0) % 1 == 0 ? 0 : 2,
      ),
    );
    _qtyCtrl = TextEditingController(
      text: widget.initialReceivedQty % 1 == 0
          ? widget.initialReceivedQty.toStringAsFixed(0)
          : widget.initialReceivedQty.toStringAsFixed(2),
    );
    _bonusCtrl = TextEditingController(
      text: widget.initialBonusQty % 1 == 0
          ? widget.initialBonusQty.toStringAsFixed(0)
          : widget.initialBonusQty.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _grossCtrl.dispose();
    _d1Ctrl.dispose();
    _d2Ctrl.dispose();
    _fixedCtrl.dispose();
    _taxCtrl.dispose();
    _qtyCtrl.dispose();
    _bonusCtrl.dispose();
    super.dispose();
  }

  double _num(TextEditingController c, {double fallback = 0}) =>
      double.tryParse(c.text.trim()) ?? fallback;

  PaperInvoiceCostBreakdown get _currentBreakdown => PaperInvoiceCostBreakdown(
        paperGrossUnitPrice: math.max(0.0, _num(_grossCtrl)),
        discount1Percent: _num(_d1Ctrl).clamp(0.0, 100.0),
        discount2Percent: _num(_d2Ctrl).clamp(0.0, 100.0),
        fixedDiscountPerUnit: math.max(0.0, _num(_fixedCtrl)),
        taxPercent: _num(_taxCtrl).clamp(0.0, 100.0),
      );

  void _apply() {
    final breakdown = _currentBreakdown;
    final qty = math.max(0.001, _num(_qtyCtrl, fallback: 1));
    final bonus = math.max(0.0, _num(_bonusCtrl));
    Navigator.of(context).pop(
      PaperInvoiceCostCalculatorResult(
        unitNetCost: breakdown.computedNetUnitCost,
        breakdown: breakdown,
        receivedQty: qty,
        bonusQty: bonus,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    final breakdown = _currentBreakdown;
    final netUnit = breakdown.computedNetUnitCost;
    final qty = math.max(0.0, _num(_qtyCtrl, fallback: 1));
    final bonus = math.max(0.0, _num(_bonusCtrl));
    final totalUnits = qty + bonus;
    final lineTotal = qty * netUnit;
    final effectiveUnitWithBonus = totalUnits > 0 ? lineTotal / totalUnits : 0.0;
    final totalPieces = totalUnits * widget.conversionFactor;
    final effectivePieceCost = totalPieces > 0 ? lineTotal / totalPieces : 0.0;

    final variancePct = widget.lastNetCostSnapshot > 0
        ? ((effectiveUnitWithBonus - widget.lastNetCostSnapshot) /
                widget.lastNetCostSnapshot) *
            100
        : null;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _apply,
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: colors.borderStrong),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.blue.tintBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: colors.blue.tintBorder),
                ),
                child: Icon(
                  Icons.calculate_outlined,
                  size: 18,
                  color: colors.blue.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'حاسبة صافي التكلفة من الفاتورة الورقية',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${widget.productName} · ${widget.unitName} (معامل التحويل: ${widget.conversionFactor.toStringAsFixed(widget.conversionFactor % 1 == 0 ? 0 : 2)})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: WatadTextField(
                          controller: _grossCtrl,
                          label: 'السعر الأساسي بالورقة (قبل الخصم والضريبة)',
                          isRequired: true,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _apply(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: WatadTextField(
                          controller: _qtyCtrl,
                          label: 'الكمية المشتراة',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: WatadTextField(
                          controller: _bonusCtrl,
                          label: 'بونص مجاني',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: WatadTextField(
                          controller: _d1Ctrl,
                          label: 'خصم أساسي %',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: WatadTextField(
                          controller: _d2Ctrl,
                          label: 'خصم إضافي % (متتالي)',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: WatadTextField(
                          controller: _fixedCtrl,
                          label: 'خصم ثابت للوحدة (ج.م)',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: WatadTextField(
                          controller: _taxCtrl,
                          label: 'نسبة الضريبة %',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Wrap(
                          spacing: 6,
                          children: [
                            ChoiceChip(
                              label: const Text('0% معفى'),
                              selected: _num(_taxCtrl) == 0,
                              onSelected: (_) {
                                _taxCtrl.text = '0';
                                setState(() {});
                              },
                            ),
                            ChoiceChip(
                              label: const Text('14% ض.ق.م'),
                              selected: _num(_taxCtrl) == 14,
                              onSelected: (_) {
                                _taxCtrl.text = '14';
                                setState(() {});
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Live Calculation Preview Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.canvas,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      children: [
                        _CalcPreviewRow(
                          'صافي تكلفة الوحدة المشتراة (للإدخال)',
                          '${WatadProduct.formatNumber(netUnit)} ج.م',
                        ),
                        _CalcPreviewRow(
                          'إجمالي السطر الصافي',
                          '${WatadProduct.formatNumber(lineTotal)} ج.م',
                        ),
                        _CalcPreviewRow(
                          'التكلفة الفعلية للوحدة (بعد دمج البونص)',
                          '${WatadProduct.formatNumber(effectiveUnitWithBonus)} ج.م',
                          trailingBadge: variancePct != null
                              ? '${variancePct >= 0 ? "+" : ""}${variancePct.toStringAsFixed(1)}% عن السابق'
                              : null,
                          trailingColor: variancePct != null && variancePct > 0.5
                              ? colors.rose.primary
                              : colors.emerald.primary,
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.emerald.tintBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: colors.emerald.tintBorder),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'صافي تكلفة القطعة الواحدة (شامل الخصم والضريبة والبونص)',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colors.emerald.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                '${WatadProduct.formatNumber(effectivePieceCost)} ج.م',
                                style: textTheme.titleSmall?.copyWith(
                                  color: colors.emerald.primary,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton.icon(
              onPressed: _apply,
              icon: const Icon(Icons.check_rounded, size: 16),
              label: const Text('تطبيق صافي التكلفة على السطر'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.blue.primary,
                foregroundColor: Colors.white,
                splashFactory: NoSplash.splashFactory,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalcPreviewRow extends StatelessWidget {
  const _CalcPreviewRow(
    this.label,
    this.value, {
    this.trailingBadge,
    this.trailingColor,
  });

  final String label;
  final String value;
  final String? trailingBadge;
  final Color? trailingColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ),
          if (trailingBadge != null) ...[
            Text(
              trailingBadge!,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: trailingColor ?? colors.textMuted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
