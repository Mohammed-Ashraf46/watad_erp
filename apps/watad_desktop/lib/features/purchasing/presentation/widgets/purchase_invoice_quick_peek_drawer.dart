import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../../src/workspace/workspace_notifier.dart';
import '../../../audit/models/audit_models.dart';
import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../../audit/providers/audit_log_provider.dart';
import '../../../printing/providers/print_providers.dart';
import '../../../products/models/product_models.dart';
import '../../../products/providers/products_provider.dart';
import '../../models/purchase_invoice_models.dart';

/// Slide-over Quick Peek Drawer (`480px`, solid matte, `Esc` to close)
/// showing full Purchase Invoice identity, Document Chain, Paper Reconciliation,
/// line items with piece net cost & margin, financial summary, and live audit log.
class PurchaseInvoiceQuickPeekDrawer extends ConsumerWidget {
  const PurchaseInvoiceQuickPeekDrawer({
    super.key,
    required this.invoice,
    required this.onClose,
    required this.onEdit,
    required this.onRecordPayment,
    required this.onCancelInvoice,
    required this.onOpenPurchaseOrder,
  });

  final PurchaseInvoice invoice;
  final VoidCallback onClose;
  final VoidCallback onEdit;
  final VoidCallback onRecordPayment;
  final VoidCallback onCancelInvoice;
  final ValueChanged<String> onOpenPurchaseOrder;

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  WatadSemanticPalette _statusPalette(
    WatadColors colors,
    PurchaseInvoiceStatus status,
  ) {
    return switch (status) {
      PurchaseInvoiceStatus.draft => colors.teal,
      PurchaseInvoiceStatus.posted => colors.emerald,
      PurchaseInvoiceStatus.cancelled => colors.rose,
    };
  }

