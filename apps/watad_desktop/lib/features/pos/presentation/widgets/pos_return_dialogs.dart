import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../products/models/product_models.dart';
import '../../models/pos_models.dart';
import '../../providers/pos_provider.dart';

/// Safety confirmation modal for completing a customer POS Return (`F12` in Return Mode).
class ConfirmPosReturnDialog extends StatelessWidget {
  const ConfirmPosReturnDialog({
    super.key,
    required this.cart,
    required this.paymentMethod,
  });

  final PosActiveCart cart;
  final PosPaymentMethod paymentMethod;

  static Future<bool> show(
    BuildContext context, {
    required PosActiveCart cart,
    required PosPaymentMethod paymentMethod,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmPosReturnDialog(
        cart: cart,
        paymentMethod: paymentMethod,
      ),
    );
    return res == true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final refundMethodLabel =
        (paymentMethod == PosPaymentMethod.credit && cart.customerId != null)
            ? 'خصم من رصيد العميل الآجل'
            : 'صرف نقدي من الدرج';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(false),
        },
        child: Dialog(
          backgroundColor: colors.panel,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: colors.rose.tintBorder, width: 1.5),
          ),
          child: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(
                    color: colors.rose.tintBg,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(10),
                    ),
                    border:
                        Border(bottom: BorderSide(color: colors.rose.tintBorder)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.assignment_return_rounded,
                        size: 20,
                        color: colors.rose.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'تأكيد اعتماد مرتجع العميل',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colors.rose.primary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(false),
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
                      _SummaryRow(
                        label: 'المرجع:',
                        value: cart.linkedSaleReceiptCode != null
                            ? 'مربوط بالفاتورة ${cart.linkedSaleReceiptCode}'
                            : 'مرتجع حر بدون فاتورة',
                        highlightColor: cart.linkedSaleReceiptCode != null
                            ? colors.blue.primary
                            : colors.textSecondary,
                      ),
                      _SummaryRow(
                        label: 'العميل:',
                        value: cart.customerName,
                      ),
                      _SummaryRow(
                        label: 'عدد الأصناف / القطع:',
                        value:
                            '${cart.lines.length} صنف • ${WatadProduct.formatNumber(cart.totalPiecesCount, decimals: cart.totalPiecesCount % 1 == 0 ? 0 : 2)} وحدة',
                      ),
                      _SummaryRow(
                        label: 'سبب الإرجاع:',
                        value: cart.returnReason,
                      ),
                      _SummaryRow(
                        label: 'طريقة الاسترداد:',
                        value: refundMethodLabel,
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.rose.tintBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.rose.tintBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'إجمالي المبلغ المسترد:',
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colors.textPrimary,
                              ),
                            ),
                            Text(
                              '${WatadProduct.formatNumber(cart.netTotal)} ج.م',
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: colors.rose.primary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(false),
                            child: const Text('تراجع (Esc)'),
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            autofocus: true,
                            onPressed: () => Navigator.of(context).pop(true),
                            icon: const Icon(Icons.check_circle_outline, size: 17),
                            label: const Text('تأكيد وصرف المبلغ (Enter)'),
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.rose.primary,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlightColor,
  });

  final String label;
  final String value;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            label,
            style: textTheme.labelMedium?.copyWith(color: colors.textSecondary),
          ),
          const Spacer(),
          Text(
            value,
            style: textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: highlightColor ?? colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal triggered by `F5` in Return Mode to recall a completed Sale Receipt
/// and load its remaining returnable items at their exact original prices.
class PosRecallReceiptForReturnDialog extends ConsumerStatefulWidget {
  const PosRecallReceiptForReturnDialog({super.key});

  static Future<PosTransaction?> show(BuildContext context) {
    return showDialog<PosTransaction>(
      context: context,
      builder: (_) => const PosRecallReceiptForReturnDialog(),
    );
  }

  @override
  ConsumerState<PosRecallReceiptForReturnDialog> createState() =>
      _PosRecallReceiptForReturnDialogState();
}

class _PosRecallReceiptForReturnDialogState
    extends ConsumerState<PosRecallReceiptForReturnDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  int _selectedIdx = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<PosTransaction> _filterReceipts(List<PosTransaction> all) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final numericDigits = q.replaceAll(RegExp(r'\D'), '');
    final returnables =
        all.where((t) => t.mode == PosMode.sale && t.hasReturnableItems);
    if (q.isEmpty) return returnables.take(25).toList();
    return returnables.where((t) {
      if (t.code.toLowerCase().contains(q)) return true;
      if (numericDigits.isNotEmpty &&
          t.sequenceNumber.toString() == numericDigits) {
        return true;
      }
      if (t.customerName.toLowerCase().contains(q)) return true;
      if (t.cashierName.toLowerCase().contains(q)) return true;
      if (t.lines.any((l) => l.productName.toLowerCase().contains(q))) {
        return true;
      }
      return false;
    }).take(25).toList();
  }

  String _fmtDateTime(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final all = ref.watch(posTransactionsProvider);
    final matches = _filterReceipts(all);
    final safeIdx =
        matches.isEmpty ? 0 : _selectedIdx.clamp(0, matches.length - 1);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () {
            if (matches.isEmpty) return;
            setState(() => _selectedIdx = (safeIdx + 1) % matches.length);
          },
          const SingleActivator(LogicalKeyboardKey.arrowUp): () {
            if (matches.isEmpty) return;
            setState(() =>
                _selectedIdx = safeIdx == 0 ? matches.length - 1 : safeIdx - 1);
          },
        },
        child: Dialog(
          backgroundColor: colors.panel,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: colors.borderStrong, width: 1),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 660, maxHeight: 540),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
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
                        Icons.receipt_long_outlined,
                        size: 20,
                        color: colors.rose.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'استدعاء فاتورة مبيعات للمرتجع (F5)',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colors.textPrimary,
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
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: TextField(
                    controller: _searchCtrl,
                    focusNode: _searchFocus,
                    onChanged: (_) => setState(() => _selectedIdx = 0),
                    onSubmitted: (_) {
                      if (matches.isNotEmpty) {
                        Navigator.of(context).pop(matches[safeIdx]);
                      }
                    },
                    decoration: const InputDecoration(
                      hintText:
                          'ابحث برقم الفاتورة (مثل POS000000001 أو 1) أو العميل أو الصنف...',
                      prefixIcon: Icon(Icons.search_rounded, size: 19),
                    ),
                  ),
                ),
                Flexible(
                  child: matches.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: Text(
                              'لا توجد فواتير مبيعات متاحة للإرجاع مطابقة للبحث.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                          itemCount: matches.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final tx = matches[idx];
                            final selected = idx == safeIdx;
                            final totalRemQty = tx.lines.fold<double>(
                              0.0,
                              (s, l) => s + tx.remainingReturnableQtyForLine(l),
                            );
                            return InkWell(
                              onTap: () => Navigator.of(context).pop(tx),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? colors.rose.tintBg
                                      : colors.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: selected
                                        ? colors.rose.primary
                                        : colors.border,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                tx.code,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                  color: colors.blue.primary,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                tx.customerName,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: colors.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: colors.emerald.tintBg,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  'متاح للإرجاع: ${WatadProduct.formatNumber(totalRemQty, decimals: totalRemQty % 1 == 0 ? 0 : 2)} وحدة',
                                                  style: textTheme.labelSmall
                                                      ?.copyWith(
                                                    fontSize: 10,
                                                    color:
                                                        colors.emerald.primary,
                                                    fontWeight: FontWeight.w700,
                                                    fontFeatures: const [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${_fmtDateTime(tx.timestamp)} • الكاشير: ${tx.cashierName} • ${tx.lines.map((l) => l.productName).take(2).join('، ')}${tx.lines.length > 2 ? ' ...' : ''}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: colors.textSecondary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '${WatadProduct.formatNumber(tx.netTotal)} ج.م',
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: colors.textPrimary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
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
