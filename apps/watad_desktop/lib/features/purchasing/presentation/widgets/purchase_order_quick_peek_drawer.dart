import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../../src/workspace/workspace_notifier.dart';
import '../../../audit/models/audit_models.dart';
import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../../audit/providers/audit_log_provider.dart';
import '../../../partners/providers/partners_provider.dart';
import '../../../products/models/product_models.dart';
import '../../models/purchase_order_models.dart';
import '../../utils/purchase_order_utils.dart';
import 'watad_floating_toast.dart';

/// Slide-over Quick Peek Drawer (`460px`, solid matte, `Esc` to close)
/// showing full PO identity, actions, supplier & live monthly target impact,
/// line items with variance/net-piece-cost, financial summary, and audit log.
class PurchaseOrderQuickPeekDrawer extends ConsumerWidget {
  const PurchaseOrderQuickPeekDrawer({
    super.key,
    required this.order,
    required this.onClose,
    required this.onEdit,
    required this.onDuplicate,
    required this.onTransitionStatus,
    required this.onCloseShort,
  });

  final PurchaseOrder order;
  final VoidCallback onClose;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final ValueChanged<PurchaseOrderStatus> onTransitionStatus;
  final VoidCallback onCloseShort;

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  WatadSemanticPalette _statusPalette(
    WatadColors colors,
    PurchaseOrderStatus status,
  ) {
    return switch (status) {
      PurchaseOrderStatus.draft => colors.teal,
      PurchaseOrderStatus.sent => colors.blue,
      PurchaseOrderStatus.partiallyReceived => colors.amber,
      PurchaseOrderStatus.received => colors.emerald,
      PurchaseOrderStatus.closedShort => colors.indigo,
      PurchaseOrderStatus.cancelled => colors.rose,
    };
  }

