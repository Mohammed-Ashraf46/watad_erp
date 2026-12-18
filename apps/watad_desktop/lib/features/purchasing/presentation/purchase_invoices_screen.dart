import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../models/purchase_invoice_models.dart';
import '../providers/purchase_invoices_provider.dart';
import 'widgets/purchase_invoice_quick_peek_drawer.dart';
import 'widgets/record_invoice_payment_dialog.dart';

/// Enterprise Purchase Invoices Register Screen (`فواتير الشراء`).
class PurchaseInvoicesScreen extends ConsumerStatefulWidget {
  const PurchaseInvoicesScreen({super.key});

  @override
  ConsumerState<PurchaseInvoicesScreen> createState() =>
      _PurchaseInvoicesScreenState();
}

class _PurchaseInvoicesScreenState
    extends ConsumerState<PurchaseInvoicesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _horizontalScrollController = ScrollController();
  String? _peekInvoiceId;

  @override
  void dispose() {
    _searchController.dispose();
    _horizontalScrollController.dispose();
    super.dispose();
  }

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

  Future<void> _openPaymentDialog(PurchaseInvoice inv) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => RecordInvoicePaymentDialog(invoice: inv),
    );
  }

  Future<void> _showCancelDialog(PurchaseInvoice inv) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.watadColors;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: colors.surface,
            title: Text('إلغاء فاتورة الشراء ${inv.code}'),
            content: SizedBox(
              width: 380,
              child: WatadTextField(
                controller: reasonCtrl,
                label: 'سبب الإلغاء',
                isRequired: true,
                hintText: 'اكتب سبب إلغاء الفاتورة...',
                maxLines: 2,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('تراجع'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.rose.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('تأكيد الإلغاء'),
              ),
            ],
          ),
        );
      },
    );
    if (confirmed == true) {
      final reason = reasonCtrl.text.trim().isEmpty
          ? 'إلغاء بناءً على مراجعة المشتريات'
          : reasonCtrl.text.trim();
      ref
          .read(purchaseInvoicesProvider.notifier)
          .cancelInvoice(inv.id, reason);
    }
    reasonCtrl.dispose();
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      initialDateRange: DateTimeRange(
        start: now.subtract(const Duration(days: 7)),
        end: now,
      ),
    );
    if (picked != null) {
      ref.read(purchaseInvoicesFilterProvider.notifier).setCustomDateRange(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    final allInvoices = ref.watch(purchaseInvoicesProvider);
    final filtered = ref.watch(filteredPurchaseInvoicesProvider);
    final filter = ref.watch(purchaseInvoicesFilterProvider);
    final kpis = ref.watch(purchaseInvoicesKpiProvider);
    final suppliers =
        ref.watch(partnersProvider).where((p) => p.isSupplier).toList();
    final warehouses = ref.watch(warehousesProvider);

    final invoicesNotifier = ref.read(purchaseInvoicesProvider.notifier);
    final filterNotifier = ref.read(purchaseInvoicesFilterProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final peekInvoice = _peekInvoiceId != null
        ? allInvoices.cast<PurchaseInvoice?>().firstWhere(
              (i) => i?.id == _peekInvoiceId,
              orElse: () => null,
            )
        : null;

    // Live tab counts
    int tabCount(PurchaseInvoiceFilterTab t) {
      return switch (t) {
        PurchaseInvoiceFilterTab.all => allInvoices.length,
        PurchaseInvoiceFilterTab.posted => allInvoices
            .where((i) => i.status == PurchaseInvoiceStatus.posted)
            .length,
        PurchaseInvoiceFilterTab.draft => allInvoices
            .where((i) => i.status == PurchaseInvoiceStatus.draft)
            .length,
        PurchaseInvoiceFilterTab.unpaidOrPartial => allInvoices
            .where(
              (i) =>
                  i.status == PurchaseInvoiceStatus.posted &&
                  i.paymentStatus != PurchasePaymentStatus.paid,
            )
            .length,
        PurchaseInvoiceFilterTab.overdue =>
            allInvoices.where((i) => i.isPaymentOverdue).length,
        PurchaseInvoiceFilterTab.paid => allInvoices
            .where(
              (i) =>
                  i.status == PurchaseInvoiceStatus.posted &&
                  i.paymentStatus == PurchasePaymentStatus.paid,
            )
            .length,
        PurchaseInvoiceFilterTab.cancelled => allInvoices
            .where((i) => i.status == PurchaseInvoiceStatus.cancelled)
            .length,
      };
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Stack(
        children: [
          Column(
            children: [
              // 1. Top Header Bar
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(
                    bottom: BorderSide(color: colors.border),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: colors.indigo.tintBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.indigo.tintBorder),
                      ),
                      child: Icon(
                        Icons.receipt_long_outlined,
                        size: 18,
                        color: colors.indigo.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'فواتير الشراء',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AuditTagPill(
                            label: '${filtered.length} فاتورة',
                            palette: colors.blue,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 34,
                      child: FilledButton.icon(
                        onPressed: () =>
                            workspace.openPurchaseInvoiceEditorTab(),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text(
                          '+ فاتورة شراء جديدة',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.indigo.primary,
                          foregroundColor: Colors.white,
                          splashFactory: NoSplash.splashFactory,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. 5-Card Responsive KPI Strip
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final maxW = constraints.maxWidth;
                    final cols = maxW >= 1050 ? 5 : (maxW >= 660 ? 3 : 2);
                    final cardW = (maxW - (8 * (cols - 1))) / cols;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SizedBox(
                          width: cardW,
                          child: _InvoiceKpiCard(
                            label: 'إجمالي المشتريات المعتمدة',
                            value:
                                '${WatadProduct.formatNumber(kpis.postedTotalValue)} ج.م',
                            subtitle: '${kpis.postedCount} فاتورة معتمدة',
                            icon: Icons.shopping_bag_outlined,
                            palette: colors.blue,
                            isActive:
                                filter.tab == PurchaseInvoiceFilterTab.posted,
                            onTap: () => filterNotifier.setTab(
                              filter.tab == PurchaseInvoiceFilterTab.posted
                                  ? PurchaseInvoiceFilterTab.all
                                  : PurchaseInvoiceFilterTab.posted,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: _InvoiceKpiCard(
                            label: 'المسدد للموردين',
                            value:
                                '${WatadProduct.formatNumber(kpis.paidTotal)} ج.م',
                            subtitle: 'المدفوع فعلياً',
                            icon: Icons.check_circle_outline,
                            palette: colors.emerald,
                            isActive:
                                filter.tab == PurchaseInvoiceFilterTab.paid,
                            onTap: () => filterNotifier.setTab(
                              filter.tab == PurchaseInvoiceFilterTab.paid
                                  ? PurchaseInvoiceFilterTab.all
                                  : PurchaseInvoiceFilterTab.paid,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: _InvoiceKpiCard(
                            label: 'المستحق / الآجل',
                            value:
                                '${WatadProduct.formatNumber(kpis.remainingDueTotal)} ج.م',
                            subtitle: 'رصيد غير مسدد',
                            icon: Icons.account_balance_wallet_outlined,
                            palette: colors.amber,
                            isActive: filter.tab ==
                                PurchaseInvoiceFilterTab.unpaidOrPartial,
                            onTap: () => filterNotifier.setTab(
                              filter.tab ==
                                      PurchaseInvoiceFilterTab.unpaidOrPartial
                                  ? PurchaseInvoiceFilterTab.all
                                  : PurchaseInvoiceFilterTab.unpaidOrPartial,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: _InvoiceKpiCard(
                            label: 'فواتير متأخرة السداد',
                            value: '${kpis.overduePaymentCount}',
                            subtitle: 'تجاوزت تاريخ الاستحقاق',
                            icon: Icons.warning_amber_rounded,
                            palette: colors.rose,
                            isActive:
                                filter.tab == PurchaseInvoiceFilterTab.overdue,
                            onTap: () => filterNotifier.setTab(
                              filter.tab == PurchaseInvoiceFilterTab.overdue
                                  ? PurchaseInvoiceFilterTab.all
                                  : PurchaseInvoiceFilterTab.overdue,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: _InvoiceKpiCard(
                            label: 'مسودات غير معتمدة',
                            value: '${kpis.draftsCount}',
                            subtitle:
                                '${WatadProduct.formatNumber(kpis.draftsValue)} ج.م',
                            icon: Icons.edit_note_rounded,
                            palette: colors.teal,
                            isActive:
                                filter.tab == PurchaseInvoiceFilterTab.draft,
                            onTap: () => filterNotifier.setTab(
                              filter.tab == PurchaseInvoiceFilterTab.draft
                                  ? PurchaseInvoiceFilterTab.all
                                  : PurchaseInvoiceFilterTab.draft,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // 3. Filter & Command Strip
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 18),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Segmented Tabs
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final tab in PurchaseInvoiceFilterTab.values) ...[
                            _FilterTabPill(
                              label: '${tab.labelAr} (${tabCount(tab)})',
                              selected: filter.tab == tab,
                              onTap: () => filterNotifier.setTab(tab),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Search + Dropdowns
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 310,
                          child: WatadTextField(
                            controller: _searchController,
                            hintText:
                                'بحث برقم الفاتورة (مثل 1 أو PI...)، المورد، أمر شراء، أو صنف/باركود...',
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 16,
                              color: colors.textMuted,
                            ),
                            suffixIcon: filter.searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 15,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      filterNotifier.setSearchQuery('');
                                    },
                                  )
                                : null,
                            onChanged: filterNotifier.setSearchQuery,
                          ),
                        ),
                        _CompactDropdown<PurchaseInvoiceDatePreset>(
                          width: 135,
                          value: filter.datePreset,
                          items: [
                            for (final p in PurchaseInvoiceDatePreset.values)
                              DropdownMenuItem(
                                value: p,
                                child: Text(p.labelAr),
                              ),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            if (v == PurchaseInvoiceDatePreset.custom) {
                              _pickCustomRange();
                            } else {
                              filterNotifier.setDatePreset(v);
                            }
                          },
                        ),
                        _CompactDropdown<String?>(
                          width: 170,
                          value: filter.supplierIdFilter,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('كل الموردين'),
                            ),
                            for (final s in suppliers)
                              DropdownMenuItem<String?>(
                                value: s.id,
                                child: Text(
                                  s.nameAr,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: filterNotifier.setSupplierFilter,
                        ),
                        _CompactDropdown<String?>(
                          width: 150,
                          value: filter.warehouseIdFilter,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('كل المخازن'),
                            ),
                            for (final w in warehouses)
                              DropdownMenuItem<String?>(
                                value: w.id,
                                child: Text(
                                  w.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: filterNotifier.setWarehouseFilter,
                        ),
                        _CompactDropdown<PurchaseInvoiceSortOption>(
                          width: 145,
                          value: filter.sortOption,
                          items: [
                            for (final s in PurchaseInvoiceSortOption.values)
                              DropdownMenuItem(
                                value: s,
                                child: Text(s.labelAr),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) filterNotifier.setSortOption(v);
                          },
                        ),
                        if (filter.hasActiveFilters)
                          TextButton.icon(
                            onPressed: () {
                              _searchController.clear();
                              filterNotifier.resetAll();
                            },
                            icon: const Icon(
                              Icons.filter_alt_off_outlined,
                              size: 15,
                            ),
                            label: const Text(
                              'مسح الفلاتر',
                              style: TextStyle(fontSize: 12),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: colors.rose.primary,
                              splashFactory: NoSplash.splashFactory,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // 4. Enterprise Data Table
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.border),
                  ),
                  child: RepaintBoundary(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const minTableWidth = 1140.0;
                        final tableWidth =
                            constraints.maxWidth > minTableWidth
                                ? constraints.maxWidth
                                : minTableWidth;

                        return Scrollbar(
                          controller: _horizontalScrollController,
                          thumbVisibility:
                              constraints.maxWidth < minTableWidth,
                          child: SingleChildScrollView(
                            controller: _horizontalScrollController,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: tableWidth,
                              child: Column(
                                children: [
                                  // Table Header
                                  Container(
                                    height: 38,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.tableHeader,
                                      borderRadius:
                                          const BorderRadius.vertical(
                                        top: Radius.circular(7),
                                      ),
                                      border: Border(
                                        bottom:
                                            BorderSide(color: colors.border),
                                      ),
                                    ),
                                    child: const Row(
                                      children: [
                                        _ThCell('رقم الفاتورة', width: 128),
                                        _ThCell(
                                          'التاريخ والاستحقاق',
                                          width: 138,
                                        ),
                                        _ThCell('المورد والمخزن', flex: 3),
                                        _ThCell('الربط والأصناف', flex: 2),
                                        _ThCell('الإجمالي الصافي', width: 122),
                                        _ThCell('السداد', width: 130),
                                        _ThCell('الحالة', width: 88),
                                        _ThCell('إجراءات', width: 104),
                                      ],
                                    ),
                                  ),

                                  // Table Body
                                  Expanded(
                                    child: filtered.isEmpty
                                        ? Center(
                                            child: Text(
                                              'لا توجد فواتير شراء مطابقة للبحث الحالي',
                                              style: textTheme.bodyMedium
                                                  ?.copyWith(
                                                color: colors.textSecondary,
                                              ),
                                            ),
                                          )
                                        : ListView.builder(
                                            itemCount: filtered.length,
                                            itemBuilder: (context, index) {
                                              final inv = filtered[index];
                                              final isSelected =
                                                  _peekInvoiceId == inv.id;
                                              return _InvoiceTableRow(
                                                invoice: inv,
                                                isSelected: isSelected,
                                                formattedDate:
                                                    _fmtDate(inv.invoiceDate),
                                                formattedDueDate:
                                                    inv.dueDate != null
                                                        ? _fmtDate(inv.dueDate!)
                                                        : null,
                                                statusPalette: _statusPalette(
                                                  colors,
                                                  inv.status,
                                                ),
                                                paymentPalette: _paymentPalette(
                                                  colors,
                                                  inv.paymentStatus,
                                                ),
                                                onTap: () => setState(
                                                  () =>
                                                      _peekInvoiceId = inv.id,
                                                ),
                                                onEdit: () => workspace
                                                    .openPurchaseInvoiceEditorTab(
                                                  invoiceId: inv.id,
                                                  titleOverride:
                                                      'تعديل ${inv.code}',
                                                ),
                                                onRecordPayment: () =>
                                                    _openPaymentDialog(inv),
                                                onCreateReturn: () => workspace
                                                    .openPurchaseReturnEditorTab(
                                                  sourceInvoiceId: inv.id,
                                                  titleOverride:
                                                      'مرتجع ${inv.code}',
                                                ),
                                                onOpenAudit: () =>
                                                    showWatadAuditTimelineDrawer(
                                                  context,
                                                  module: AuditModule.purchasing,
                                                  entityType:
                                                      'purchase_invoice',
                                                  entityId: inv.id,
                                                  entityCode: inv.code,
                                                  entityTitle:
                                                      'فاتورة شراء ${inv.code} - ${inv.supplierNameSnapshot}',
                                                ),
                                                onCancel: () =>
                                                    _showCancelDialog(inv),
                                                onDeleteDraft: () {
                                                  invoicesNotifier
                                                      .deleteDraft(inv.id);
                                                  if (_peekInvoiceId ==
                                                      inv.id) {
                                                    setState(
                                                      () =>
                                                          _peekInvoiceId = null,
                                                    );
                                                  }
                                                },
                                              );
                                            },
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),

          // 5. Slide-Over Quick Peek Drawer
          if (peekInvoice != null)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _peekInvoiceId = null),
                child: Container(
                  color: colors.scrim,
                  alignment: AlignmentDirectional.centerEnd,
                  child: GestureDetector(
                    onTap: () {},
                    child: PurchaseInvoiceQuickPeekDrawer(
                      invoice: peekInvoice,
                      onClose: () => setState(() => _peekInvoiceId = null),
                      onEdit: () => workspace.openPurchaseInvoiceEditorTab(
                        invoiceId: peekInvoice.id,
                        titleOverride: 'تعديل ${peekInvoice.code}',
                      ),
                      onRecordPayment: () => _openPaymentDialog(peekInvoice),
                      onCancelInvoice: () => _showCancelDialog(peekInvoice),
                      onOpenPurchaseOrder: (poId) =>
                          workspace.openPurchaseOrderEditorTab(orderId: poId),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _InvoiceKpiCard extends StatelessWidget {
  const _InvoiceKpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.palette,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final WatadSemanticPalette palette;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color:
              isActive ? palette.tintBg.withValues(alpha: 0.5) : colors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? palette.tintBorder : colors.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: palette.tintBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: palette.tintBorder),
              ),
              child: Icon(icon, size: 16, color: palette.primary),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterTabPill extends StatelessWidget {
  const _FilterTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? colors.indigo.tintBg : colors.canvas,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? colors.indigo.tintBorder : colors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.indigo.primary : colors.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _CompactDropdown<T> extends StatelessWidget {
  const _CompactDropdown({
    required this.width,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final double width;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Container(
      width: width,
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.canvas,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.borderStrong),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          dropdownColor: colors.panel,
          style: TextStyle(fontSize: 12, color: colors.textPrimary),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _ThCell extends StatelessWidget {
  const _ThCell(this.text, {this.width, this.flex});

  final String text;
  final double? width;
  final int? flex;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final child = Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        ),
      ),
    );
    if (flex != null) return Expanded(flex: flex!, child: child);
    return SizedBox(width: width, child: child);
  }
}

class _InvoiceTableRow extends StatelessWidget {
  const _InvoiceTableRow({
    required this.invoice,
    required this.isSelected,
    required this.formattedDate,
    required this.formattedDueDate,
    required this.statusPalette,
    required this.paymentPalette,
    required this.onTap,
    required this.onEdit,
    required this.onRecordPayment,
    required this.onCreateReturn,
    required this.onOpenAudit,
    required this.onCancel,
    required this.onDeleteDraft,
  });

  final PurchaseInvoice invoice;
  final bool isSelected;
  final String formattedDate;
  final String? formattedDueDate;
  final WatadSemanticPalette statusPalette;
  final WatadSemanticPalette paymentPalette;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onRecordPayment;
  final VoidCallback onCreateReturn;
  final VoidCallback onOpenAudit;
  final VoidCallback onCancel;
  final VoidCallback onDeleteDraft;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.indigo.tintBg.withValues(alpha: 0.4)
              : colors.surface,
          border: Border(bottom: BorderSide(color: colors.border)),
        ),
        child: Row(
          children: [
            // 1. Invoice Code + Auto-GRN chip
            SizedBox(
              width: 128,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invoice.code,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.indigo.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (invoice.autoGrnCode != null) ...[
                      const SizedBox(height: 2),
                      AuditTagPill(
                        label: 'توريد تلقائي',
                        palette: colors.teal,
                        fontSize: 10,
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // 2. Date & Due Date
            SizedBox(
              width: 138,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formattedDate,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (invoice.isPaymentOverdue) ...[
                      const SizedBox(height: 2),
                      AuditTagPill(
                        label: 'مستحق منذ ${invoice.overdueDays} يوم',
                        palette: colors.rose,
                        fontSize: 10,
                      ),
                    ] else if (formattedDueDate != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'استحقاق: $formattedDueDate',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: colors.textMuted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // 4. Supplier & Warehouse
            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invoice.supplierNameSnapshot,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      invoice.warehouseNameSnapshot,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 5. Links & Lines
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${invoice.linesCount} صنف • ${invoice.totalReceivedUnits.toStringAsFixed(invoice.totalReceivedUnits % 1 == 0 ? 0 : 1)} وحدة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      children: [
                        if (invoice.totalBonusUnits > 0)
                          AuditTagPill(
                            label:
                                '+${invoice.totalBonusUnits.toStringAsFixed(0)} بونص',
                            palette: colors.teal,
                            fontSize: 10,
                          ),
                        if (invoice.linkedPurchaseOrderCodes.isNotEmpty)
                          AuditTagPill(
                            label: invoice.linkedPurchaseOrderCodes.first,
                            palette: colors.blue,
                            fontSize: 10,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 6. Net Total
            SizedBox(
              width: 122,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Text(
                  '${WatadProduct.formatNumber(invoice.netTotal)} ج.م',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),

            // 7. Payment Progress
            SizedBox(
              width: 130,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: invoice.status != PurchaseInvoiceStatus.posted
                    ? Text(
                        '—',
                        style: TextStyle(color: colors.textMuted),
                      )
                    : invoice.paymentStatus == PurchasePaymentStatus.paid
                        ? Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: AuditTagPill(
                              label: 'مسدد',
                              palette: colors.emerald,
                              fontSize: 10.5,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  value: invoice.paymentProgress,
                                  minHeight: 4,
                                  backgroundColor: colors.canvas,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    paymentPalette.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'متبقي: ${WatadProduct.formatNumber(invoice.remainingDue)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: paymentPalette.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
              ),
            ),

            // 8. Status Pill
            SizedBox(
              width: 88,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AuditTagPill(
                  label: invoice.status.labelAr,
                  palette: statusPalette,
                ),
              ),
            ),

            // 9. Actions
            SizedBox(
              width: 104,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (invoice.status == PurchaseInvoiceStatus.draft)
                    IconButton(
                      onPressed: onEdit,
                      tooltip: 'تعديل المسودة',
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    )
                  else if (invoice.status == PurchaseInvoiceStatus.posted &&
                      invoice.remainingDue > 0.01)
                    IconButton(
                      onPressed: onRecordPayment,
                      tooltip: 'تسجيل دفعة سداد',
                      icon: Icon(
                        Icons.payments_outlined,
                        size: 16,
                        color: colors.emerald.primary,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    ),
                  PopupMenuButton<String>(
                    tooltip: 'المزيد',
                    icon: const Icon(Icons.more_vert_rounded, size: 17),
                    padding: EdgeInsets.zero,
                    onSelected: (value) {
                      switch (value) {
                        case 'peek':
                          onTap();
                        case 'audit':
                          onOpenAudit();
                        case 'return':
                          onCreateReturn();
                        case 'cancel':
                          onCancel();
                        case 'delete':
                          onDeleteDraft();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'peek',
                        child: Text('معاينة سريعة'),
                      ),
                      const PopupMenuItem(
                        value: 'audit',
                        child: Text('عرض السجل'),
                      ),
                      if (invoice.status == PurchaseInvoiceStatus.posted &&
                          invoice.hasReturnableLines)
                        const PopupMenuItem(
                          value: 'return',
                          child: Text('عمل مرتجع للمورد'),
                        ),
                      if (invoice.status == PurchaseInvoiceStatus.posted)
                        const PopupMenuItem(
                          value: 'cancel',
                          child: Text('إلغاء الفاتورة'),
                        ),
                      if (invoice.status == PurchaseInvoiceStatus.draft)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('حذف المسودة'),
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
  }
}
