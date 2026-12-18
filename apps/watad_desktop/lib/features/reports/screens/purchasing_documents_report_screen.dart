import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/models/goods_receipt_models.dart';
import '../../purchasing/models/purchase_invoice_models.dart';
import '../../purchasing/models/purchase_order_models.dart';
import '../../purchasing/models/purchase_return_models.dart';
import '../../purchasing/presentation/widgets/goods_receipt_quick_peek_drawer.dart';
import '../../purchasing/presentation/widgets/purchase_invoice_quick_peek_drawer.dart';
import '../../purchasing/presentation/widgets/purchase_order_quick_peek_drawer.dart';
import '../../purchasing/presentation/widgets/purchase_return_quick_peek_drawer.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../purchasing/providers/goods_receipts_provider.dart';
import '../../purchasing/providers/purchase_invoices_provider.dart';
import '../../purchasing/providers/purchase_orders_provider.dart';
import '../../purchasing/providers/purchase_returns_provider.dart';
import '../models/watad_report_date_range.dart';
import '../presentation/widgets/watad_compact_date_range_fields.dart';
import '../presentation/widgets/watad_report_chrome.dart';
import '../presentation/widgets/watad_report_column_chooser_dialog.dart';
import '../presentation/widgets/watad_report_pdf_preview_dialog.dart';
import '../presentation/widgets/watad_report_table_view.dart';
import '../providers/purchasing_documents_report_provider.dart';
import '../providers/report_presets_provider.dart';

/// Unified Purchasing Documents & Movement Report (PO, GRN, PI, PR) with
/// Blind Receiving compliance, inline presets, compact 36px filter bar,
/// honest mixed-doc totals, and live Quick Peek drawers.
class PurchasingDocumentsReportScreen extends ConsumerStatefulWidget {
  const PurchasingDocumentsReportScreen({super.key});

  @override
  ConsumerState<PurchasingDocumentsReportScreen> createState() =>
      _PurchasingDocumentsReportScreenState();
}

