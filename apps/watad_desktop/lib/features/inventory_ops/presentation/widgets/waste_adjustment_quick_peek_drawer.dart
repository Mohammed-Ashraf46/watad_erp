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
/// for inspecting a Stock Waste / Damage Adjustment (`WST...`).
class WasteAdjustmentQuickPeekDrawer extends ConsumerWidget {
  const WasteAdjustmentQuickPeekDrawer({
    super.key,
    required this.adjustment,
    required this.onClose,
    this.onEditDraft,
    this.onDuplicate,
  });

  final WasteAdjustment adjustment;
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
    final isDraft = adjustment.status == WasteAdjustmentStatus.draft;
    final isCancelled = adjustment.status == WasteAdjustmentStatus.cancelled;
    final reasonPal = adjustment.defaultReason.colorKey.resolve(colors);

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
                            label: adjustment.code,
                            palette: colors.rose,
                          ),
                          const SizedBox(width: 6),
                          AuditTagPill(
                            label: adjustment.defaultReason.arabicLabel,
                            palette: reasonPal,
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
                                adjustment.status.labelAr,
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            )
                          else
                            AuditTagPill(
                              label: adjustment.status.labelAr,
                              palette:
                                  isCancelled ? colors.rose : colors.emerald,
                            ),
                          const Spacer(),
                          WatadAuditHistoryButton(
                            module: AuditModule.inventory,
                            entityType: 'waste_adjustment',
                            entityId: adjustment.id,
                            entityCode: adjustment.code,
                            entityTitle: 'تسوية هالك ${adjustment.code}',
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
                        adjustment.warehouseName,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'التاريخ: ${_fmtDate(adjustment.adjustmentDate)} • المنشئ: ${adjustment.createdBy}',
                        style: context.tabularStyle(
                          textTheme.labelSmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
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
                        if (adjustment.notes != null &&
                            adjustment.notes!.trim().isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: colors.border),
                            ),
                            child: Text(
                              'ملاحظات: ${adjustment.notes}',
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Text(
                          'الأصناف المخصومة (${adjustment.totalLines} صنف • ${_fmtQty(adjustment.totalQty)} وحدة)',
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
                              for (var i = 0; i < adjustment.lines.length; i++) ...[
                                () {
                                  final l = adjustment.lines[i];
                                  final lPal = l.reason.colorKey.resolve(colors);
                                  return Padding(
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
                                                l.productName,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 1.5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: lPal.tintBg,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        4,
                                                      ),
                                                      border: Border.all(
                                                        color: lPal.tintBorder,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      l.reason.arabicLabel,
                                                      style: textTheme
                                                          .labelSmall
                                                          ?.copyWith(
                                                        fontSize: 10,
                                                        color: lPal.primary,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  if (l.batchNumber != null &&
                                                      l.batchNumber!
                                                          .isNotEmpty)
                                                    Text(
                                                      'تشغيلة: ${l.batchNumber}',
                                                      style: context.tabularStyle(
                                                        textTheme.labelSmall
                                                            ?.copyWith(
                                                          color:
                                                              colors.textMuted,
                                                        ),
                                                      ),
                                                    ),
                                                  if (l.expiryDate != null)
                                                    Text(
                                                      'صلاحية: ${_fmtDate(l.expiryDate!)}',
                                                      style: context.tabularStyle(
                                                        textTheme.labelSmall
                                                            ?.copyWith(
                                                          color:
                                                              colors.textMuted,
                                                        ),
                                                      ),
                                                    ),
                                                ],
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
                                              '-${_fmtQty(l.quantity)} ${l.unitName}',
                                              style: context.tabularStyle(
                                                textTheme.bodySmall?.copyWith(
                                                  color: colors.rose.primary,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '${WatadProduct.formatNumber(l.lineCostTotal)} ج.م',
                                              style: context.tabularStyle(
                                                textTheme.labelSmall?.copyWith(
                                                  color: colors.rose.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                }(),
                                if (i + 1 < adjustment.lines.length)
                                  Divider(height: 1, color: colors.border),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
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
                                'إجمالي الخسارة بالتكلفة:',
                                style: textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${WatadProduct.formatNumber(adjustment.totalCostLoss)} ج.م',
                                style: context.tabularStyle(
                                  textTheme.titleSmall?.copyWith(
                                    color: colors.rose.primary,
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
                            label: const Text('تعديل المسودة والخصم'),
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
}