  Future<void> _copyWhatsApp(
    BuildContext context, {
    required bool includePrices,
  }) async {
    final text = PurchaseOrderShareFormatter.formatForWhatsApp(
      order,
      includePrices: includePrices,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    WatadFloatingToastController.showTransient(
      context,
      message: includePrices
          ? 'تم نسخ أمر الشراء (${order.code}) بالأسعار للواتساب.'
          : 'تم نسخ أمر الشراء (${order.code}) بالكميات فقط للواتساب.',
      tone: WatadToastTone.success,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final supplier =
        ref.read(partnersProvider.notifier).byId(order.supplierId);
    final statusPal = _statusPalette(colors, order.status);

    final monthlyTarget = supplier?.rebateAgreement.monthlyTarget ?? 0;
    final currentMonthly = supplier?.performance.monthlyPurchases ?? 0;
    final currentPct =
        monthlyTarget <= 0 ? 0.0 : (currentMonthly / monthlyTarget) * 100;
    final poContributionPct =
        monthlyTarget <= 0 ? 0.0 : (order.netTotal / monthlyTarget) * 100;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
      },
      child: Focus(
        autofocus: true,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: RepaintBoundary(
            child: Container(
              width: 460,
              height: double.infinity,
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
                    padding: EdgeInsets.all(spacing.md),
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
                            _TagPill(
                              label: order.code,
                              palette: colors.indigo,
                              tabular: true,
                            ),
                            const SizedBox(width: 6),
                            _TagPill(
                              label: order.status.labelAr,
                              palette: statusPal,
                            ),
                            if (order.priority ==
                                PurchaseOrderPriority.urgent) ...[
                              const SizedBox(width: 6),
                              _TagPill(
                                label: 'عاجل',
                                palette: colors.rose,
                              ),
                            ],
                            const Spacer(),
                            IconButton(
                              onPressed: onClose,
                              tooltip: 'إغلاق (Esc)',
                              icon: Icon(
                                Icons.close,
                                size: 18,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (order.isEditable)
                              OutlinedButton.icon(
                                onPressed: onEdit,
                                icon:
                                    const Icon(Icons.edit_outlined, size: 14),
                                label: const Text('تعديل'),
                              ),
                            PopupMenuButton<bool>(
                              tooltip: 'نسخ للواتساب',
                              color: colors.panel,
                              elevation: 0,
                              onSelected: (withPrices) => _copyWhatsApp(
                                context,
                                includePrices: withPrices,
                              ),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: true,
                                  child: Text('نسخ بالأسعار'),
                                ),
                                PopupMenuItem(
                                  value: false,
                                  child: Text('نسخ كميات فقط'),
                                ),
                              ],
                              child: Container(
                                height: 34,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  border: Border.all(
                                    color: colors.borderStrong,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.share_outlined,
                                      size: 14,
                                      color: colors.emerald.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'نسخ للواتساب',
                                      style: textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.arrow_drop_down,
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: onDuplicate,
                              icon: const Icon(Icons.copy_outlined, size: 14),
                              label: const Text('تكرار الأمر'),
                            ),
                            if (order.isOpen) ...[
                              OutlinedButton.icon(
                                onPressed: () {
                                  onClose();
                                  ref
                                      .read(workspaceProvider.notifier)
                                      .openGoodsReceiptEditorTab(
                                        sourcePurchaseOrderId: order.id,
                                        titleOverride: 'توريد ${order.code}',
                                      );
                                },
                                icon: const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 14,
                                ),
                                label: const Text('تحويل لسند توريد'),
                              ),
                              FilledButton.icon(
                                onPressed: () {
                                  onClose();
                                  ref
                                      .read(workspaceProvider.notifier)
                                      .openPurchaseInvoiceEditorTab(
                                        sourcePurchaseOrderId: order.id,
                                        titleOverride:
                                            'فاتورة من ${order.code}',
                                      );
                                },
                                icon: const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 14,
                                ),
                                label: const Text('تحويل لفاتورة شراء'),
                              ),
                            ],
                            if (order.status == PurchaseOrderStatus.draft)
                              FilledButton.icon(
                                onPressed: () => onTransitionStatus(
                                  PurchaseOrderStatus.sent,
                                ),
                                icon: const Icon(
                                  Icons.send_outlined,
                                  size: 14,
                                ),
                                label: const Text('اعتماد وإرسال'),
                              ),
                            if (order.status ==
                                    PurchaseOrderStatus.partiallyReceived ||
                                order.status == PurchaseOrderStatus.sent)
                              OutlinedButton(
                                onPressed: onCloseShort,
                                child: const Text('إغلاق بعجز'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Body
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(spacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Supplier, Logistics & Live Target Impact Card
                          Container(
                            padding: EdgeInsets.all(spacing.md),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              border: Border.all(
                                color: colors.border,
                                width: 1,
                              ),
                              borderRadius:
                                  BorderRadius.circular(spacing.borderRadius),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      order.supplierNameSnapshot,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      order.supplierCodeSnapshot,
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: colors.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (order.repNameSnapshot.isNotEmpty ||
                                    order.repPhoneSnapshot.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'المندوب: ${order.repNameSnapshot} • ${order.repPhoneSnapshot}',
                                          style: context.tabularStyle(
                                            textTheme.labelSmall?.copyWith(
                                              color: colors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (order.repPhoneSnapshot.isNotEmpty)
                                        IconButton(
                                          onPressed: () {
                                            Clipboard.setData(
                                              ClipboardData(
                                                text: order.repPhoneSnapshot,
                                              ),
                                            );
                                            WatadFloatingToastController
                                                .showTransient(
                                              context,
                                              message: 'تم نسخ رقم المندوب.',
                                              tone: WatadToastTone.success,
                                              duration:
                                                  const Duration(seconds: 2),
                                            );
                                          },
                                          tooltip: 'نسخ رقم المندوب',
                                          style: IconButton.styleFrom(
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          constraints:
                                              const BoxConstraints.tightFor(
                                            width: 26,
                                            height: 26,
                                          ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.copy,
                                            size: 13,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Divider(height: 1, color: colors.border),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 6,
                                  children: [
                                    _MetaPair(
                                      label: 'المخزن',
                                      value: order.warehouseNameSnapshot,
                                    ),
                                    _MetaPair(
                                      label: 'تاريخ الأمر',
                                      value: _fmtDate(order.orderDate),
                                      tabular: true,
                                    ),
                                    _MetaPair(
                                      label: 'التسليم المتوقع',
                                      value: order.expectedDeliveryDate != null
                                          ? _fmtDate(
                                              order.expectedDeliveryDate!,
                                            )
                                          : 'غير محدد',
                                      tabular: order.expectedDeliveryDate != null,
                                      highlightColor: order.isOverdue
                                          ? colors.rose.primary
                                          : null,
                                    ),
                                    _MetaPair(
                                      label: 'شروط السداد',
                                      value: order.paymentTermsLabel,
                                    ),
                                  ],
                                ),
                                if (monthlyTarget > 0) ...[
                                  const SizedBox(height: 10),
                                  Divider(height: 1, color: colors.border),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'تأثير الأمر على التارجت الشهري للمورد',
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.textSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '+${poContributionPct.toStringAsFixed(1)}% نحو التارجت',
                                        style: context.tabularStyle(
                                          textTheme.labelSmall?.copyWith(
                                            color: colors.emerald.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(2),
                                    child: LinearProgressIndicator(
                                      value: ((currentPct + poContributionPct) /
                                              100)
                                          .clamp(0.0, 1.0),
                                      minHeight: 5,
                                      backgroundColor: colors.panel,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        colors.emerald.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Line Items
                          Text(
                            'بنود الأمر (${order.linesCount})',
                            style: textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          for (final line in order.lines) ...[
                            _DrawerLineCard(line: line),
                            const SizedBox(height: 8),
                          ],

                          const SizedBox(height: 4),
                          // Financial Summary Box
                          Container(
                            padding: EdgeInsets.all(spacing.md),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              border: Border.all(
                                color: colors.border,
                                width: 1,
                              ),
                              borderRadius:
                                  BorderRadius.circular(spacing.borderRadius),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'الملخص المالي',
                                  style: textTheme.titleSmall,
                                ),
                                const SizedBox(height: 8),
                                _FinRow(
                                  label: 'إجمالي القيمة قبل الخصم',
                                  value:
                                      '${WatadProduct.formatNumber(order.linesGrossTotal)} ج.م',
                                ),
                                const SizedBox(height: 4),
                                _FinRow(
                                  label: 'خصومات الأصناف + الفاتورة',
                                  value:
                                      '- ${WatadProduct.formatNumber(order.linesDiscountTotal + order.headerDiscountAmount)} ج.م',
                                  color: colors.emerald.primary,
                                ),
                                const SizedBox(height: 4),
                                _FinRow(
                                  label: 'ضريبة القيمة المضافة المقدرة',
                                  value:
                                      '${WatadProduct.formatNumber(order.linesTaxTotal)} ج.م',
                                ),
                                const SizedBox(height: 8),
                                Divider(height: 1, color: colors.border),
                                const SizedBox(height: 8),
                                _FinRow(
                                  label: 'الإجمالي الصافي',
                                  value:
                                      '${WatadProduct.formatNumber(order.netTotal)} ج.م',
                                  bold: true,
                                  color: colors.indigo.primary,
                                ),
                              ],
                            ),
                          ),

                          if (order.notes.trim().isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: EdgeInsets.all(spacing.md),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                border: Border.all(
                                  color: colors.border,
                                  width: 1,
                                ),
                                borderRadius:
                                    BorderRadius.circular(spacing.borderRadius),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'ملاحظات الأمر',
                                    style: textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    order.notes,
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],

                          Builder(
                            builder: (context) {
                              final auditEvents = ref.watch(
                                entityAuditEventsProvider(
                                  (
                                    entityType: 'purchase_order',
                                    entityId: order.id,
                                  ),
                                ),
                              );
                              return Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Container(
                                  padding: EdgeInsets.all(spacing.md),
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    border: Border.all(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      spacing.borderRadius,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                              entityType: 'purchase_order',
                                              entityId: order.id,
                                              entityCode: order.code,
                                              entityTitle:
                                                  'أمر شراء ${order.code} - ${order.supplierNameSnapshot}',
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
                                          'لا توجد أحداث مسجلة بعد لهذا الأمر.',
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.textMuted,
                                          ),
                                        )
                                      else ...[
                                        const SizedBox(height: 6),
                                        for (final ev
                                            in auditEvents.take(4)) ...[
                                          Text(
                                            '${formatAuditTimestamp(ev.timestamp)} • ${ev.summaryAr} (${ev.actorName})',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: context.tabularStyle(
                                              textTheme.labelSmall?.copyWith(
                                                color: colors.textSecondary,
                                              ),
                                            ),
                                          ),
                                          if (ev.note != null &&
                                              ev.note!.isNotEmpty)
                                            Text(
                                              '  ↳ ${ev.note}',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                color: colors.teal.primary,
                                              ),
                                            ),
                                          const SizedBox(height: 4),
                                        ],
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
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
      ),
    );
  }
}

class _DrawerLineCard extends StatelessWidget {
  const _DrawerLineCard({required this.line});

  final PurchaseOrderLine line;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final variance = line.costVariancePercent;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _TagPill(
                label: line.productCode,
                palette: colors.blue,
                tabular: true,
              ),
              const SizedBox(width: 6),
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
              Text(
                '${WatadProduct.formatNumber(line.netTotal)} ج.م',
                style: context.tabularStyle(
                  textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.indigo.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${line.unitName} • مطلوب: ${WatadProduct.formatNumber(line.orderedQty, decimals: 0)}',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(color: colors.textSecondary),
                ),
              ),
              if (line.bonusQty > 0)
                _TagPill(
                  label:
                      '+${WatadProduct.formatNumber(line.bonusQty, decimals: 0)} بونص',
                  palette: colors.teal,
                  tabular: true,
                ),
              if (variance != null && variance.abs() >= 0.5)
                _TagPill(
                  label:
                      '${variance > 0 ? '+' : ''}${variance.toStringAsFixed(1)}%',
                  palette: variance > 0 ? colors.amber : colors.emerald,
                  tabular: true,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'سعر الوحدة: ${WatadProduct.formatNumber(line.unitCost)} ج.م • صافي القطعة: ${WatadProduct.formatNumber(line.effectivePieceNetCost)} ج.م',
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(color: colors.textMuted),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                'مستلم ${WatadProduct.formatNumber(line.totalReceivedUnits, decimals: 0)} / متبقي ${WatadProduct.formatNumber(line.remainingQty, decimals: 0)}',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(color: colors.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: line.receivingProgress,
                    minHeight: 4,
                    backgroundColor: colors.panel,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      line.receivingProgress >= 1.0
                          ? colors.emerald.primary
                          : colors.amber.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({
    required this.label,
    required this.palette,
    this.tabular = false,
  });

  final String label;
  final WatadSemanticPalette palette;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: palette.primary,
          fontWeight: FontWeight.w700,
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label, style: tabular ? context.tabularStyle(style) : style),
    );
  }
}

class _MetaPair extends StatelessWidget {
  const _MetaPair({
    required this.label,
    required this.value,
    this.tabular = false,
    this.highlightColor,
  });

  final String label;
  final String value;
  final bool tabular;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final valStyle = textTheme.labelSmall?.copyWith(
      color: highlightColor ?? colors.textPrimary,
      fontWeight: FontWeight.w600,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            fontSize: 10,
            color: colors.textMuted,
          ),
        ),
        Text(value, style: tabular ? context.tabularStyle(valStyle) : valStyle),
      ],
    );
  }
}

class _FinRow extends StatelessWidget {
  const _FinRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.color,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: bold
                ? textTheme.titleSmall
                : textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: context.tabularStyle(
            (bold ? textTheme.titleSmall : textTheme.labelMedium)?.copyWith(
              color: color ?? colors.textPrimary,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
