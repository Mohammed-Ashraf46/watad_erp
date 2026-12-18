import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../products/models/product_models.dart';
import '../../models/pos_models.dart';
import '../../providers/pos_provider.dart';

/// Z-Report Close Shift dialog showing shift totals, expected drawer cash,
/// live counted cash variance (`زيادة` / `عجز` / `مطابق`), and closing note.
class CloseShiftDialog extends ConsumerStatefulWidget {
  const CloseShiftDialog({super.key, required this.shift});

  final PosShift shift;

  static Future<PosShift?> show(BuildContext context, PosShift shift) {
    return showDialog<PosShift>(
      context: context,
      builder: (_) => CloseShiftDialog(shift: shift),
    );
  }

  @override
  ConsumerState<CloseShiftDialog> createState() => _CloseShiftDialogState();
}

class _CloseShiftDialogState extends ConsumerState<CloseShiftDialog> {
  late final TextEditingController _countedCtrl;
  final TextEditingController _notesCtrl = TextEditingController();
  final FocusNode _countedFocus = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    _countedCtrl = TextEditingController(
      text: widget.shift.expectedDrawerCash.toStringAsFixed(2),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _countedFocus.requestFocus();
      _countedCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _countedCtrl.text.length,
      );
    });
  }

  @override
  void dispose() {
    _countedCtrl.dispose();
    _notesCtrl.dispose();
    _countedFocus.dispose();
    super.dispose();
  }

  String _fmtDuration(DateTime start) {
    final diff = DateTime.now().difference(start);
    final hrs = diff.inHours;
    final mins = diff.inMinutes % 60;
    return '$hrs س $mins د';
  }

  void _confirmClose() {
    final val = double.tryParse(_countedCtrl.text.trim());
    if (val == null || val < 0) {
      setState(() => _error = 'يرجى إدخال قيمة صحيحة للنقدية المعدودة.');
      _countedFocus.requestFocus();
      return;
    }
    final closed = ref.read(posShiftsProvider.notifier).closeShift(
          shiftId: widget.shift.id,
          actualClosingCash: val,
          closingNotes: _notesCtrl.text,
        );
    Navigator.of(context).pop(closed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final s = widget.shift;
    final counted = double.tryParse(_countedCtrl.text.trim());
    final variance = counted == null ? null : counted - s.expectedDrawerCash;

    final (String varText, WatadSemanticPalette varPal) = switch (variance) {
      null => ('أدخل المبلغ المعدود لحساب الفارق', colors.blue),
      final v when v.abs() <= 0.01 => ('مطابق تماماً ✓', colors.emerald),
      final v when v > 0 => (
          'زيادة: +${WatadProduct.formatNumber(v)} ج.م',
          colors.blue,
        ),
      final v => ('عجز: ${WatadProduct.formatNumber(v)} ج.م', colors.rose),
    };

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: colors.panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.borderStrong, width: 1),
        ),
        child: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(10)),
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: colors.amber.tintBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.amber.tintBorder),
                      ),
                      child: Icon(
                        Icons.lock_clock_outlined,
                        size: 18,
                        color: colors.amber.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'إغلاق الوردية وتقرير Z-Report (${s.code})',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            'الكاشير: ${s.cashierName} • المدة: ${_fmtDuration(s.openedAt)} • ${s.warehouseName}',
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Financial summary grid
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.border),
                      ),
                      child: Column(
                        children: [
                          _SummaryRow(
                            'العهدة الافتتاحية',
                            '${WatadProduct.formatNumber(s.openingFloat)} ج.م',
                          ),
                          _SummaryRow(
                            'مبيعات نقدي (${s.salesCount} فاتورة)',
                            '${WatadProduct.formatNumber(s.totalCashSales)} ج.م',
                          ),
                          _SummaryRow(
                            'مبيعات فيزا / بطاقة',
                            '${WatadProduct.formatNumber(s.totalCardSales)} ج.م',
                          ),
                          _SummaryRow(
                            'مبيعات آجل على العملاء',
                            '${WatadProduct.formatNumber(s.totalCreditSales)} ج.م',
                          ),
                          _SummaryRow(
                            'إجمالي المرتجعات (${s.returnsCount})',
                            '-${WatadProduct.formatNumber(s.totalCashReturns)} ج.م',
                            valueColor: colors.rose.primary,
                          ),
                          const Divider(height: 14),
                          Row(
                            children: [
                              Text(
                                'النقدية المتوقعة في الدرج',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colors.textPrimary,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${WatadProduct.formatNumber(s.expectedDrawerCash)} ج.م',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: colors.emerald.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    WatadTextField(
                      label: 'النقدية الفعلية المعدودة في الدرج (ج.م)',
                      isRequired: true,
                      controller: _countedCtrl,
                      focusNode: _countedFocus,
                      errorText: _error,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      textStyle: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) => _confirmClose(),
                    ),
                    const SizedBox(height: 8),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: varPal.tintBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: varPal.tintBorder),
                      ),
                      child: Text(
                        varText,
                        style: textTheme.bodySmall?.copyWith(
                          color: varPal.primary,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    WatadTextField(
                      label: 'ملاحظات الإغلاق (اختياري)',
                      controller: _notesCtrl,
                      hintText: 'أي ملاحظات عن عجز/زيادة أو تسليم الدرج...',
                      onSubmitted: (_) => _confirmClose(),
                    ),
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(10)),
                  border: Border(top: BorderSide(color: colors.border)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('تراجع'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _confirmClose,
                      icon: const Icon(Icons.check_circle_outline, size: 17),
                      label: const Text('تأكيد إغلاق الوردية'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.amber.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value, {this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
          const Spacer(),
          Text(
            value,
            style: textTheme.bodySmall?.copyWith(
              color: valueColor ?? colors.textPrimary,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
