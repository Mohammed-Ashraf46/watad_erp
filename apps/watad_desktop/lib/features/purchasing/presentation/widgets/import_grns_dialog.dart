import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../products/models/product_models.dart';
import '../../models/goods_receipt_models.dart';
import '../../providers/goods_receipts_provider.dart';

/// Multi-GRN Pull Dialog inside [PurchaseInvoiceEditorScreen] allowing the
/// buyer/accountant to consolidate one or more unbilled manual Goods Receipt
/// Notes into a single Purchase Invoice.
class ImportGrnsDialog extends ConsumerStatefulWidget {
  const ImportGrnsDialog({
    super.key,
    required this.supplierId,
    required this.supplierName,
    this.alreadyImportedGrnLineIds = const <String>{},
  });

  final String supplierId;
  final String supplierName;
  final Set<String> alreadyImportedGrnLineIds;

  @override
  ConsumerState<ImportGrnsDialog> createState() => _ImportGrnsDialogState();
}

class _ImportGrnsDialogState extends ConsumerState<ImportGrnsDialog> {
  final Set<String> _selectedIds = {};

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final allGrns = ref.watch(goodsReceiptsProvider);
    final isBlind =
        ref.watch(purchasingControlSettingsProvider).blindReceivingMode;

    final eligible = allGrns.where((grn) {
      if (grn.supplierId != widget.supplierId) return false;
      if (grn.origin != GoodsReceiptOrigin.manualGrn) return false;
      if (!grn.hasPendingInvoiceQty) return false;
      return grn.lines.any(
        (l) =>
            !widget.alreadyImportedGrnLineIds.contains(l.lineId) &&
            (l.remainingToInvoiceQty > 0.001 ||
                l.remainingToInvoiceBonus > 0.001),
      );
    }).toList(growable: false);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.borderStrong),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
        contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.indigo.tintBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.indigo.tintBorder),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                size: 18,
                color: colors.indigo.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'استيراد سندات التوريد إلى فاتورة الشراء',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'المورد: ${widget.supplierName} (لن يتكرر رصيد المخزن عند اعتماد الفاتورة)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 660,
          height: 380,
          child: eligible.isEmpty
              ? Center(
                  child: Text(
                    'لا توجد سندات توريد بانتظار الفوترة لهذا المورد.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: eligible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final grn = eligible[index];
                    final isSelected = _selectedIds.contains(grn.id);
                    final remLines = grn.lines
                        .where(
                          (l) =>
                              !widget.alreadyImportedGrnLineIds
                                  .contains(l.lineId) &&
                              (l.remainingToInvoiceQty > 0.001 ||
                                  l.remainingToInvoiceBonus > 0.001),
                        )
                        .toList();
                    final remUnits = remLines.fold(
                      0.0,
                      (sum, l) => sum + l.remainingToInvoiceQty,
                    );
                    final remProvisional = remLines.fold(
                      0.0,
                      (sum, l) =>
                          sum +
                          (l.remainingToInvoiceQty * l.provisionalUnitCost),
                    );

                    return InkWell(
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _selectedIds.remove(grn.id);
                          } else {
                            _selectedIds.add(grn.id);
                          }
                        });
                      },
                      splashFactory: NoSplash.splashFactory,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colors.indigo.tintBg.withValues(alpha: 0.45)
                              : colors.canvas,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected
                                ? colors.indigo.tintBorder
                                : colors.border,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              value: isSelected,
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    _selectedIds.add(grn.id);
                                  } else {
                                    _selectedIds.remove(grn.id);
                                  }
                                });
                              },
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      AuditTagPill(
                                        label: grn.code,
                                        palette: colors.teal,
                                      ),
                                      if (grn.deliveryNoteNumber != null) ...[
                                        const SizedBox(width: 6),
                                        AuditTagPill(
                                          label:
                                              'بوليصة: ${grn.deliveryNoteNumber}',
                                          palette: colors.blue,
                                        ),
                                      ],
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${_fmtDate(grn.receiptDate)} · ${grn.warehouseNameSnapshot}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: colors.textSecondary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (!isBlind) ...[
                                        const SizedBox(width: 8),
                                        Text(
                                          '${WatadProduct.formatNumber(remProvisional)} ج.م',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: colors.textPrimary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'غير مفوتر: ${remLines.length} صنف (${remUnits.toStringAsFixed(0)} وحدة)',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: colors.textSecondary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (grn.linkedPurchaseOrderCodes
                                          .isNotEmpty)
                                        AuditTagPill(
                                          label:
                                              grn.linkedPurchaseOrderCodes.first,
                                          palette: colors.indigo,
                                          fontSize: 10,
                                        ),
                                    ],
                                  ),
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
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton.icon(
            onPressed: _selectedIds.isEmpty
                ? null
                : () {
                    final selected = eligible
                        .where((g) => _selectedIds.contains(g.id))
                        .toList(growable: false);
                    Navigator.of(context).pop(selected);
                  },
            icon: const Icon(Icons.download_done_rounded, size: 16),
            label: Text('استيراد المحدد (${_selectedIds.length})'),
            style: FilledButton.styleFrom(
              backgroundColor: colors.indigo.primary,
              foregroundColor: Colors.white,
              splashFactory: NoSplash.splashFactory,
            ),
          ),
        ],
      ),
    );
  }
}
