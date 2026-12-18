import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/models/audit_models.dart';
import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../../products/models/product_models.dart';
import '../../models/inventory_ops_models.dart';

/// Slide-over Quick Peek Drawer (`480px`, solid matte, `Esc` to close)
/// for inspecting an Inter-Warehouse Transfer (`TRN...`).
class WarehouseTransferQuickPeekDrawer extends ConsumerWidget {
  const WarehouseTransferQuickPeekDrawer({
    super.key,
    required this.transfer,
    required this.onClose,
    this.onEditDraft,
    this.onDuplicate,
  });

  final WarehouseTransfer transfer;
  final VoidCallback onClose;
  final VoidCallback? onEditDraft;
  final VoidCallback? onDuplicate;

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _fmtQty(double v) => v % 1 == 0
      ? WatadProduct.formatNumber(v, decimals: 0)
      : WatadProduct.formatNumber(v, decimals: 2);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final isDraft = transfer.status == WarehouseTransferStatus.draft;
    final isCancelled = transfer.status == WarehouseTransferStatus.cancelled;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          color: colors.panel,
          child: Container(
            width: 480,
            decoration: BoxDecoration(
              color: colors.panel,
              border: BorderDirectional(
                start: BorderSide(color: colors.borderStrong, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(bottom: BorderSide(color: colors.border)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AuditTagPill(
                            label: transfer.code,
                            palette: colors.indigo,
                          ),
                          const SizedBox(width: 6),
                          if (isDraft)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: colors.panel,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: colors.borderStrong),
                              ),
                              child: Text(
                                transfer.status.labelAr,
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            )
                          else
                            AuditTagPill(
                              label: transfer.status.labelAr,
                              palette: isCancelled
                                  ? colors.rose
                                  : colors.emerald,
                            ),
                          const Spacer(),
                          WatadAuditHistoryButton(
                            module: AuditModule.inventory,
                            entityType: 'warehouse_transfer',
                            entityId: transfer.id,
                            entityCode: transfer.code,
                            entityTitle: 'تحويل مخزني ${transfer.code}',
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'إغلاق (Esc)',
                            onPressed: onClose,
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${transfer.sourceWarehouseName}  ←  ${transfer.destinationWarehouseName}',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'التاريخ: ${_fmtDate(transfer.transferDate)} • المنشئ: ${transfer.createdBy}',
                        style: context.tabularStyle(
                          textTheme.labelSmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Summary Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _kv(context, 'المخزن المرسل:', transfer.sourceWarehouseName),
                              _kv(
                                context,
                                'المخزن المستلم:',
                                transfer.destinationWarehouseName,
                              ),
                              if (transfer.referenceNumber != null &&
                                  transfer.referenceNumber!.trim().isNotEmpty)
                                _kv(
                                  context,
                                  'رقم المرجع:',
                                  transfer.referenceNumber!,
                                ),
                              if (transfer.postedBy != null)
                                _kv(context, 'معتمد الترحيل:', transfer.postedBy!),
                              if (transfer.notes != null &&
                                  transfer.notes!.trim().isNotEmpty)
                                _kv(context, 'ملاحظات:', transfer.notes!),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'الأصناف المحولة (${transfer.totalLines} صنف • ${_fmtQty(transfer.totalQty)} وحدة)',
                          style: context.tabularStyle(
                            textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < transfer.lines.length; i++) ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              transfer.lines[i].productName,
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              'كود ${transfer.lines[i].productCode} • تكلفة الوحدة: ${WatadProduct.formatNumber(transfer.lines[i].unitCostSnapshot)} ج.م',
                                              style: context.tabularStyle(
                                                textTheme.labelSmall?.copyWith(
                                                  color: colors.textMuted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            '${_fmtQty(transfer.lines[i].quantity)} ${transfer.lines[i].unitName}',
                                            style: context.tabularStyle(
                                              textTheme.bodySmall?.copyWith(
                                                color: colors.indigo.primary,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '${WatadProduct.formatNumber(transfer.lines[i].lineCostTotal)} ج.م',
                                            style: context.tabularStyle(
                                              textTheme.labelSmall?.copyWith(
                                                color: colors.textSecondary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (i + 1 < transfer.lines.length)
                                  Divider(height: 1, color: colors.border),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.indigo.tintBg,
                            borderRadius: BorderRadius.circular(8),
                            border:
                                Border.all(color: colors.indigo.tintBorder),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'إجمالي القيمة بالتكلفة:',
                                style: textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${WatadProduct.formatNumber(transfer.totalCostValue)} ج.م',
                                style: context.tabularStyle(
                                  textTheme.titleSmall?.copyWith(
                                    color: colors.indigo.primary,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Footer
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(top: BorderSide(color: colors.border)),
                  ),
                  child: Row(
                    children: [
                      if (isDraft && onEditDraft != null)
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: onEditDraft,
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('تعديل المسودة والترحيل'),
                          ),
                        )
                      else if (onEditDraft != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onEditDraft,
                            icon:
                                const Icon(Icons.visibility_outlined, size: 15),
                            label: const Text('فتح المستند'),
                          ),
                        ),
                      if (onDuplicate != null) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: onDuplicate,
                          icon: const Icon(Icons.copy_outlined, size: 15),
                          label: const Text('نسخ'),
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
    );
  }

  Widget _kv(BuildContext context, String label, String value) {
    final colors = context.watadColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11.5, color: colors.textMuted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: context.tabularStyle(
                const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
