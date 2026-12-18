import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/models/audit_models.dart';
import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../../products/models/product_models.dart';
import '../../models/pos_models.dart';

/// Slide-over Quick Peek Drawer for inspecting a POS Receipt (`POS` / `PRN`),
/// its lines, payment breakdown, audit trail, 80mm thermal print preview, and
/// return initiation.
class PosReceiptQuickPeekDrawer extends StatelessWidget {
  const PosReceiptQuickPeekDrawer({
    super.key,
    required this.transaction,
    required this.shiftCode,
    required this.onClose,
    required this.onPreview80mm,
    this.onCreateReturn,
  });

  final PosTransaction transaction;
  final String? shiftCode;
  final VoidCallback onClose;
  final VoidCallback onPreview80mm;
  final VoidCallback? onCreateReturn;

  String _fmtDateTime(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final isSale = transaction.mode == PosMode.sale;
    final typePal = isSale ? colors.emerald : colors.rose;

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
                width: 460,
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
                    // Header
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
                                Row(
                                  children: [
                                    Text(
                                      transaction.code,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    AuditTagPill(
                                      label: isSale ? 'فاتورة بيع' : 'مرتجع',
                                      palette: typePal,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${_fmtDateTime(transaction.timestamp)} • ${shiftCode ?? "—"}',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colors.textSecondary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          WatadAuditHistoryButton(
                            module: AuditModule.pos,
                            entityType: isSale ? 'pos_sale' : 'pos_return',
                            entityId: transaction.id,
                            entityCode: transaction.code,
                            entityTitle: 'إيصال ${transaction.code}',
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: onClose,
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                    ),

                    // Body
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _MetaBox(
                              title: 'بيانات الإيصال والسداد',
                              children: [
                                _kv('العميل:', transaction.customerName),
                                _kv('الكاشير:', transaction.cashierName),
                                _kv(
                                  'طريقة السداد:',
                                  transaction.paymentMethod.labelAr,
                                ),
                                if (transaction.paymentMethod ==
                                    PosPaymentMethod.mixed) ...[
                                  _kv(
                                    'مدفوع نقدي:',
                                    '${WatadProduct.formatNumber(transaction.cashAmount)} ج.م',
                                  ),
                                  _kv(
                                    'مدفوع فيزا:',
                                    '${WatadProduct.formatNumber(transaction.cardAmount)} ج.م',
                                  ),
                                ],
                                if (transaction.linkedSaleReceiptCode != null)
                                  _kv(
                                    'مربوط بالفاتورة:',
                                    transaction.linkedSaleReceiptCode!,
                                  ),
                                if (transaction.returnReason != null)
                                  _kv('سبب الإرجاع:', transaction.returnReason!),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _MetaBox(
                              title:
                                  'الأصناف (${transaction.lines.length} صنف)',
                              children: [
                                for (final line in transaction.lines) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 5,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                line.productName,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Text(
                                                '${line.qty % 1 == 0 ? line.qty.toInt() : line.qty.toStringAsFixed(2)} ${line.unitName} × ${WatadProduct.formatNumber(line.unitPrice)} ج.م${isSale ? " • متاح للإرجاع: ${WatadProduct.formatNumber(transaction.remainingReturnableQtyForLine(line), decimals: transaction.remainingReturnableQtyForLine(line) % 1 == 0 ? 0 : 2)}" : ""}',
                                                style: textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: colors.textSecondary,
                                                  fontFeatures: const [
                                                    FontFeature
                                                        .tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '${WatadProduct.formatNumber(line.netLineTotal)} ج.م',
                                          style: textTheme.bodySmall?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Divider(height: 1, color: colors.border),
                                ],
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: typePal.tintBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: typePal.tintBorder),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'الإجمالي الصافي:',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${WatadProduct.formatNumber(transaction.netTotal)} ج.م',
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w900,
                                      color: typePal.primary,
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
                    ),

                    // Footer Actions
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.panel,
                        border: Border(top: BorderSide(color: colors.border)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: onPreview80mm,
                              icon: const Icon(Icons.print_outlined, size: 16),
                              label: const Text('معاينة / طباعة الإيصال (80mm)'),
                            ),
                          ),
                          if (onCreateReturn != null) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: onCreateReturn,
                                icon: const Icon(
                                  Icons.assignment_return_outlined,
                                  size: 16,
                                ),
                                label: const Text('عمل مرتجع من الفاتورة'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: colors.rose.primary,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ),
                          ],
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
    );
  }

  Widget _kv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaBox extends StatelessWidget {
  const _MetaBox({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.textSecondary,
                ),
          ),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }
}
