import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/models/audit_models.dart';
import '../../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../../products/models/product_models.dart';
import '../../models/pos_models.dart';
import 'pos_thermal_receipt_dialog.dart';

/// Slide-over Z-Report detail drawer (`480px` wide, `Esc` to close) displaying
/// shift drawer reconciliation, variance status, linked transactions, and print CTA.
class PosShiftZReportDrawer extends StatelessWidget {
  const PosShiftZReportDrawer({
    super.key,
    required this.shift,
    required this.transactions,
    required this.onClose,
    required this.onPrintZReport,
  });

  final PosShift shift;
  final List<PosTransaction> transactions;
  final VoidCallback onClose;
  final VoidCallback onPrintZReport;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final variance = shift.cashVariance;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: onClose,
              child: Container(color: Colors.black.withValues(alpha: 0.35)),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: RepaintBoundary(
              child: Container(
                width: 480,
                height: double.infinity,
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: BorderDirectional(
                    start: BorderSide(color: colors.borderStrong),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                        color: colors.panel,
                        border: Border(
                          bottom: BorderSide(color: colors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'تقرير Z-Report — ${shift.code}',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${shift.cashierName} • ${shift.warehouseName}',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          WatadAuditHistoryButton(
                            module: AuditModule.pos,
                            entityType: 'pos_shift',
                            entityId: shift.id,
                            entityCode: shift.code,
                            entityTitle: 'وردية ${shift.code}',
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: onClose,
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.panel,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: colors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _zRow(
                                    context,
                                    'العهدة الافتتاحية:',
                                    shift.openingFloat,
                                  ),
                                  _zRow(
                                    context,
                                    '+ مبيعات نقدية:',
                                    shift.totalCashSales,
                                  ),
                                  _zRow(
                                    context,
                                    '+ مبيعات فيزا:',
                                    shift.totalCardSales,
                                  ),
                                  _zRow(
                                    context,
                                    '+ مبيعات آجل:',
                                    shift.totalCreditSales,
                                  ),
                                  _zRow(
                                    context,
                                    '- مرتجعات نقدية:',
                                    shift.totalCashReturns,
                                    color: colors.rose.primary,
                                  ),
                                  Divider(height: 12, color: colors.border),
                                  _zRow(
                                    context,
                                    'النقد المتوقع بالدرج:',
                                    shift.expectedDrawerCash,
                                    bold: true,
                                    color: colors.blue.primary,
                                  ),
                                  if (shift.actualClosingCash != null)
                                    _zRow(
                                      context,
                                      'النقد الفعلي المعدود:',
                                      shift.actualClosingCash!,
                                      bold: true,
                                    ),
                                  if (variance != null)
                                    _zRow(
                                      context,
                                      'الفرق (عجز/زيادة):',
                                      variance,
                                      bold: true,
                                      color: variance.abs() <= 0.01
                                          ? colors.emerald.primary
                                          : (variance > 0
                                              ? colors.blue.primary
                                              : colors.rose.primary),
                                    ),
                                ],
                              ),
                            ),
                            if (shift.closingNotes != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: colors.amber.tintBg,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: colors.amber.tintBorder,
                                  ),
                                ),
                                child: Text(
                                  'ملاحظات التقفيل: ${shift.closingNotes}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Text(
                              'فواتير ومرتجعات الوردية (${transactions.length})',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (transactions.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: colors.panel,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'لا توجد فواتير مسجلة مرتبطة بهذه الوردية في الجلسة الحالية.',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colors.textMuted,
                                  ),
                                ),
                              )
                            else
                              for (final tx in transactions)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: InkWell(
                                    onTap: () => PosThermalReceiptDialog.show(
                                      context,
                                      transaction: tx,
                                      shiftCode: shift.code,
                                    ),
                                    borderRadius: BorderRadius.circular(7),
                                    child: Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: colors.panel,
                                        borderRadius: BorderRadius.circular(7),
                                        border:
                                            Border.all(color: colors.border),
                                      ),
                                      child: Row(
                                        children: [
                                          Text(
                                            tx.code,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: colors.accent,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              tx.customerName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.bodySmall,
                                            ),
                                          ),
                                          Text(
                                            '${WatadProduct.formatNumber(tx.netTotal)} ج.م',
                                            style: textTheme.bodySmall?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: tx.mode ==
                                                      PosMode.returnMode
                                                  ? colors.rose.primary
                                                  : colors.textPrimary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.panel,
                        border: Border(top: BorderSide(color: colors.border)),
                      ),
                      child: FilledButton.icon(
                        onPressed: onPrintZReport,
                        icon: const Icon(Icons.print_outlined, size: 17),
                        label: const Text('طباعة تقرير Z-Report'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _zRow(
    BuildContext context,
    String label,
    double val, {
    bool bold = false,
    Color? color,
  }) {
    final colors = context.watadColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              color: colors.textSecondary,
            ),
          ),
          Text(
            '${WatadProduct.formatNumber(val)} ج.م',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              color: color ?? colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
