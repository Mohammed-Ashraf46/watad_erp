import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../products/models/product_models.dart';
import '../../models/purchase_invoice_models.dart';
import '../../providers/purchase_invoices_provider.dart';

/// Modal picker to import an approved [PurchaseInvoice] with remaining
/// returnable quantities into a Purchase Return draft (`F3`).
class ImportPurchaseInvoiceForReturnDialog extends ConsumerStatefulWidget {
  const ImportPurchaseInvoiceForReturnDialog({
    super.key,
    this.initialSupplierId,
  });

  final String? initialSupplierId;

  static Future<PurchaseInvoice?> show(
    BuildContext context, {
    String? initialSupplierId,
  }) {
    return showDialog<PurchaseInvoice>(
      context: context,
      builder: (_) => ImportPurchaseInvoiceForReturnDialog(
        initialSupplierId: initialSupplierId,
      ),
    );
  }

  @override
  ConsumerState<ImportPurchaseInvoiceForReturnDialog> createState() =>
      _ImportPurchaseInvoiceForReturnDialogState();
}

class _ImportPurchaseInvoiceForReturnDialogState
    extends ConsumerState<ImportPurchaseInvoiceForReturnDialog> {
  final _searchCtrl = TextEditingController();
  late bool _filterBySupplier;

  @override
  void initState() {
    super.initState();
    _filterBySupplier = widget.initialSupplierId != null &&
        widget.initialSupplierId!.isNotEmpty;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final allInvoices = ref.watch(purchaseInvoicesProvider);
    final q = _searchCtrl.text.trim().toLowerCase();

    final candidates = allInvoices.where((inv) {
      if (inv.status != PurchaseInvoiceStatus.posted) return false;
      if (!inv.hasReturnableLines) return false;
      if (_filterBySupplier &&
          widget.initialSupplierId != null &&
          inv.supplierId != widget.initialSupplierId) {
        return false;
      }
      if (q.isEmpty) return true;
      return inv.code.toLowerCase().contains(q) ||
          inv.supplierNameSnapshot.toLowerCase().contains(q) ||
          (inv.supplierInvoiceNumber?.toLowerCase().contains(q) ?? false);
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: colors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.borderStrong),
        ),
        child: SizedBox(
          width: 720,
          height: 540,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                  border: Border(
                    bottom: BorderSide(color: colors.border),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 20,
                      color: colors.blue.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'سحب أصناف من فاتورة شراء معتمدة',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            'اختر فاتورة شراء لتحميل الأصناف المتبقية القابلة للإرجاع بأسعارها الفعلية',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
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

              // Search & Filter bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        autofocus: true,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText:
                              'ابحث برقم الفاتورة (PI...) أو اسم المورد أو رقم الفاتورة الورقية...',
                          prefixIcon: const Icon(Icons.search, size: 18),
                          isDense: true,
                          filled: true,
                          fillColor: colors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: colors.border),
                          ),
                        ),
                      ),
                    ),
                    if (widget.initialSupplierId != null &&
                        widget.initialSupplierId!.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      FilterChip(
                        selected: _filterBySupplier,
                        label: const Text('نفس المورد فقط'),
                        onSelected: (v) =>
                            setState(() => _filterBySupplier = v),
                      ),
                    ],
                  ],
                ),
              ),

              // List
              Expanded(
                child: candidates.isEmpty
                    ? Center(
                        child: Text(
                          'لا توجد فواتير شراء معتمدة بها كميات قابلة للإرجاع حالياً.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: candidates.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final inv = candidates[index];
                          final returnableLines = inv.lines
                              .where(
                                (l) =>
                                    l.remainingReturnableQty > 0.0001 ||
                                    l.remainingReturnableBonus > 0.0001,
                              )
                              .length;
                          return InkWell(
                            onTap: () => Navigator.of(context).pop(inv),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: colors.border),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.blue.tintBg,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: colors.blue.tintBorder,
                                      ),
                                    ),
                                    child: Text(
                                      inv.code,
                                      style: textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: colors.blue.primary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          inv.supplierNameSnapshot,
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: colors.textPrimary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${_fmtDate(inv.invoiceDate)} • ${inv.warehouseNameSnapshot} • $returnableLines صنف متاح للإرجاع',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: colors.textSecondary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${WatadProduct.formatNumber(inv.netTotal)} ج.م',
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: colors.textPrimary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        'سحب للمرتجع',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colors.blue.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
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
    );
  }
}
