import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/providers/partners_provider.dart';
import '../../pos/models/pos_models.dart';
import '../../pos/presentation/widgets/pos_shift_z_report_drawer.dart';
import '../../pos/providers/pos_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/widgets/product_quick_peek_drawer.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../models/watad_report_column.dart';
import '../models/watad_report_date_range.dart';
import '../presentation/widgets/watad_compact_date_range_fields.dart';
import '../presentation/widgets/watad_report_chrome.dart';
import '../presentation/widgets/watad_report_column_chooser_dialog.dart';
import '../presentation/widgets/watad_report_pdf_preview_dialog.dart';
import '../presentation/widgets/watad_report_table_view.dart';
import '../providers/report_presets_provider.dart';
import '../providers/sales_analytics_report_provider.dart';

/// Multi-view Sales, Profitability, Categories, Daily Summary & Cashier Shifts Analytics
/// with inline view mode switcher in the header and compact 36px-aligned filter bar.
class SalesAnalyticsReportScreen extends ConsumerStatefulWidget {
  const SalesAnalyticsReportScreen({super.key});

  @override
  ConsumerState<SalesAnalyticsReportScreen> createState() =>
      _SalesAnalyticsReportScreenState();
}

class _SalesAnalyticsReportScreenState
    extends ConsumerState<SalesAnalyticsReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  bool _filtersExpanded = true;
  bool _modalOpen = false;
  WatadProduct? _peekProduct;
  PosShift? _peekShift;

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(salesAnalyticsReportProvider).searchQuery;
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

  Map<String, String> _buildFiltersSummary(SalesAnalyticsReportState state) {
    final map = <String, String>{
      'العرض': state.viewMode.labelAr,
    };
    if (state.startDate != null) {
      map['من تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.startDate!);
    }
    if (state.endDate != null) {
      map['إلى تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.endDate!);
    }
    if (state.paymentMethodFilter != null) {
      map['الدفع'] = state.paymentMethodFilter!.labelAr;
    }
    if (state.cashierFilter != null) {
      map['الكاشير'] = state.cashierFilter!;
    }
    if (state.onlyActivePromos) {
      map['العروض'] = 'أصناف العروض فقط';
    }
    if (state.searchQuery.trim().isNotEmpty) {
      map['بحث'] = state.searchQuery.trim();
    }
    return map;
  }

  Future<void> _openColumnChooser() async {
    final state = ref.read(salesAnalyticsReportProvider);
    final notifier = ref.read(salesAnalyticsReportProvider.notifier);

    Future<List<String>?> openFor<T>({
      required List<WatadReportColumn<T>> allCols,
      required List<String> selectedIds,
      required List<String> essentialIds,
    }) async {
      final defaultIds = ReportPresetsNotifier.builtInSalesPresets
          .firstWhere((p) => p.reportId == state.viewMode.reportId)
          .visibleColumnIds;
      _modalOpen = true;
      final res = await WatadReportColumnChooserDialog.show<T>(
        context,
        allColumns: allCols,
        selectedColumnIds: selectedIds,
        defaultColumnIds: defaultIds,
        essentialColumnIds: essentialIds,
        onSaveCustomPreset: (saved) {
          final created = ref
              .read(reportPresetsProvider.notifier)
              .saveCustomPreset(
                reportId: state.viewMode.reportId,
                name: saved.name,
                visibleColumnIds: saved.columnIds,
                sortColumnId: state.activeSortCol,
                sortAscending: state.activeSortAsc,
              );
          notifier.applyPreset(created);
        },
      );
      _modalOpen = false;
      return res;
    }

    List<String>? picked;
    switch (state.viewMode) {
      case SalesAnalyticsViewMode.products:
        picked = await openFor<ProductSalesRow>(
          allCols: salesProductColumns,
          selectedIds: state.activeVisibleIds,
          essentialIds: const ['code', 'name', 'netQty', 'netSales'],
        );
      case SalesAnalyticsViewMode.categories:
        picked = await openFor<CategorySalesRow>(
          allCols: salesCategoryColumns,
          selectedIds: state.activeVisibleIds,
          essentialIds: const [
            'categoryCode',
            'categoryName',
            'netSales',
            'netProfit',
          ],
        );
      case SalesAnalyticsViewMode.daily:
        picked = await openFor<DailySalesRow>(
          allCols: salesDailyColumns,
          selectedIds: state.activeVisibleIds,
          essentialIds: const ['dateKey', 'salesInvoiceCount', 'netSalesTotal'],
        );
      case SalesAnalyticsViewMode.shifts:
        picked = await openFor<ShiftPerformanceRow>(
          allCols: salesShiftColumns,
          selectedIds: state.activeVisibleIds,
          essentialIds: const [
            'shiftCode',
            'cashierName',
            'netSales',
            'drawerVariance',
          ],
        );
    }

    if (picked != null && mounted) {
      notifier.setVisibleColumnsForCurrentView(picked);
    }
  }

  Future<void> _openSavePresetDialog() async {
    _modalOpen = true;
    final name = await showWatadReportSavePresetDialog(context);
    _modalOpen = false;
    if (name == null || name.trim().isEmpty || !mounted) return;

    final state = ref.read(salesAnalyticsReportProvider);
    final created = ref.read(reportPresetsProvider.notifier).saveCustomPreset(
          reportId: state.viewMode.reportId,
          name: name.trim(),
          visibleColumnIds: state.activeVisibleIds,
          sortColumnId: state.activeSortCol,
          sortAscending: state.activeSortAsc,
        );
    ref.read(salesAnalyticsReportProvider.notifier).applyPreset(created);
    _toast.show(
      context,
      message: 'تم حفظ القالب "${created.name}"',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _openPdfPreview() async {
    final state = ref.read(salesAnalyticsReportProvider);
    final filters = _buildFiltersSummary(state);
    _modalOpen = true;

    switch (state.viewMode) {
      case SalesAnalyticsViewMode.products:
        await WatadReportPdfPreviewDialog.show<ProductSalesRow>(
          context,
          reportTitle: 'تقرير المبيعات — ${state.viewMode.labelAr}',
          storeName: 'مول البركة',
          activeFiltersSummary: filters,
          visibleColumns: state.visibleProductCols,
          result: ref.read(salesProductResultProvider),
          entityCode: 'SALES-PROD-RPT',
        );
      case SalesAnalyticsViewMode.categories:
        await WatadReportPdfPreviewDialog.show<CategorySalesRow>(
          context,
          reportTitle: 'تقرير المبيعات — ${state.viewMode.labelAr}',
          storeName: 'مول البركة',
          activeFiltersSummary: filters,
          visibleColumns: state.visibleCategoryCols,
          result: ref.read(salesCategoryResultProvider),
          entityCode: 'SALES-CAT-RPT',
        );
      case SalesAnalyticsViewMode.daily:
        await WatadReportPdfPreviewDialog.show<DailySalesRow>(
          context,
          reportTitle: 'تقرير المبيعات — ${state.viewMode.labelAr}',
          storeName: 'مول البركة',
          activeFiltersSummary: filters,
          visibleColumns: state.visibleDailyCols,
          result: ref.read(salesDailyResultProvider),
          entityCode: 'SALES-DAY-RPT',
        );
      case SalesAnalyticsViewMode.shifts:
        await WatadReportPdfPreviewDialog.show<ShiftPerformanceRow>(
          context,
          reportTitle: 'تقرير المبيعات — ${state.viewMode.labelAr}',
          storeName: 'مول البركة',
          activeFiltersSummary: filters,
          visibleColumns: state.visibleShiftCols,
          result: ref.read(salesShiftResultProvider),
          entityCode: 'SALES-SHIFT-RPT',
        );
    }
    _modalOpen = false;
  }

  Future<void> _exportExcel() async {
    final state = ref.read(salesAnalyticsReportProvider);
    final filters = _buildFiltersSummary(state);

    switch (state.viewMode) {
      case SalesAnalyticsViewMode.products:
        await exportWatadReportExcel<ProductSalesRow>(
          context: context,
          ref: ref,
          toast: _toast,
          reportTitle: 'تقرير المبيعات — ${state.viewMode.labelAr}',
          sheetName: 'مبيعات الأصناف',
          filePrefix: 'Watad_Sales_Products',
          entityCode: 'SALES-PROD-RPT',
          activeFiltersSummary: filters,
          visibleColumns: state.visibleProductCols,
          result: ref.read(salesProductResultProvider),
        );
      case SalesAnalyticsViewMode.categories:
        await exportWatadReportExcel<CategorySalesRow>(
          context: context,
          ref: ref,
          toast: _toast,
          reportTitle: 'تقرير المبيعات — ${state.viewMode.labelAr}',
          sheetName: 'مبيعات الأقسام',
          filePrefix: 'Watad_Sales_Categories',
          entityCode: 'SALES-CAT-RPT',
          activeFiltersSummary: filters,
          visibleColumns: state.visibleCategoryCols,
          result: ref.read(salesCategoryResultProvider),
        );
      case SalesAnalyticsViewMode.daily:
        await exportWatadReportExcel<DailySalesRow>(
          context: context,
          ref: ref,
          toast: _toast,
          reportTitle: 'تقرير المبيعات — ${state.viewMode.labelAr}',
          sheetName: 'المبيعات اليومية',
          filePrefix: 'Watad_Sales_Daily',
          entityCode: 'SALES-DAY-RPT',
          activeFiltersSummary: filters,
          visibleColumns: state.visibleDailyCols,
          result: ref.read(salesDailyResultProvider),
        );
      case SalesAnalyticsViewMode.shifts:
        await exportWatadReportExcel<ShiftPerformanceRow>(
          context: context,
          ref: ref,
          toast: _toast,
          reportTitle: 'تقرير المبيعات — ${state.viewMode.labelAr}',
          sheetName: 'الورديات والكاشير',
          filePrefix: 'Watad_Sales_Shifts',
          entityCode: 'SALES-SHIFT-RPT',
          activeFiltersSummary: filters,
          visibleColumns: state.visibleShiftCols,
          result: ref.read(salesShiftResultProvider),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final state = ref.watch(salesAnalyticsReportProvider);
    final notifier = ref.read(salesAnalyticsReportProvider.notifier);
    final kpis = ref.watch(salesAnalyticsKpiProvider);

    final warehouses = ref.watch(warehousesProvider);
    final categories = ref.watch(categoriesProvider);
    final units = ref.watch(unitsProvider);
    final suppliers = [
      for (final p in ref.watch(partnersProvider))
        if (p.isSupplier) p,
    ];
    final allTx = ref.watch(posTransactionsProvider);
    final cashiers = {
      for (final s in ref.watch(posShiftsProvider)) s.cashierName,
      for (final t in allTx) t.cashierName,
    }.toList()
      ..sort();

    final customPresets = ref
        .watch(reportPresetsProvider)
        .where(
          (p) => !p.isBuiltIn && p.reportId == state.viewMode.reportId,
        )
        .toList(growable: false);

    final (
      int visibleCount,
      int totalCount,
      int activeRowCount,
      Widget tableWidget,
    ) = switch (state.viewMode) {
      SalesAnalyticsViewMode.products => () {
          final res = ref.watch(salesProductResultProvider);
          return (
            state.visibleProductCols.length,
            salesProductColumns.length,
            res.totalRowCount,
            WatadReportTableView<ProductSalesRow>(
              visibleColumns: state.visibleProductCols,
              result: res,
              sortColumnId: state.activeSortCol,
              sortAscending: state.activeSortAsc,
              onSortColumn: notifier.toggleSort,
              selectedRowPredicate: (r) => _peekProduct?.id == r.productId,
              onRowTap: (r) {
                if (r.product != null) {
                  setState(() {
                    _peekShift = null;
                    _peekProduct = r.product;
                  });
                }
              },
            ),
          );
        }(),
      SalesAnalyticsViewMode.categories => () {
          final res = ref.watch(salesCategoryResultProvider);
          return (
            state.visibleCategoryCols.length,
            salesCategoryColumns.length,
            res.totalRowCount,
            WatadReportTableView<CategorySalesRow>(
              visibleColumns: state.visibleCategoryCols,
              result: res,
              sortColumnId: state.activeSortCol,
              sortAscending: state.activeSortAsc,
              onSortColumn: notifier.toggleSort,
            ),
          );
        }(),
      SalesAnalyticsViewMode.daily => () {
          final res = ref.watch(salesDailyResultProvider);
          return (
            state.visibleDailyCols.length,
            salesDailyColumns.length,
            res.totalRowCount,
            WatadReportTableView<DailySalesRow>(
              visibleColumns: state.visibleDailyCols,
              result: res,
              sortColumnId: state.activeSortCol,
              sortAscending: state.activeSortAsc,
              onSortColumn: notifier.toggleSort,
            ),
          );
        }(),
      SalesAnalyticsViewMode.shifts => () {
          final res = ref.watch(salesShiftResultProvider);
          return (
            state.visibleShiftCols.length,
            salesShiftColumns.length,
            res.totalRowCount,
            WatadReportTableView<ShiftPerformanceRow>(
              visibleColumns: state.visibleShiftCols,
              result: res,
              sortColumnId: state.activeSortCol,
              sortAscending: state.activeSortAsc,
              onSortColumn: notifier.toggleSort,
              selectedRowPredicate: (r) => _peekShift?.id == r.shiftId,
              onRowTap: (r) => setState(() {
                _peekProduct = null;
                _peekShift = r.shift;
              }),
            ),
          );
        }(),
    };

    return Stack(
      children: [
        SizedBox.expand(
          child: Material(
            color: colors.canvas,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Compact Single-Row Top Header with Inline View Mode Tabs
                WatadReportHeaderBar(
                  title: 'تقرير المبيعات والأرباح والورديات',
                  icon: Icons.trending_up_outlined,
                  accentPalette: colors.emerald,
                  visibleColumnCount: visibleCount,
                  totalColumnCount: totalCount,
                  filtersExpanded: _filtersExpanded,
                  activeFilterCount: state.activeFilterCount,
                  onToggleFilters: () =>
                      setState(() => _filtersExpanded = !_filtersExpanded),
                  onSavePreset: _openSavePresetDialog,
                  inlineCenterStrip: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final mode in SalesAnalyticsViewMode.values) ...[
                          InkWell(
                            onTap: () => notifier.setViewMode(mode),
                            splashFactory: NoSplash.splashFactory,
                            borderRadius: BorderRadius.circular(5),
                            child: Container(
                              height: 28,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: state.viewMode == mode
                                    ? colors.emerald.tintBg
                                    : colors.panel,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: state.viewMode == mode
                                      ? colors.emerald.tintBorder
                                      : colors.border,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                mode.labelAr,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      fontSize: 11,
                                      color: state.viewMode == mode
                                          ? colors.emerald.primary
                                          : colors.textSecondary,
                                      fontWeight: state.viewMode == mode
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                ),

                // Optional custom user presets strip (shown only if user saved custom presets)
                if (customPresets.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: colors.panel,
                      border: Border(bottom: BorderSide(color: colors.border)),
                    ),
                    child: WatadReportInlinePresetsStrip(
                      presets: customPresets,
                      activePresetId: state.activePresetId,
                      onApplyPreset: notifier.applyPreset,
                      onDeleteCustomPreset: (id) => ref
                          .read(reportPresetsProvider.notifier)
                          .deleteCustomPreset(id),
                    ),
                  ),

                // 2. Slim KPI Strip
                WatadReportKpiStrip(
                  items: [
                    WatadReportKpiItem(
                      label: 'صافي المبيعات',
                      value:
                          '${WatadProduct.formatNumber(kpis.netSales)} ج.م',
                      palette: colors.emerald,
                      icon: Icons.point_of_sale_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'مرتجعات الكاشير',
                      value:
                          '${WatadProduct.formatNumber(kpis.netReturns)} ج.م',
                      palette: colors.rose,
                      icon: Icons.assignment_return_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'مجمل الربح والهامش',
                      value:
                          '${WatadProduct.formatNumber(kpis.grossProfit)} ج.م (${WatadProduct.formatNumber(kpis.profitMarginPercent, decimals: 1)}%)',
                      palette: colors.indigo,
                      icon: Icons.auto_graph_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'الفواتير ومتوسط السلة',
                      value:
                          '${kpis.netInvoiceCount} • ${WatadProduct.formatNumber(kpis.averageBasket)} ج.م',
                      palette: colors.blue,
                      icon: Icons.receipt_outlined,
                    ),
                    state.viewMode == SalesAnalyticsViewMode.shifts
                        ? WatadReportKpiItem(
                            label: 'فروق الدرج وتجاوزات PIN',
                            value:
                                '${WatadProduct.formatNumber(kpis.totalDrawerVariance)} ج.م • ${kpis.totalSupervisorOverrides} تجاوز',
                            palette: kpis.totalDrawerVariance.abs() > 0.05
                                ? colors.rose
                                : colors.teal,
                            icon: Icons.gpp_maybe_outlined,
                          )
                        : WatadReportKpiItem(
                            label: 'إجمالي الخصومات والعروض',
                            value:
                                '${WatadProduct.formatNumber(kpis.totalDiscounts)} ج.م',
                            palette: colors.amber,
                            icon: Icons.local_offer_outlined,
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
                            hintText: 'صنف، باركود، قسم، وردية...',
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
                          width: 150,
                          child: WatadDropdownField<String?>(
                            label: 'الصالة / المخزن',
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
                        if (state.viewMode == SalesAnalyticsViewMode.products ||
                            state.viewMode == SalesAnalyticsViewMode.categories)
                          SizedBox(
                            width: 160,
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
                          width: 145,
                          child: WatadDropdownField<PosPaymentMethod?>(
                            label: 'طريقة الدفع',
                            value: state.paymentMethodFilter,
                            items: [
                              const DropdownMenuItem<PosPaymentMethod?>(
                                value: null,
                                child: Text('كل الطرق'),
                              ),
                              for (final m in PosPaymentMethod.values)
                                DropdownMenuItem<PosPaymentMethod?>(
                                  value: m,
                                  child: Text(m.labelAr),
                                ),
                            ],
                            onChanged: notifier.setPaymentMethod,
                          ),
                        ),
                        SizedBox(
                          width: 145,
                          child: WatadDropdownField<String?>(
                            label: 'الكاشير',
                            value: cashiers.contains(state.cashierFilter)
                                ? state.cashierFilter
                                : null,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('كل الكاشيرية'),
                              ),
                              for (final c in cashiers)
                                DropdownMenuItem<String?>(
                                  value: c,
                                  child: Text(c),
                                ),
                            ],
                            onChanged: notifier.setCashier,
                          ),
                        ),
                        if (state.viewMode == SalesAnalyticsViewMode.categories)
                          SizedBox(
                            width: 145,
                            child: WatadDropdownField<
                                SalesCategoryAggregationLevel>(
                              label: 'مستوى التجميع',
                              value: state.categoryLevel,
                              items: [
                                for (final lvl
                                    in SalesCategoryAggregationLevel.values)
                                  DropdownMenuItem(
                                    value: lvl,
                                    child: Text(lvl.labelAr),
                                  ),
                              ],
                              onChanged: (v) {
                                if (v != null) notifier.setCategoryLevel(v);
                              },
                            ),
                          ),
                        if (state.viewMode == SalesAnalyticsViewMode.products ||
                            state.viewMode == SalesAnalyticsViewMode.categories)
                          WatadMerchandiseFilterBar(
                            selection: state.merchandiseFilter,
                            onChanged: notifier.setMerchandiseFilter,
                            showLabels: true,
                            itemWidthOverride: 142,
                          ),
                        if (state.viewMode == SalesAnalyticsViewMode.products)
                          WatadReportTogglePill(
                            label: 'عليها عروض فقط',
                            active: state.onlyActivePromos,
                            tone: colors.emerald,
                            onTap: () => notifier.setOnlyActivePromos(
                              !state.onlyActivePromos,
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

                // 4. Expanded Data Table
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: tableWidget,
                  ),
                ),

                // 5. Pinned Bottom Footer
                WatadReportBottomFooter(
                  footerKey:
                      const Key('sales_analytics_report_bottom_footer'),
                  statPills: [
                    WatadReportFooterStatPill(
                      label: 'الأسطر',
                      value: '$activeRowCount',
                      palette: colors.blue,
                    ),
                    WatadReportFooterStatPill(
                      label: 'صافي المبيعات',
                      value:
                          '${WatadProduct.formatNumber(kpis.netSales)} ج.م',
                      palette: colors.emerald,
                    ),
                    WatadReportFooterStatPill(
                      label: 'مجمل الربح',
                      value:
                          '${WatadProduct.formatNumber(kpis.grossProfit)} ج.م',
                      palette: colors.indigo,
                    ),
                  ],
                  visibleColumnCount: visibleCount,
                  totalColumnCount: totalCount,
                  hasRows: activeRowCount > 0,
                  onOpenColumnChooser: _openColumnChooser,
                  onExportExcel: _exportExcel,
                  onOpenPdfPreview: _openPdfPreview,
                ),
              ],
            ),
          ),
        ),

        if (_peekProduct != null)
          Positioned.fill(
            child: ProductQuickPeekDrawer(
              product: _peekProduct!,
              categories: categories,
              units: units,
              warehouses: warehouses,
              onClose: () => setState(() => _peekProduct = null),
              onEditInTab: () {
                final p = _peekProduct!;
                setState(() => _peekProduct = null);
                ref.read(workspaceProvider.notifier).openProductEditorTab(
                      productId: p.id,
                      titleOverride: 'تعديل: ${p.nameAr}',
                    );
              },
              onDuplicate: () {
                final p = _peekProduct!;
                setState(() => _peekProduct = null);
                ref.read(workspaceProvider.notifier).openProductEditorTab(
                      productId: p.id,
                      isDuplicate: true,
                      titleOverride: 'استنساخ: ${p.nameAr}',
                    );
              },
            ),
          ),

        if (_peekShift != null)
          Positioned.fill(
            child: PosShiftZReportDrawer(
              shift: _peekShift!,
              transactions: allTx
                  .where((t) => t.shiftId == _peekShift!.id)
                  .toList(growable: false),
              onClose: () => setState(() => _peekShift = null),
              onPrintZReport: () {
                final s = _peekShift!;
                ref.read(auditLogProvider.notifier).record(
                      module: AuditModule.pos,
                      action: AuditAction.exported,
                      severity: AuditSeverity.info,
                      entityType: 'pos_shift',
                      entityId: s.id,
                      entityCode: s.code,
                      entityTitle: 'تقرير Z-Report ${s.code}',
                      summaryAr:
                          'طباعة تقرير تقفيل الوردية ${s.code} من تحليلات المبيعات',
                    );
                _toast.show(
                  context,
                  message: 'تم إرسال تقرير Z-Report للوردية ${s.code} للطابعة',
                  tone: WatadToastTone.info,
                );
              },
            ),
          ),
      ],
    );
  }
}
