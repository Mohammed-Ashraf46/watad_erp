import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../products/models/product_models.dart';
import '../../models/purchase_order_models.dart';
import '../../providers/purchase_orders_provider.dart';

/// Multi-PO Pull Dialog allowing the user to select one or multiple open
/// Purchase Orders for the same supplier and import remaining unreceived lines.
class ImportPurchaseOrdersDialog extends ConsumerStatefulWidget {
  const ImportPurchaseOrdersDialog({
    super.key,
    required this.supplierId,
    required this.supplierName,
    this.alreadyImportedPoIds = const <String>{},
  });

  final String supplierId;
  final String supplierName;
  final Set<String> alreadyImportedPoIds;

  @override
  ConsumerState<ImportPurchaseOrdersDialog> createState() =>
      _ImportPurchaseOrdersDialogState();
}

class _ImportPurchaseOrdersDialogState
    extends ConsumerState<ImportPurchaseOrdersDialog> {
  final Set<String> _selectedIds = {};

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final allOrders = ref.watch(purchaseOrdersProvider).orders;

    final eligible = allOrders.where((po) {
      if (po.supplierId != widget.supplierId) return false;
      if (!po.isOpen) return false;
      if (widget.alreadyImportedPoIds.contains(po.id)) return false;
      return po.lines.any((l) => l.remainingQty > 0.0001);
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
                Icons.playlist_add_check_rounded,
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
                    'استيراد من أوامر الشراء المفتوحة',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'المورد: ${widget.supplierName} (يمكن تحديد أكثر من أمر لفاتورة مجمعة)',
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
          width: 640,
          height: 380,
          child: eligible.isEmpty
              ? Center(
                  child: Text(
                    'لا توجد أوامر شراء مفتوحة متبقية للاستيراد لهذا المورد.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: eligible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final po = eligible[index];
                    final isSelected = _selectedIds.contains(po.id);
                    final remainingLines = po.lines
                        .where((l) => l.remainingQty > 0.0001)
                        .toList();
                    final remainingUnits = remainingLines.fold(
                      0.0,
                      (sum, l) => sum + l.remainingQty,
                    );
                    final remainingEstValue = remainingLines.fold(0.0, (sum, l) {
                      final paidRem = math.max(0.0, l.orderedQty - l.receivedQty);
                      final unitNet =
                          l.orderedQty > 0 ? l.netTotal / l.orderedQty : l.unitCost;
                      return sum + (paidRem * unitNet);
                    });

                    return InkWell(
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _selectedIds.remove(po.id);
                          } else {
                            _selectedIds.add(po.id);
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
                                    _selectedIds.add(po.id);
                                  } else {
                                    _selectedIds.remove(po.id);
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
                                        label: po.code,
                                        palette: colors.indigo,
                                      ),
                                      const SizedBox(width: 6),
                                      AuditTagPill(
                                        label: po.status.labelAr,
                                        palette: po.status ==
                                                PurchaseOrderStatus
                                                    .partiallyReceived
                                            ? colors.amber
                                            : colors.blue,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${_fmtDate(po.orderDate)} · ${po.warehouseNameSnapshot}',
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
                                      const SizedBox(width: 8),
                                      Text(
                                        '${WatadProduct.formatNumber(remainingEstValue)} ج.م',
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
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'متبقي ${remainingLines.length} صنف (${remainingUnits.toStringAsFixed(remainingUnits % 1 == 0 ? 0 : 1)} وحدة): '
                                    '${remainingLines.take(3).map((l) => l.productName).join("، ")}'
                                    '${remainingLines.length > 3 ? " ..." : ""}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: colors.textSecondary,
                                    ),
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
                        .where((p) => _selectedIds.contains(p.id))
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
