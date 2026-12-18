import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/models/audit_models.dart';
import '../../../audit/providers/audit_log_provider.dart';
import '../../../printing/engine/watad_pdf_engine.dart';
import '../../../printing/models/print_models.dart';
import '../../../printing/providers/print_providers.dart';
import '../../../products/models/product_models.dart';
import '../../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../models/pos_models.dart';

/// 80mm Thermal Receipt Preview Modal (`width: 340px` solid white paper receipt)
/// with clean copy-text and simulated print actions + Audit Trail logging.
class PosThermalReceiptDialog extends ConsumerStatefulWidget {
  const PosThermalReceiptDialog({
    super.key,
    required this.transaction,
    this.shiftCode,
  });

  final PosTransaction transaction;
  final String? shiftCode;

  static Future<void> show(
    BuildContext context, {
    required PosTransaction transaction,
    String? shiftCode,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => PosThermalReceiptDialog(
        transaction: transaction,
        shiftCode: shiftCode,
      ),
    );
  }

  @override
  ConsumerState<PosThermalReceiptDialog> createState() =>
      _PosThermalReceiptDialogState();
}

class _PosThermalReceiptDialogState
    extends ConsumerState<PosThermalReceiptDialog> {
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  @override
  void dispose() {
    _toast.dismiss();
    super.dispose();
  }

  String _fmtDateTime(DateTime d) {
    final y = d.year;
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '$y-$m-$day  $h:$min';
  }

  String _buildPlainTextReceipt(PosTransaction tx) {
    final buf = StringBuffer();
    buf.writeln('==============================');
    buf.writeln('      مول البركة — قويسنا      ');
    buf.writeln(
      tx.mode == PosMode.sale
          ? '   فاتورة مبيعات ضريبية مبسطة   '
          : '     إيصال مرتجع مبيعات     ',
    );
    buf.writeln('==============================');
    buf.writeln('رقم الإيصال: ${tx.code}');
    buf.writeln('التاريخ: ${_fmtDateTime(tx.timestamp)}');
    if (widget.shiftCode != null) buf.writeln('الوردية: ${widget.shiftCode}');
    buf.writeln('الكاشير: ${tx.cashierName}');
    buf.writeln('العميل: ${tx.customerName}');
    if (tx.linkedSaleReceiptCode != null) {
      buf.writeln('مربوط بالفاتورة: ${tx.linkedSaleReceiptCode}');
    }
    buf.writeln('------------------------------');
    for (final line in tx.lines) {
      final qtyStr = line.qty % 1 == 0
          ? line.qty.toInt().toString()
          : line.qty.toStringAsFixed(3);
      buf.writeln(
        line.flavorLabel != null
            ? '${line.productName} (${line.flavorLabel})'
            : line.productName,
      );
      buf.writeln(
        '  $qtyStr × ${WatadProduct.formatNumber(line.unitPrice)} = ${WatadProduct.formatNumber(line.netLineTotal)} ج.م',
      );
    }
    buf.writeln('------------------------------');
    buf.writeln(
      'الإجمالي الفرعي: ${WatadProduct.formatNumber(tx.subtotal)} ج.م',
    );
    if (tx.discountAmount > 0) {
      buf.writeln(
        'الخصم: -${WatadProduct.formatNumber(tx.discountAmount)} ج.م',
      );
    }
    buf.writeln('الصافي: ${WatadProduct.formatNumber(tx.netTotal)} ج.م');
    buf.writeln('طريقة السداد: ${tx.paymentMethod.labelAr}');
    if (tx.paymentMethod == PosPaymentMethod.mixed) {
      buf.writeln('  نقدي: ${WatadProduct.formatNumber(tx.cashAmount)} ج.م');
      buf.writeln('  فيزا: ${WatadProduct.formatNumber(tx.cardAmount)} ج.م');
    }
    if (tx.mode == PosMode.sale && tx.amountTendered > 0) {
      buf.writeln(
        'المدفوع: ${WatadProduct.formatNumber(tx.amountTendered)} ج.م',
      );
      buf.writeln(
        'الباقي للعميل: ${WatadProduct.formatNumber(tx.changeGiven)} ج.م',
      );
    }
    if (tx.returnReason != null && tx.returnReason!.isNotEmpty) {
      buf.writeln('سبب الإرجاع: ${tx.returnReason}');
    }
    buf.writeln('==============================');
    buf.writeln('      شكراً لتسوقكم معنا      ');
    return buf.toString();
  }

  Future<void> _copyReceiptText() async {
    await Clipboard.setData(
      ClipboardData(text: _buildPlainTextReceipt(widget.transaction)),
    );
    if (!mounted) return;
    _toast.show(
      context,
      message: 'تم نسخ نص الإيصال ${widget.transaction.code} إلى الحافظة',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _printReal80mmReceipt() async {
    final tx = widget.transaction;
    final bytes = await WatadPdfEngine.buildPosThermalReceiptPdf(
      tx: tx,
      shiftCode: widget.shiftCode,
    );
    final prefs = ref.read(printerPreferencesProvider);
    final dispatched =
        await ref.read(printerPreferencesProvider.notifier).executeDirectPrint(
              pdfBytes: bytes,
              jobName: 'إيصال ${tx.code}',
              preferredPrinterName: prefs.posReceipt80mmPrinterName,
              category: PrintPrinterCategory.posReceipt80mm,
              entityCode: tx.code,
            );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.pos,
          action: AuditAction.exported,
          severity: AuditSeverity.info,
          entityType: tx.mode == PosMode.sale ? 'pos_sale' : 'pos_return',
          entityId: tx.id,
          entityCode: tx.code,
          entityTitle: 'طباعة إيصال 80mm ${tx.code}',
          summaryAr:
              'إرسال نسخة إيصال حراري ${tx.code} (${WatadProduct.formatNumber(tx.netTotal)} ج.م) للطابعة',
        );
    if (!mounted) return;
    _toast.show(
      context,
      message: dispatched
          ? 'تم إرسال الإيصال ${tx.code} للطابعة الحرارية'
          : 'تم إلغاء طباعة الإيصال ${tx.code} أو تعذر الاتصال بالطابعة',
      tone: dispatched ? WatadToastTone.success : WatadToastTone.info,
    );
  }

  Future<void> _saveReceiptPdf() async {
    final tx = widget.transaction;
    final bytes = await WatadPdfEngine.buildPosThermalReceiptPdf(
      tx: tx,
      shiftCode: widget.shiftCode,
    );
    final ok = await ref.read(printerPreferencesProvider.notifier).savePdfFile(
          pdfBytes: bytes,
          suggestedFileName: '${tx.code}.pdf',
          entityCode: tx.code,
        );
    if (!mounted) return;
    _toast.show(
      context,
      message: ok
          ? 'تم حفظ الإيصال ${tx.code} بصيغة PDF بنجاح'
          : 'تم إلغاء حفظ ملف PDF',
      tone: ok ? WatadToastTone.success : WatadToastTone.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final tx = widget.transaction;
    final isSale = tx.mode == PosMode.sale;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
        },
        child: Dialog(
          backgroundColor: colors.panel,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: colors.borderStrong, width: 1),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420, maxHeight: 700),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Modal Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(10),
                    ),
                    border: Border(bottom: BorderSide(color: colors.border)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.receipt_long_rounded,
                        size: 18,
                        color: colors.blue.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'معاينة إيصال 80mm — ${tx.code}',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colors.textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),

                // Scrollable 80mm White Paper Receipt Card
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: Container(
                        width: 340,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: DefaultTextStyle(
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 11.5,
                            fontFamily: 'Cairo',
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'مول البركة — قويسنا',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isSale
                                    ? 'فاتورة مبيعات ضريبية مبسطة'
                                    : 'إيصال مرتجع مبيعات',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: isSale
                                      ? const Color(0xFF334155)
                                      : const Color(0xFFB91C1C),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const _ThermalDashedDivider(),
                              const SizedBox(height: 6),
                              _ReceiptMetaRow('رقم الإيصال:', tx.code),
                              _ReceiptMetaRow(
                                'التاريخ والوقت:',
                                _fmtDateTime(tx.timestamp),
                              ),
                              if (widget.shiftCode != null)
                                _ReceiptMetaRow('الوردية:', widget.shiftCode!),
                              _ReceiptMetaRow('الكاشير:', tx.cashierName),
                              _ReceiptMetaRow('العميل:', tx.customerName),
                              if (tx.linkedSaleReceiptCode != null)
                                _ReceiptMetaRow(
                                  'مربوط بالفاتورة:',
                                  tx.linkedSaleReceiptCode!,
                                ),
                              const SizedBox(height: 6),
                              const _ThermalDashedDivider(),
                              const SizedBox(height: 6),

                              // Table header
                              const Row(
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: Text(
                                      'الصنف',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 68,
                                    child: Text(
                                      'كمية×سعر',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 64,
                                    child: Text(
                                      'الإجمالي',
                                      textAlign: TextAlign.end,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              for (final line in tx.lines) ...[
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 3),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 5,
                                        child: Text(
                                          '${line.flavorLabel != null ? "${line.productName} (${line.flavorLabel})" : line.productName}${line.isPromoApplied ? " [عرض]" : ""}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 68,
                                        child: Text(
                                          '${line.qty % 1 == 0 ? line.qty.toInt() : line.qty.toStringAsFixed(2)}×${WatadProduct.formatNumber(line.unitPrice)}',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 64,
                                        child: Text(
                                          WatadProduct.formatNumber(
                                            line.netLineTotal,
                                          ),
                                          textAlign: TextAlign.end,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              const SizedBox(height: 6),
                              const _ThermalDashedDivider(),
                              const SizedBox(height: 6),

                              _ReceiptTotalRow(
                                'الإجمالي الفرعي:',
                                '${WatadProduct.formatNumber(tx.subtotal)} ج.م',
                              ),
                              if (tx.discountAmount > 0)
                                _ReceiptTotalRow(
                                  'الخصم:',
                                  '-${WatadProduct.formatNumber(tx.discountAmount)} ج.م',
                                ),
                              if (tx.totalPromoSavings > 0)
                                _ReceiptTotalRow(
                                  'وفّرت من العروض:',
                                  '${WatadProduct.formatNumber(tx.totalPromoSavings)} ج.م',
                                ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      isSale
                                          ? 'الإجمالي الصافي:'
                                          : 'إجمالي المرتجع:',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${WatadProduct.formatNumber(tx.netTotal)} ج.م',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: isSale
                                          ? const Color(0xFF0F172A)
                                          : const Color(0xFFB91C1C),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const _ThermalDashedDivider(),
                              const SizedBox(height: 6),

                              _ReceiptTotalRow(
                                'طريقة السداد:',
                                tx.paymentMethod.labelAr,
                              ),
                              if (tx.paymentMethod == PosPaymentMethod.mixed) ...[
                                _ReceiptTotalRow(
                                  '• نقدي:',
                                  '${WatadProduct.formatNumber(tx.cashAmount)} ج.م',
                                ),
                                _ReceiptTotalRow(
                                  '• فيزا / بطاقة:',
                                  '${WatadProduct.formatNumber(tx.cardAmount)} ج.م',
                                ),
                              ],
                              if (isSale && tx.amountTendered > 0) ...[
                                _ReceiptTotalRow(
                                  'المدفوع:',
                                  '${WatadProduct.formatNumber(tx.amountTendered)} ج.م',
                                ),
                                _ReceiptTotalRow(
                                  'الباقي للعميل:',
                                  '${WatadProduct.formatNumber(tx.changeGiven)} ج.م',
                                  bold: true,
                                ),
                              ],
                              if (!isSale &&
                                  tx.returnReason != null &&
                                  tx.returnReason!.isNotEmpty)
                                _ReceiptTotalRow(
                                  'سبب الإرجاع:',
                                  tx.returnReason!,
                                ),
                              const SizedBox(height: 12),

                              // Stylized Receipt Barcode Strip
                              Column(
                                children: [
                                  Container(
                                    height: 28,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        for (var i = 0; i < 28; i++)
                                          Container(
                                            width: i % 3 == 0 ? 2.5 : 1.2,
                                            color: const Color(0xFF0F172A),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    tx.code,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.5,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'شكراً لتسوقكم معنا — نتمنى لكم يوماً سعيداً',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Modal Footer Buttons
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(10),
                    ),
                    border: Border(top: BorderSide(color: colors.border)),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _copyReceiptText,
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: const Text('نسخ النص'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _saveReceiptPdf,
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 15,
                        ),
                        label: const Text('حفظ PDF'),
                      ),
                      FilledButton.icon(
                        onPressed: _printReal80mmReceipt,
                        icon: const Icon(Icons.print_outlined, size: 16),
                        label: const Text('طباعة الإيصال'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('إغلاق (Esc)'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThermalDashedDivider extends StatelessWidget {
  const _ThermalDashedDivider();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final count = (constraints.maxWidth / 7).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < count; i++)
              Container(width: 4, height: 1, color: const Color(0xFF94A3B8)),
          ],
        );
      },
    );
  }
}

class _ReceiptMetaRow extends StatelessWidget {
  const _ReceiptMetaRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xFF475569),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptTotalRow extends StatelessWidget {
  const _ReceiptTotalRow(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: const Color(0xFF334155),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
