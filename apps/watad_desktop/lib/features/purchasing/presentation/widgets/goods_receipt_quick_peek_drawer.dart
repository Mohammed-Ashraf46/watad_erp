import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/models/audit_models.dart';
import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../../audit/providers/audit_log_provider.dart';
import '../../../products/models/product_models.dart';
import '../../models/goods_receipt_models.dart';

/// Slide-over Quick Peek Drawer (`480px`, solid matte, `Esc` to close)
/// for [GoodsReceiptNote], fully responsive to [blindReceivingMode].
class GoodsReceiptQuickPeekDrawer extends ConsumerWidget {
  const GoodsReceiptQuickPeekDrawer({
    super.key,
    required this.grn,
    required this.blindReceivingMode,
    required this.onClose,
    required this.onEdit,
    required this.onConvertToInvoice,
    required this.onCancelGrn,
    required this.onOpenPurchaseOrder,
    required this.onOpenPurchaseInvoice,
  });

  final GoodsReceiptNote grn;
  final bool blindReceivingMode;
  final VoidCallback onClose;
  final VoidCallback onEdit;
  final VoidCallback onConvertToInvoice;
  final VoidCallback onCancelGrn;
  final ValueChanged<String> onOpenPurchaseOrder;
  final ValueChanged<String> onOpenPurchaseInvoice;

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  WatadSemanticPalette _statusPalette(
    WatadColors colors,
    GoodsReceiptStatus status,
  ) {
    return switch (status) {
      GoodsReceiptStatus.draft => colors.teal,
      GoodsReceiptStatus.posted => colors.blue,
      GoodsReceiptStatus.partiallyInvoiced => colors.amber,
      GoodsReceiptStatus.invoiced => colors.emerald,
      GoodsReceiptStatus.cancelled => colors.rose,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final statusPalette = _statusPalette(colors, grn.status);
    final auditEvents = ref.watch(
      entityAuditEventsProvider(
        (entityType: 'goods_receipt', entityId: grn.id),
      ),
    );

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
                            label: grn.code,
                            palette: colors.indigo,
                          ),
                          const SizedBox(width: 6),
                          AuditTagPill(
                            label: grn.origin.labelAr,
                            palette: grn.origin == GoodsReceiptOrigin.manualGrn
                                ? colors.teal
                                : colors.blue,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: AuditTagPill(
                              label: grn.status.labelAr,
                              palette: statusPalette,
                            ),
                          ),
                          const SizedBox(width: 6),
                          WatadAuditHistoryButton(
                            module: AuditModule.inventory,
                            entityType: 'goods_receipt',
                            entityId: grn.id,
                            entityCode: grn.code,
                            entityTitle:
                                'سند توريد ${grn.code} - ${grn.supplierNameSnapshot}',
                          ),
                          IconButton(
                            onPressed: onClose,
                            icon: const Icon(Icons.close, size: 18),
                            tooltip: 'إغلاق (Esc)',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        grn.supplierNameSnapshot,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (grn.status == GoodsReceiptStatus.draft)
                            FilledButton.icon(
                              onPressed: onEdit,
                              icon: const Icon(Icons.edit_outlined, size: 14),
                              label: const Text('تعديل المسودة'),
                            ),
                          if (grn.hasPendingInvoiceQty)
                            FilledButton.icon(
                              onPressed: onConvertToInvoice,
                              icon: const Icon(
                                Icons.receipt_long_outlined,
                                size: 14,
                              ),
                              label: const Text('تحويل لفاتورة شراء'),
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.emerald.primary,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          if (grn.status == GoodsReceiptStatus.posted)
                            OutlinedButton.icon(
                              onPressed: onCancelGrn,
                              icon: Icon(
                                Icons.cancel_outlined,
                                size: 14,
                                color: colors.rose.primary,
                              ),
                              label: Text(
                                'إلغاء السند',
                                style: TextStyle(color: colors.rose.primary),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Body
                Expanded(
                  child: RepaintBoundary(
                    child: ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        // Interactive Document Chain
                        Container(
                          padding: EdgeInsets.all(spacing.md),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(
                              spacing.borderRadius,
                            ),
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'سلسلة المستندات',
                                style: textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  for (var i = 0;
                                      i < grn.linkedPurchaseOrderIds.length;
                                      i++) ...[
                                    InkWell(
                                      onTap: () => onOpenPurchaseOrder(
                                        grn.linkedPurchaseOrderIds[i],
                                      ),
                                      borderRadius: BorderRadius.circular(5),
                                      child: AuditTagPill(
                                        label: i <
                                                grn.linkedPurchaseOrderCodes
                                                    .length
                                            ? grn.linkedPurchaseOrderCodes[i]
                                            : 'أمر شراء',
                                        palette: colors.blue,
                                        icon: Icons.open_in_new_rounded,
                                      ),
                                    ),
                                    Icon(
                                      Icons.arrow_back_rounded,
                                      size: 14,
                                      color: colors.textMuted,
                                    ),
                                  ],
                                  AuditTagPill(
                                    label: grn.code,
                                    palette: colors.teal,
                                    icon: Icons.inventory_2_outlined,
                                  ),
                                  for (var i = 0;
                                      i < grn.linkedInvoiceIds.length;
                                      i++) ...[
                                    Icon(
                                      Icons.arrow_back_rounded,
                                      size: 14,
                                      color: colors.textMuted,
                                    ),
                                    InkWell(
                                      onTap: () => onOpenPurchaseInvoice(
                                        grn.linkedInvoiceIds[i],
                                      ),
                                      borderRadius: BorderRadius.circular(5),
                                      child: AuditTagPill(
                                        label: i < grn.linkedInvoiceCodes.length
                                            ? grn.linkedInvoiceCodes[i]
                                            : 'فاتورة شراء',
                                        palette: colors.indigo,
                                        icon: Icons.open_in_new_rounded,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Door Logistics Card
                        Container(
                          padding: EdgeInsets.all(spacing.md),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(
                              spacing.borderRadius,
                            ),
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (blindReceivingMode) ...[
                                AuditTagPill(
                                  label: 'وضع أمين المخزن (الأسعار مخفية)',
                                  palette: colors.indigo,
                                  icon: Icons.visibility_off_outlined,
                                ),
                                const SizedBox(height: 8),
                              ],
                              _PairRow(
                                'المخزن المستلم',
                                grn.warehouseNameSnapshot,
                              ),
                              _PairRow(
                                'تاريخ الاستلام',
                                _fmtDate(grn.receiptDate),
                              ),
                              _PairRow(
                                'بوليصة المندوب',
                                grn.deliveryNoteNumber ?? '—',
                              ),
                              if ((grn.driverOrVehicleNote ?? '').isNotEmpty)
                                _PairRow(
                                  'السائق / المندوب',
                                  grn.driverOrVehicleNote!,
                                ),
                              _PairRow(
                                'نسبة الفوترة',
                                '${(grn.invoicingProgress * 100).toStringAsFixed(0)}%',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Line Items
                        Text(
                          'تفاصيل الأصناف المستلمة (${grn.linesCount})',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final line in grn.lines) ...[
                          _GrnLineCard(
                            line: line,
                            blindReceivingMode: blindReceivingMode,
                          ),
                          const SizedBox(height: 8),
                        ],

                        // Provisional Financial Summary (Hidden in Blind Mode)
                        if (!blindReceivingMode) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: EdgeInsets.all(spacing.md),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(
                                spacing.borderRadius,
                              ),
                              border: Border.all(color: colors.border),
                            ),
                            child: _PairRow(
                              'القيمة التقديرية المؤقتة (GRNI)',
                              '${WatadProduct.formatNumber(grn.provisionalNetTotal)} ج.م',
                              isBold: true,
                            ),
                          ),
                        ],

                        if (grn.notes.trim().isNotEmpty ||
                            (grn.cancellationReason ?? '')
                                .trim()
                                .isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: EdgeInsets.all(spacing.md),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(
                                spacing.borderRadius,
                              ),
                              border: Border.all(color: colors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (grn.notes.trim().isNotEmpty)
                                  Text(
                                    'ملاحظات: ${grn.notes}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                if ((grn.cancellationReason ?? '')
                                    .trim()
                                    .isNotEmpty)
                                  Text(
                                    'سبب الإلغاء: ${grn.cancellationReason}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.rose.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],

                        // Live Audit Preview
                        const SizedBox(height: 12),
                        Container(
                          padding: EdgeInsets.all(spacing.md),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(
                              spacing.borderRadius,
                            ),
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'سجل الرقابة (${auditEvents.length})',
                                      style: textTheme.titleSmall,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () =>
                                        showWatadAuditTimelineDrawer(
                                      context,
                                      module: AuditModule.inventory,
                                      entityType: 'goods_receipt',
                                      entityId: grn.id,
                                      entityCode: grn.code,
                                      entityTitle:
                                          'سند توريد ${grn.code} - ${grn.supplierNameSnapshot}',
                                    ),
                                    icon: const Icon(
                                      Icons.history_rounded,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'فتح السجل',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ],
                              ),
                              if (auditEvents.isEmpty)
                                Text(
                                  'لا توجد أحداث مسجلة بعد لهذا السند.',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colors.textMuted,
                                  ),
                                )
                              else
                                for (final ev in auditEvents.take(4))
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      '${formatAuditTimestamp(ev.timestamp)} • ${ev.summaryAr} (${ev.actorName})',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: colors.textSecondary,
                                        ),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PairRow extends StatelessWidget {
  const _PairRow(this.label, this.value, {this.isBold = false});

  final String label;
  final String value;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              color: colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _GrnLineCard extends StatelessWidget {
  const _GrnLineCard({
    required this.line,
    required this.blindReceivingMode,
  });

  final GoodsReceiptLine line;
  final bool blindReceivingMode;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  line.productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!blindReceivingMode) ...[
                const SizedBox(width: 6),
                Text(
                  '${WatadProduct.formatNumber(line.provisionalLineTotal)} ج.م',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AuditTagPill(label: line.productCode, palette: colors.blue),
              AuditTagPill(
                label:
                    'مقبول: ${line.receivedQty.toStringAsFixed(0)} ${line.unitName}',
                palette: colors.indigo,
              ),
              if (line.bonusQty > 0)
                AuditTagPill(
                  label: '+${line.bonusQty.toStringAsFixed(0)} بونص',
                  palette: colors.teal,
                ),
              if (line.rejectedQty > 0)
                AuditTagPill(
                  label: 'مرفوض بالباب: ${line.rejectedQty.toStringAsFixed(0)}',
                  palette: colors.rose,
                ),
              if (line.expiryDate != null)
                AuditTagPill(
                  label:
                      'صلاحية: ${line.expiryDate!.year}-${line.expiryDate!.month.toString().padLeft(2, '0')}-${line.expiryDate!.day.toString().padLeft(2, '0')}',
                  palette: colors.amber,
                ),
              if ((line.batchNumber ?? '').isNotEmpty)
                AuditTagPill(
                  label: 'تشغيلة: ${line.batchNumber}',
                  palette: colors.blue,
                ),
            ],
          ),
          if (line.rejectedQty > 0 && (line.rejectionReason ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                'سبب الرفض: ${line.rejectionReason}',
                style: TextStyle(
                  fontSize: 11,
                  color: colors.rose.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: line.invoicingProgress,
                    minHeight: 4,
                    backgroundColor: colors.canvas,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      line.isFullyInvoiced
                          ? colors.emerald.primary
                          : colors.amber.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                line.isFullyInvoiced
                    ? 'مفوتر بالكامل'
                    : 'متبقي للفوترة: ${line.remainingToInvoiceQty.toStringAsFixed(0)}',
                style: TextStyle(
                  fontSize: 10.5,
                  color: line.isFullyInvoiced
                      ? colors.emerald.primary
                      : colors.amber.primary,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
