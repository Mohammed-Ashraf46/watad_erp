import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/models/audit_models.dart';
import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../../audit/providers/audit_log_provider.dart';
import '../../../products/models/product_models.dart';
import '../../models/purchase_return_models.dart';
import '../../utils/purchase_return_engine.dart';

/// Slide-over Quick Peek Drawer (`480px`, solid matte, `Esc` to close)
/// showing Purchase Return identity, linked Purchase Invoice chip,
/// returned lines, financial summary, WhatsApp copy, and live audit log.
class PurchaseReturnQuickPeekDrawer extends ConsumerWidget {
  const PurchaseReturnQuickPeekDrawer({
    super.key,
    required this.purchaseReturn,
    required this.onClose,
    required this.onEdit,
    required this.onCancelReturn,
    this.onDeleteDraft,
    this.onOpenSourceInvoice,
    this.onCopyWhatsApp,
  });

  final PurchaseReturn purchaseReturn;
  final VoidCallback onClose;
  final VoidCallback onEdit;
  final VoidCallback onCancelReturn;
  final VoidCallback? onDeleteDraft;
  final ValueChanged<String>? onOpenSourceInvoice;
  final VoidCallback? onCopyWhatsApp;

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  WatadSemanticPalette _statusPalette(
    WatadColors colors,
    PurchaseReturnStatus status,
  ) {
    return switch (status) {
      PurchaseReturnStatus.draft => colors.teal,
      PurchaseReturnStatus.posted => colors.emerald,
      PurchaseReturnStatus.cancelled => colors.rose,
    };
  }