  WatadSemanticPalette _paymentPalette(
    WatadColors colors,
    PurchasePaymentStatus status,
  ) {
    return switch (status) {
      PurchasePaymentStatus.paid => colors.emerald,
      PurchasePaymentStatus.partiallyPaid => colors.blue,
      PurchasePaymentStatus.unpaid => colors.amber,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final statusPalette = _statusPalette(colors, invoice.status);
    final payPalette = _paymentPalette(colors, invoice.paymentStatus);
    final auditEvents = ref.watch(
      entityAuditEventsProvider(
        (entityType: 'purchase_invoice', entityId: invoice.id),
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
                    border: Border(
                      bottom: BorderSide(color: colors.border, width: 1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AuditTagPill(
                            label: invoice.code,
                            palette: colors.indigo,
                          ),
                          const SizedBox(width: 6),
                          AuditTagPill(
                            label: invoice.status.labelAr,
                            palette: statusPalette,
                          ),
                          if (invoice.status == PurchaseInvoiceStatus.posted) ...[
                            const SizedBox(width: 6),
                            AuditTagPill(
                              label: invoice.paymentStatus.labelAr,
                              palette: payPalette,
                            ),
                          ],
                          const Spacer(),
                          WatadAuditHistoryButton(
                            module: AuditModule.purchasing,
                            entityType: 'purchase_invoice',
                            entityId: invoice.id,
                            entityCode: invoice.code,
                            entityTitle:
                                'فاتورة شراء ${invoice.code} - ${invoice.supplierNameSnapshot}',
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: onClose,
                            icon: const Icon(Icons.close, size: 18),
                            tooltip: 'إغلاق (Esc)',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        invoice.supplierNameSnapshot,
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
                          if (invoice.status == PurchaseInvoiceStatus.draft)
                            FilledButton.icon(
                              onPressed: onEdit,
                              icon: const Icon(Icons.edit_outlined, size: 14),
                              label: const Text('تعديل المسودة'),
                            ),
                          if (invoice.status == PurchaseInvoiceStatus.posted &&
                              invoice.remainingDue > 0.01)
                            FilledButton.icon(
                              onPressed: onRecordPayment,
                              icon: const Icon(
                                Icons.payments_outlined,
                                size: 14,
                              ),
                              label: const Text('تسجيل دفعة سداد'),
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.emerald.primary,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          if (invoice.status == PurchaseInvoiceStatus.posted &&
                              invoice.hasReturnableLines)
                            OutlinedButton.icon(
                              onPressed: () {
                                onClose();
                                ref
                                    .read(workspaceProvider.notifier)
                                    .openPurchaseReturnEditorTab(
                                      sourceInvoiceId: invoice.id,
                                      titleOverride: 'مرتجع ${invoice.code}',
                                    );
                              },
                              icon: Icon(
                                Icons.assignment_return_outlined,
                                size: 14,
                                color: colors.amber.primary,
                              ),
                              label: const Text('عمل مرتجع للمورد'),
                            ),
                          if (invoice.status == PurchaseInvoiceStatus.posted)
                            OutlinedButton.icon(
                              onPressed: onCancelInvoice,
                              icon: Icon(
                                Icons.cancel_outlined,
                                size: 14,
                                color: colors.rose.primary,
                              ),
                              label: Text(
                                'إلغاء',
                                style: TextStyle(color: colors.rose.primary),
                              ),
                            ),
                          if (invoice.lines.isNotEmpty)
                            OutlinedButton.icon(
                              onPressed: () {
                                final allProds =
                                    ref.read(productsProvider).products;
                                ref
                                    .read(printQueueProvider.notifier)
                                    .loadFromPurchaseInvoice(
                                      invoice,
                                      allProds,
                                      onlyPriceChanged: true,
                                    );
                                onClose();
                                ref
                                    .read(workspaceProvider.notifier)
                                    .openPrintStudioTab();
                              },
                              icon: const Icon(Icons.print_outlined, size: 14),
                              label: const Text('طباعة تيكت تغيير الأسعار'),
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
                        // Interactive Document Chain Bar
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
                                  if (invoice.linkedPurchaseOrderIds.isNotEmpty)
                                    for (var i = 0;
                                        i <
                                            invoice
                                                .linkedPurchaseOrderIds.length;
                                        i++) ...[
                                      InkWell(
                                        onTap: () => onOpenPurchaseOrder(
                                          invoice.linkedPurchaseOrderIds[i],
                                        ),
                                        splashFactory: NoSplash.splashFactory,
                                        borderRadius: BorderRadius.circular(5),
                                        child: AuditTagPill(
                                          label: i <
                                                  invoice
                                                      .linkedPurchaseOrderCodes
                                                      .length
                                              ? invoice
                                                  .linkedPurchaseOrderCodes[i]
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
                                  if (invoice.linkedGrnIds.isNotEmpty)
                                    for (var i = 0;
                                        i < invoice.linkedGrnIds.length;
                                        i++) ...[
                                      InkWell(
                                        onTap: () => ref
                                            .read(workspaceProvider.notifier)
                                            .openGoodsReceiptEditorTab(
                                              grnId: invoice.linkedGrnIds[i],
                                            ),
                                        splashFactory: NoSplash.splashFactory,
                                        borderRadius: BorderRadius.circular(5),
                                        child: AuditTagPill(
                                          label: i <
                                                  invoice.linkedGrnCodes.length
                                              ? invoice.linkedGrnCodes[i]
                                              : 'سند توريد',
                                          palette: colors.teal,
                                          icon: Icons.open_in_new_rounded,
                                        ),
                                      ),
                                      Icon(
                                        Icons.arrow_back_rounded,
                                        size: 14,
                                        color: colors.textMuted,
                                      ),
                                    ]
                                  else if (invoice.autoGrnCode != null) ...[
                                    AuditTagPill(
                                      label:
                                          'توريد تلقائي ${invoice.autoGrnCode}',
                                      palette: colors.teal,
                                      icon: Icons.inventory_2_outlined,
                                    ),
                                    Icon(
                                      Icons.arrow_back_rounded,
                                      size: 14,
                                      color: colors.textMuted,
                                    ),
                                  ],
                                  AuditTagPill(
                                    label: invoice.code,
                                    palette: colors.indigo,
                                    icon: Icons.receipt_long_outlined,
                                  ),
                                  if (invoice.linkedReturnIds.isNotEmpty)
                                    for (var i = 0;
                                        i < invoice.linkedReturnIds.length;
                                        i++) ...[
                                      Icon(
                                        Icons.arrow_back_rounded,
                                        size: 14,
                                        color: colors.textMuted,
                                      ),
                                      InkWell(
                                        onTap: () => ref
                                            .read(workspaceProvider.notifier)
                                            .openPurchaseReturnEditorTab(
                                              returnId:
                                                  invoice.linkedReturnIds[i],
                                              titleOverride: i <
                                                      invoice.linkedReturnCodes
                                                          .length
                                                  ? 'مرتجع ${invoice.linkedReturnCodes[i]}'
                                                  : 'مرتجع مورد',
                                            ),
                                        splashFactory: NoSplash.splashFactory,
                                        borderRadius: BorderRadius.circular(5),
                                        child: AuditTagPill(
                                          label: i <
                                                  invoice
                                                      .linkedReturnCodes.length
                                              ? invoice.linkedReturnCodes[i]
                                              : 'مرتجع مورد',
                                          palette: colors.amber,
                                          icon: Icons.assignment_return_outlined,
                                        ),
                                      ),
                                    ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Supplier, Logistics & Paper Reconciliation Card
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
                              _InfoPair(
                                'المخزن المستلم',
                                invoice.warehouseNameSnapshot,
                              ),
                              _InfoPair(
                                'تاريخ الفاتورة',
                                _fmtDate(invoice.invoiceDate),
                              ),
                              if (invoice.dueDate != null)
                                _InfoPair(
                                  'تاريخ الاستحقاق',
                                  '${_fmtDate(invoice.dueDate!)}${invoice.isPaymentOverdue ? " (متأخرة ${invoice.overdueDays} يوم)" : ""}',
                                  valueColor: invoice.isPaymentOverdue
                                      ? colors.rose.primary
                                      : null,
                                ),
                              _InfoPair(
                                'طريقة السداد',
                                invoice.paymentMethod ==
                                        PurchasePaymentMethod.cash
                                    ? 'نقدي'
                                    : 'آجل',
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: invoice.paymentProgress,
                                  minHeight: 5,
                                  backgroundColor: colors.canvas,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    payPalette.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Line Items Section
                        Text(
                          'الأصناف المستلمة (${invoice.linesCount})',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final line in invoice.lines) ...[
                          _InvoiceLineCard(line: line),
                          const SizedBox(height: 8),
                        ],

                        // Financial Summary Box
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
                          child: Column(
                            children: [
                              _InfoPair(
                                'إجمالي البنود الصافي',
                                '${WatadProduct.formatNumber(invoice.linesSubtotal)} ج.م',
                              ),
                              if (invoice.headerDiscountAmount > 0)
                                _InfoPair(
                                  'خصم إضافي على الفاتورة',
                                  '-${WatadProduct.formatNumber(invoice.headerDiscountAmount)} ج.م',
                                  valueColor: colors.teal.primary,
                                ),
                              Divider(color: colors.border, height: 14),
                              _InfoPair(
                                'الصافي النهائي',
                                '${WatadProduct.formatNumber(invoice.netTotal)} ج.م',
                                isBold: true,
                              ),
                              _InfoPair(
                                'المسدد حتى الآن',
                                '${WatadProduct.formatNumber(invoice.paidAmount)} ج.م',
                                valueColor: colors.emerald.primary,
                              ),
                              _InfoPair(
                                'المتبقي المستحق',
                                '${WatadProduct.formatNumber(invoice.remainingDue)} ج.م',
                                valueColor: invoice.remainingDue > 0.01
                                    ? colors.amber.primary
                                    : colors.textMuted,
                                isBold: invoice.remainingDue > 0.01,
                              ),
                            ],
                          ),
                        ),

                        // Notes & Cancellation Reason
                        if (invoice.notes.trim().isNotEmpty ||
                            (invoice.cancellationReason ?? '')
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
                                if (invoice.notes.trim().isNotEmpty)
                                  Text(
                                    'ملاحظات: ${invoice.notes}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                if ((invoice.cancellationReason ?? '')
                                    .trim()
                                    .isNotEmpty)
                                  Text(
                                    'سبب الإلغاء: ${invoice.cancellationReason}',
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
                                      'سجل الرقابة والملاحظات (${auditEvents.length})',
                                      style: textTheme.titleSmall,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () =>
                                        showWatadAuditTimelineDrawer(
                                      context,
                                      module: AuditModule.purchasing,
                                      entityType: 'purchase_invoice',
                                      entityId: invoice.id,
                                      entityCode: invoice.code,
                                      entityTitle:
                                          'فاتورة شراء ${invoice.code} - ${invoice.supplierNameSnapshot}',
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
                                  'لا توجد أحداث مسجلة بعد لهذه الفاتورة.',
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

class _InfoPair extends StatelessWidget {
  const _InfoPair(
    this.label,
    this.value, {
    this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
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
              style: TextStyle(
                fontSize: 12,
                color: colors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              color: valueColor ?? colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _InvoiceLineCard extends StatelessWidget {
  const _InvoiceLineCard({required this.line});

  final PurchaseInvoiceLine line;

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
              const SizedBox(width: 6),
              Text(
                '${WatadProduct.formatNumber(line.lineNetTotal)} ج.م',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AuditTagPill(
                label: line.productCode,
                palette: colors.blue,
              ),
              AuditTagPill(
                label:
                    'مستلم: ${line.receivedQty.toStringAsFixed(line.receivedQty % 1 == 0 ? 0 : 2)} ${line.unitName}',
                palette: colors.indigo,
              ),
              if (line.bonusQty > 0)
                AuditTagPill(
                  label: '+${line.bonusQty.toStringAsFixed(0)} بونص',
                  palette: colors.teal,
                ),
              if (line.expiryDate != null)
                AuditTagPill(
                  label:
                      'صلاحية: ${line.expiryDate!.year}-${line.expiryDate!.month.toString().padLeft(2, '0')}-${line.expiryDate!.day.toString().padLeft(2, '0')}',
                  palette: colors.amber,
                ),
              if (line.isSellingBelowCost)
                AuditTagPill(
                  label: 'البيع أقل من التكلفة!',
                  palette: colors.rose,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'تكلفة الوحدة: ${WatadProduct.formatNumber(line.unitNetCost)} · صافي القطعة: ${WatadProduct.formatNumber(line.effectivePieceNetCost)} ج.م',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                'بيع: ${WatadProduct.formatNumber(line.sellingPrice)} (${line.profitMarginPercent.toStringAsFixed(1)}%)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: line.isSellingBelowCost
                      ? colors.rose.primary
                      : colors.emerald.primary,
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