class _PurchasingDocumentsReportScreenState
    extends ConsumerState<PurchasingDocumentsReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  bool _filtersExpanded = true;
  bool _modalOpen = false;
  ({PurchasingReportDocType type, String id})? _peekTarget;

  @override
  void initState() {
    super.initState();
    _searchCtrl.text =
        ref.read(purchasingDocumentsReportProvider).searchQuery;
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _toast.dismiss();
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted || _modalOpen) return false;
    if (!TickerMode.valuesOf(context).enabled) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final isCtrl = HardwareKeyboard.instance.isControlPressed;
    if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyP) {
      _openPdfPreview();
      return true;
    }
    return false;
  }

  Map<String, String> _buildFiltersSummary(
    PurchasingDocumentsReportState state,
    List<WatadPartner> suppliers,
  ) {
    final map = <String, String>{};
    if (state.startDate != null) {
      map['من تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.startDate!);
    }
    if (state.endDate != null) {
      map['إلى تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.endDate!);
    }
    if (state.docTypes.isNotEmpty) {
      map['المستندات'] = state.docTypes.map((e) => e.shortCode).join(' / ');
    }
    if (state.supplierId != null) {
      for (final s in suppliers) {
        if (s.id == state.supplierId) {
          map['المورد'] = s.nameAr;
          break;
        }
      }
    }
    if (state.paymentFilter != PurchasingReportPaymentFilter.all) {
      map['الدفع'] = state.paymentFilter.labelAr;
    }
    if (state.statusFilter != null) {
      map['الحالة'] = state.statusFilter!;
    }
    if (state.searchQuery.trim().isNotEmpty) {
      map['بحث'] = state.searchQuery.trim();
    }
    return map;
  }

  Future<void> _openColumnChooser(bool blindMode) async {
    final state = ref.read(purchasingDocumentsReportProvider);
    final notifier = ref.read(purchasingDocumentsReportProvider.notifier);
    _modalOpen = true;
    final selected =
        await WatadReportColumnChooserDialog.show<PurchasingDocumentReportRow>(
      context,
      allColumns: purchasingDocumentsColumns,
      selectedColumnIds: state
          .visibleColumns(blindReceivingMode: blindMode)
          .map((c) => c.id)
          .toList(growable: false),
      defaultColumnIds: ReportPresetsNotifier.builtInPurchasingPresets
          .firstWhere((p) => p.id == 'preset_purch_all')
          .visibleColumnIds,
      essentialColumnIds: const [
        'docTypeLabel',
        'docCode',
        'docDate',
        'supplierName',
        'totalQty',
      ],
      onSaveCustomPreset: (saved) {
        final created = ref
            .read(reportPresetsProvider.notifier)
            .saveCustomPreset(
              reportId: kPurchasingDocumentsReportId,
              name: saved.name,
              visibleColumnIds: saved.columnIds,
              groupByKey: state.groupBy.key,
              sortColumnId: state.sortColumnId,
              sortAscending: state.sortAscending,
            );
        notifier.applyPreset(created);
      },
    );
    _modalOpen = false;
    if (selected != null && mounted) {
      notifier.setVisibleColumns(selected);
    }
  }

  Future<void> _openSavePresetDialog() async {
    _modalOpen = true;
    final name = await showWatadReportSavePresetDialog(context);
    _modalOpen = false;
    if (name == null || name.trim().isEmpty || !mounted) return;

    final state = ref.read(purchasingDocumentsReportProvider);
    final created = ref.read(reportPresetsProvider.notifier).saveCustomPreset(
          reportId: kPurchasingDocumentsReportId,
          name: name.trim(),
          visibleColumnIds: state.visibleColumnIds,
          groupByKey: state.groupBy.key,
          sortColumnId: state.sortColumnId,
          sortAscending: state.sortAscending,
        );
    ref.read(purchasingDocumentsReportProvider.notifier).applyPreset(created);
    _toast.show(
      context,
      message: 'تم حفظ القالب "${created.name}"',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _openPdfPreview() async {
    final state = ref.read(purchasingDocumentsReportProvider);
    final result = ref.read(purchasingDocumentsResultProvider);
    final blindMode =
        ref.read(purchasingControlSettingsProvider).blindReceivingMode;
    final suppliers = [
      for (final p in ref.read(partnersProvider))
        if (p.isSupplier) p,
    ];

    _modalOpen = true;
    await WatadReportPdfPreviewDialog.show<PurchasingDocumentReportRow>(
      context,
      reportTitle: 'تقرير مستندات وحركة المشتريات',
      storeName: 'مول البركة',
      activeFiltersSummary: _buildFiltersSummary(state, suppliers),
      visibleColumns: state.visibleColumns(blindReceivingMode: blindMode),
      result: result,
      entityCode: 'PURCH-DOCS-RPT',
    );
    _modalOpen = false;
  }

  Future<void> _exportExcel() async {
    final state = ref.read(purchasingDocumentsReportProvider);
    final result = ref.read(purchasingDocumentsResultProvider);
    final blindMode =
        ref.read(purchasingControlSettingsProvider).blindReceivingMode;
    final suppliers = [
      for (final p in ref.read(partnersProvider))
        if (p.isSupplier) p,
    ];

    await exportWatadReportExcel<PurchasingDocumentReportRow>(
      context: context,
      ref: ref,
      toast: _toast,
      reportTitle: 'تقرير مستندات وحركة المشتريات',
      sheetName: 'مستندات المشتريات',
      filePrefix: 'Watad_Purchasing_Docs',
      entityCode: 'PURCH-DOCS-RPT',
      activeFiltersSummary: _buildFiltersSummary(state, suppliers),
      visibleColumns: state.visibleColumns(blindReceivingMode: blindMode),
      result: result,
    );
  }

  Widget? _buildPeekDrawer(BuildContext context, bool blindMode) {
    final target = _peekTarget;
    if (target == null) return null;
    final workspace = ref.read(workspaceProvider.notifier);

    switch (target.type) {
      case PurchasingReportDocType.po:
        final po = ref
            .watch(purchaseOrdersProvider.select((s) => s.orders))
            .cast<PurchaseOrder?>()
            .firstWhere((o) => o?.id == target.id, orElse: () => null);
        if (po == null) return null;
        return PurchaseOrderQuickPeekDrawer(
          order: po,
          onClose: () => setState(() => _peekTarget = null),
          onEdit: () {
            setState(() => _peekTarget = null);
            workspace.openPurchaseOrderEditorTab(
              orderId: po.id,
              titleOverride: 'تعديل ${po.code}',
            );
          },
          onDuplicate: () {
            final dup =
                ref.read(purchaseOrdersProvider.notifier).duplicateOrder(po.id);
            if (dup != null) {
              setState(
                () => _peekTarget = (
                  type: PurchasingReportDocType.po,
                  id: dup.id,
                ),
              );
            }
          },
          onTransitionStatus: (s) =>
              ref.read(purchaseOrdersProvider.notifier).transitionStatus(po.id, s),
          onCloseShort: () {
            ref.read(purchaseOrdersProvider.notifier).closeShort(po.id);
            setState(() => _peekTarget = null);
          },
        );
      case PurchasingReportDocType.grn:
        final grn = ref
            .watch(goodsReceiptsProvider)
            .cast<GoodsReceiptNote?>()
            .firstWhere((g) => g?.id == target.id, orElse: () => null);
        if (grn == null) return null;
        return GoodsReceiptQuickPeekDrawer(
          grn: grn,
          blindReceivingMode: blindMode,
          onClose: () => setState(() => _peekTarget = null),
          onEdit: () {
            setState(() => _peekTarget = null);
            workspace.openGoodsReceiptEditorTab(
              grnId: grn.id,
              titleOverride: 'تعديل ${grn.code}',
            );
          },
          onConvertToInvoice: () {
            setState(() => _peekTarget = null);
            workspace.openPurchaseInvoiceEditorTab(
              sourceGrnId: grn.id,
              titleOverride: 'فاتورة من ${grn.code}',
            );
          },
          onCancelGrn: () {
            ref
                .read(goodsReceiptsProvider.notifier)
                .cancelGrn(grn.id, 'إلغاء من مركز التقارير');
            setState(() => _peekTarget = null);
          },
          onOpenPurchaseOrder: (poId) {
            setState(() => _peekTarget = null);
            workspace.openPurchaseOrderEditorTab(orderId: poId);
          },
          onOpenPurchaseInvoice: (invId) {
            setState(() => _peekTarget = null);
            workspace.openPurchaseInvoiceEditorTab(invoiceId: invId);
          },
        );
      case PurchasingReportDocType.pi:
        final inv = ref
            .watch(purchaseInvoicesProvider)
            .cast<PurchaseInvoice?>()
            .firstWhere((i) => i?.id == target.id, orElse: () => null);
        if (inv == null) return null;
        return PurchaseInvoiceQuickPeekDrawer(
          invoice: inv,
          onClose: () => setState(() => _peekTarget = null),
          onEdit: () {
            setState(() => _peekTarget = null);
            workspace.openPurchaseInvoiceEditorTab(
              invoiceId: inv.id,
              titleOverride: 'تعديل ${inv.code}',
            );
          },
          onRecordPayment: () {
            setState(() => _peekTarget = null);
            workspace.openPurchaseInvoiceEditorTab(
              invoiceId: inv.id,
              titleOverride: 'سداد ${inv.code}',
            );
          },
          onCancelInvoice: () {
            ref
                .read(purchaseInvoicesProvider.notifier)
                .cancelInvoice(inv.id, 'إلغاء من مركز التقارير');
            setState(() => _peekTarget = null);
          },
          onOpenPurchaseOrder: (poId) {
            setState(() => _peekTarget = null);
            workspace.openPurchaseOrderEditorTab(orderId: poId);
          },
        );
      case PurchasingReportDocType.pr:
        final ret = ref
            .watch(purchaseReturnsProvider)
            .cast<PurchaseReturn?>()
            .firstWhere((r) => r?.id == target.id, orElse: () => null);
        if (ret == null) return null;
        return PurchaseReturnQuickPeekDrawer(
          purchaseReturn: ret,
          onClose: () => setState(() => _peekTarget = null),
          onEdit: () {
            setState(() => _peekTarget = null);
            workspace.openPurchaseReturnEditorTab(
              returnId: ret.id,
              titleOverride: 'مرتجع ${ret.code}',
            );
          },
          onCancelReturn: () {
            ref
                .read(purchaseReturnsProvider.notifier)
                .cancelReturn(ret.id, 'إلغاء من مركز التقارير');
            setState(() => _peekTarget = null);
          },
          onDeleteDraft: ret.status == PurchaseReturnStatus.draft
              ? () {
                  ref.read(purchaseReturnsProvider.notifier).deleteDraft(ret.id);
                  setState(() => _peekTarget = null);
                }
              : null,
          onOpenSourceInvoice: (invId) {
            setState(() => _peekTarget = null);
            workspace.openPurchaseInvoiceEditorTab(invoiceId: invId);
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final state = ref.watch(purchasingDocumentsReportProvider);
    final notifier = ref.read(purchasingDocumentsReportProvider.notifier);
    final result = ref.watch(purchasingDocumentsResultProvider);
    final rawDocs = ref.watch(purchasingDocumentsRawProvider);
    final kpis = ref.watch(purchasingDocumentsKpiProvider);
    final blindMode =
        ref.watch(purchasingControlSettingsProvider).blindReceivingMode;
    final isBlindMasked = blindMode && state.isStrictGrnFilter;
    final visibleCols = state.visibleColumns(blindReceivingMode: blindMode);

    final presets = ref
        .watch(reportPresetsProvider)
        .where((p) => p.reportId == kPurchasingDocumentsReportId)
        .toList(growable: false);

    final warehouses = ref.watch(warehousesProvider);
    final suppliers = [
      for (final p in ref.watch(partnersProvider))
        if (p.isSupplier) p,
    ];
    final distinctStatuses = {
      for (final r in rawDocs) r.statusLabel,
    }.toList()
      ..sort();

    final drawer = _buildPeekDrawer(context, blindMode);

    // Avoid misleading mixed-type summation in table totals footer
    final mixedTotalsOverride = state.isMixedDocTypes
        ? <String, String>{
            'netTotal':
                'صافي PI-PR: ${WatadProduct.formatNumber(kpis.netPurchases)} ج.م',
            'grossAmount': '—',
            'discountAmount': '—',
            'totalQty': '—',
            'paidAmount': '—',
            'remainingAmount': '—',
          }
        : null;

    return Stack(
      children: [
        SizedBox.expand(
          child: Material(
            color: colors.canvas,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Compact Single-Row Top Header with Inline Presets
                WatadReportHeaderBar(
                  title: 'تقرير مستندات وحركة المشتريات',
                  icon: Icons.receipt_long_outlined,
                  accentPalette: colors.indigo,
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: purchasingDocumentsColumns.length,
                  filtersExpanded: _filtersExpanded,
                  activeFilterCount: state.activeFilterCount,
                  onToggleFilters: () =>
                      setState(() => _filtersExpanded = !_filtersExpanded),
                  onSavePreset: _openSavePresetDialog,
                  inlineCenterStrip: WatadReportInlinePresetsStrip(
                    presets: presets,
                    activePresetId: state.activePresetId,
                    onApplyPreset: notifier.applyPreset,
                    onDeleteCustomPreset: (id) => ref
                        .read(reportPresetsProvider.notifier)
                        .deleteCustomPreset(id),
                  ),
                  leadingBadge: isBlindMasked
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.amber.tintBg,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: colors.amber.tintBorder),
                          ),
                          child: Text(
                            'استلام أعمى',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  fontSize: 10.5,
                                  color: colors.amber.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        )
                      : null,
                ),

                // 2. Slim KPI Strip
                WatadReportKpiStrip(
                  items: [
                    WatadReportKpiItem(
                      label: 'إجمالي المستندات',
                      value: '${kpis.totalDocsCount} مستند',
                      palette: colors.blue,
                      icon: Icons.description_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'فواتير الشراء المعتمدة',
                      value: isBlindMasked
                          ? 'مخفي'
                          : '${WatadProduct.formatNumber(kpis.totalInvoicesNet)} ج.م',
                      palette: colors.emerald,
                      icon: Icons.shopping_bag_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'مرتجعات المشتريات',
                      value: isBlindMasked
                          ? 'مخفي'
                          : '${WatadProduct.formatNumber(kpis.totalReturnsNet)} ج.م',
                      palette: colors.rose,
                      icon: Icons.assignment_return_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'صافي المشتريات (PI - PR)',
                      value: isBlindMasked
                          ? 'مخفي'
                          : '${WatadProduct.formatNumber(kpis.netPurchases)} ج.م',
                      palette: colors.indigo,
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'الرصيد الآجل المتبقي',
                      value: isBlindMasked
                          ? 'مخفي'
                          : '${WatadProduct.formatNumber(kpis.totalUnpaidCredit)} ج.م',
                      palette: kpis.totalUnpaidCredit > 0
                          ? colors.amber
                          : colors.teal,
                      icon: Icons.credit_score_outlined,
                    ),
                  ],
                ),

                // 3. Tight 36px-Aligned Filter Bar
                if (_filtersExpanded)
                  WatadReportFilterBar(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        SizedBox(
                          width: 180,
                          child: WatadTextField(
                            label: 'بحث',
                            controller: _searchCtrl,
                            hintText: 'رقم المستند أو المورد...',
                            prefixIcon: const Icon(Icons.search, size: 15),
                            onChanged: notifier.setSearchQuery,
                          ),
                        ),
                        WatadCompactDateRangeFields(
                          startDate: state.startDate,
                          endDate: state.endDate,
                          fieldWidth: 144,
                          toastController: _toast,
                          onChanged: notifier.setDateRange,
                        ),
                        SizedBox(
                          width: 165,
                          child: WatadDropdownField<String?>(
                            label: 'المورد',
                            value: suppliers
                                    .any((s) => s.id == state.supplierId)
                                ? state.supplierId
                                : null,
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
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: notifier.setSupplierId,
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: WatadDropdownField<String?>(
                            label: 'المخزن',
                            value: warehouses
                                    .any((w) => w.id == state.warehouseId)
                                ? state.warehouseId
                                : null,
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
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: notifier.setWarehouseId,
                          ),
                        ),
                        SizedBox(
                          width: 142,
                          child: WatadDropdownField<PurchasingReportDocType?>(
                            label: 'نوع المستند',
                            value: state.singleDocType,
                            items: [
                              const DropdownMenuItem<PurchasingReportDocType?>(
                                value: null,
                                child: Text('الكل'),
                              ),
                              for (final dt in PurchasingReportDocType.values)
                                DropdownMenuItem<PurchasingReportDocType?>(
                                  value: dt,
                                  child: Text('${dt.labelAr} (${dt.shortCode})'),
                                ),
                            ],
                            onChanged: notifier.setSingleDocType,
                          ),
                        ),
                        SizedBox(
                          width: 140,
                          child:
                              WatadDropdownField<PurchasingReportPaymentFilter>(
                            label: 'طريقة الدفع',
                            value: state.paymentFilter,
                            items: [
                              for (final pf
                                  in PurchasingReportPaymentFilter.values)
                                DropdownMenuItem(
                                  value: pf,
                                  child: Text(pf.labelAr),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) notifier.setPaymentFilter(v);
                            },
                          ),
                        ),
                        SizedBox(
                          width: 140,
                          child: WatadDropdownField<String?>(
                            label: 'الحالة',
                            value: distinctStatuses
                                    .contains(state.statusFilter)
                                ? state.statusFilter
                                : null,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('كل الحالات'),
                              ),
                              for (final st in distinctStatuses)
                                DropdownMenuItem<String?>(
                                  value: st,
                                  child: Text(
                                    st,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: notifier.setStatusFilter,
                          ),
                        ),
                        SizedBox(
                          width: 142,
                          child: WatadDropdownField<PurchasingReportGroupBy>(
                            label: 'تجميع حسب',
                            value: state.groupBy,
                            items: [
                              for (final g in PurchasingReportGroupBy.values)
                                DropdownMenuItem(
                                  value: g,
                                  child: Text(g.labelAr),
                                ),
                            ],
                            onChanged: (g) {
                              if (g != null) notifier.setGroupBy(g);
                            },
                          ),
                        ),
                        if (state.hasActiveFilters)
                          SizedBox(
                            height: 36,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                _searchCtrl.clear();
                                notifier.resetFilters();
                              },
                              icon: const Icon(Icons.refresh, size: 15),
                              label: const Text('إعادة ضبط'),
                            ),
                          ),
                      ],
                    ),
                  ),

                // 4. Expanded Data Table Workspace
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: WatadReportTableView<PurchasingDocumentReportRow>(
                      visibleColumns: visibleCols,
                      result: result,
                      sortColumnId: state.sortColumnId,
                      sortAscending: state.sortAscending,
                      onSortColumn: notifier.toggleSort,
                      grandTotalLabel: state.isMixedDocTypes
                          ? 'ملخص الفواتير (${result.totalRowCount})'
                          : null,
                      grandTotalOverrides: mixedTotalsOverride,
                      selectedRowPredicate: (r) =>
                          _peekTarget?.type == r.docType &&
                          _peekTarget?.id == r.docId,
                      onRowTap: (row) => setState(() {
                        _peekTarget = (type: row.docType, id: row.docId);
                      }),
                    ),
                  ),
                ),

                // 5. Pinned Bottom Footer
                WatadReportBottomFooter(
                  footerKey:
                      const Key('purchasing_documents_report_bottom_footer'),
                  statPills: [
                    WatadReportFooterStatPill(
                      label: 'المستندات',
                      value: '${result.totalRowCount}',
                      palette: colors.blue,
                    ),
                    if (!isBlindMasked) ...[
                      WatadReportFooterStatPill(
                        label: 'صافي الفواتير',
                        value:
                            '${WatadProduct.formatNumber(kpis.totalInvoicesNet)} ج.م',
                        palette: colors.emerald,
                      ),
                      WatadReportFooterStatPill(
                        label: 'صافي المشتريات',
                        value:
                            '${WatadProduct.formatNumber(kpis.netPurchases)} ج.م',
                        palette: colors.indigo,
                      ),
                    ],
                  ],
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: purchasingDocumentsColumns.length,
                  hasRows: result.totalRowCount > 0,
                  onOpenColumnChooser: () => _openColumnChooser(blindMode),
                  onExportExcel: _exportExcel,
                  onOpenPdfPreview: _openPdfPreview,
                ),
              ],
            ),
          ),
        ),
        if (drawer != null)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _peekTarget = null),
              child: Container(
                color: colors.scrim,
                alignment: AlignmentDirectional.centerEnd,
                child: GestureDetector(
                  onTap: () {},
                  child: drawer,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