  WatadSemanticPalette _settlementPalette(
    WatadColors colors,
    PurchaseReturnSettlement settlement,
  ) {
    return switch (settlement) {
      PurchaseReturnSettlement.deductFromBalance => colors.blue,
      PurchaseReturnSettlement.cashRefund => colors.emerald,
      PurchaseReturnSettlement.bankRefund => colors.indigo,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final statusPalette = _statusPalette(colors, purchaseReturn.status);
    final settlePalette =
        _settlementPalette(colors, purchaseReturn.settlementMethod);
    final auditEvents = ref.watch(
      entityAuditEventsProvider(
        (entityType: 'purchase_return', entityId: purchaseReturn.id),
      ),
    );
    final totalPieces = purchaseReturn.lines.fold(
      0.0,
      (sum, l) => sum + l.totalBasePieces,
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
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: statusPalette.tintBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: statusPalette.tintBorder,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.assignment_return_outlined,
                          size: 18,
                          color: statusPalette.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  purchaseReturn.code,
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: colors.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                _BadgePill(
                                  label: purchaseReturn.status.labelAr,
                                  palette: statusPalette,
                                ),
                                _BadgePill(
                                  label:
                                      purchaseReturn.settlementMethod.labelAr,
                                  palette: settlePalette,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'تاريخ المرتجع: ${_fmtDate(purchaseReturn.returnDate)} • ${purchaseReturn.defaultReason.labelAr}',
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: onClose,
                        tooltip: 'إغلاق (Esc)',
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),

                // Body
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (purchaseReturn.status ==
                              PurchaseReturnStatus.cancelled &&
                          (purchaseReturn.cancellationReason?.isNotEmpty ??
                              false))
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.rose.tintBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: colors.rose.tintBorder),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.cancel_outlined,
                                size: 16,
                                color: colors.rose.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'سبب الإلغاء: ${purchaseReturn.cancellationReason}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.rose.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Identity & Source Invoice Card
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _InfoRow(
                              label: 'المورد',
                              value: purchaseReturn.supplierNameSnapshot,
                              bold: true,
                            ),
                            const SizedBox(height: 6),
                            _InfoRow(
                              label: 'المخزن المخصوم منه',
                              value: purchaseReturn.warehouseNameSnapshot,
                            ),
                            if (purchaseReturn.supplierCreditNoteNumber !=
                                    null &&
                                purchaseReturn
                                    .supplierCreditNoteNumber!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              _InfoRow(
                                label: 'رقم إشعار المورد',
                                value:
                                    purchaseReturn.supplierCreditNoteNumber!,
                                tabular: true,
                              ),
                            ],
                            if (purchaseReturn.linkedInvoiceCode != null &&
                                purchaseReturn
                                    .linkedInvoiceCode!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text(
                                    'فاتورة الشراء المرجعية:',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  InkWell(
                                    onTap: purchaseReturn.linkedInvoiceId !=
                                                null &&
                                            onOpenSourceInvoice != null
                                        ? () => onOpenSourceInvoice!(
                                              purchaseReturn.linkedInvoiceId!,
                                            )
                                        : null,
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.blue.tintBg,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: colors.blue.tintBorder,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.receipt_long_outlined,
                                            size: 13,
                                            color: colors.blue.primary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            purchaseReturn.linkedInvoiceCode!,
                                            style: textTheme.labelSmall?.copyWith(
                                              color: colors.blue.primary,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (purchaseReturn.notes.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'ملاحظات: ${purchaseReturn.notes}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            'الأصناف المرتجعة (${purchaseReturn.lines.length})',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'إجمالي القطع: ${WatadProduct.formatNumber(totalPieces)}',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      ...purchaseReturn.lines.map(
                        (line) => Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      line.productName,
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${WatadProduct.formatNumber(line.lineNetTotal)} ج.م',
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: colors.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      '${line.productCode} • ${line.unitName} × ${WatadProduct.formatNumber(line.returnQty)}'
                                      '${line.returnBonusQty > 0 ? " (+${WatadProduct.formatNumber(line.returnBonusQty)} بونص)" : ""}'
                                      ' @ ${WatadProduct.formatNumber(line.unitNetCost)} ج.م',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.textSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  _BadgePill(
                                    label: line.reason.labelAr,
                                    palette: colors.indigo,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),
                      // Financial summary
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.borderStrong),
                        ),
                        child: Column(
                          children: [
                            _InfoRow(
                              label: 'الإجمالي قبل الخصم',
                              value:
                                  '${WatadProduct.formatNumber(purchaseReturn.linesSubtotal)} ج.م',
                              tabular: true,
                            ),
                            if (purchaseReturn.headerDeductionAmount > 0) ...[
                              const SizedBox(height: 4),
                              _InfoRow(
                                label: 'خصم المرتجع',
                                value:
                                    '-${WatadProduct.formatNumber(purchaseReturn.headerDeductionAmount)} ج.م',
                                tabular: true,
                              ),
                            ],
                            const Divider(height: 14),
                            Row(
                              children: [
                                Text(
                                  'صافي قيمة المرتجع',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${WatadProduct.formatNumber(purchaseReturn.netTotal)} ج.م',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    color: colors.emerald.primary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            'سجل التدقيق (${auditEvents.length})',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          WatadAuditHistoryButton(
                            module: AuditModule.purchasing,
                            entityType: 'purchase_return',
                            entityId: purchaseReturn.id,
                            entityCode: purchaseReturn.code,
                            entityTitle: 'مرتجع ${purchaseReturn.code}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (auditEvents.isNotEmpty)
                        ...auditEvents.take(4).map(
                              (e) => Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: AuditTagPill(
                                        label: e.action.labelAr,
                                        palette: colors.indigo,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        e.summaryAr,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: colors.textPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ],
                  ),
                ),

                // Footer actions
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(
                      top: BorderSide(color: colors.border, width: 1),
                    ),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          final txt =
                              PurchaseReturnShareFormatter.formatForWhatsApp(
                            purchaseReturn,
                            includePrices: true,
                          );
                          Clipboard.setData(ClipboardData(text: txt));
                          onCopyWhatsApp?.call();
                        },
                        icon: const Icon(Icons.copy_outlined, size: 16),
                        label: const Text('نسخ ملخص واتساب'),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (purchaseReturn.status ==
                                  PurchaseReturnStatus.draft &&
                              onDeleteDraft != null) ...[
                            OutlinedButton(
                              onPressed: onDeleteDraft,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colors.rose.primary,
                              ),
                              child: const Text('حذف'),
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (purchaseReturn.status !=
                              PurchaseReturnStatus.cancelled) ...[
                            OutlinedButton(
                              onPressed: onCancelReturn,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colors.rose.primary,
                              ),
                              child: const Text('إلغاء المرتجع'),
                            ),
                            const SizedBox(width: 8),
                          ],
                          FilledButton.icon(
                            onPressed: onEdit,
                            icon: Icon(
                              purchaseReturn.status ==
                                      PurchaseReturnStatus.draft
                                  ? Icons.edit_outlined
                                  : Icons.open_in_new_outlined,
                              size: 16,
                            ),
                            label: Text(
                              purchaseReturn.status ==
                                      PurchaseReturnStatus.draft
                                  ? 'متابعة التعديل'
                                  : 'عرض المستند',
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

class _BadgePill extends StatelessWidget {
  const _BadgePill({required this.label, required this.palette});

  final String label;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: palette.tintBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.tintBorder),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: palette.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.tabular = false,
  });

  final String label;
  final String value;
  final bool bold;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: textTheme.bodySmall?.copyWith(
              color: colors.textPrimary,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              fontFeatures:
                  tabular ? const [FontFeature.tabularFigures()] : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
