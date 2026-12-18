import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../inventory_ops/models/stocktake_models.dart';
import '../../inventory_ops/presentation/widgets/stocktake_quick_peek_drawer.dart';
import '../../inventory_ops/providers/stocktakes_provider.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../models/watad_report_date_range.dart';
import '../presentation/widgets/watad_compact_date_range_fields.dart';
import '../presentation/widgets/watad_report_chrome.dart';
import '../presentation/widgets/watad_report_column_chooser_dialog.dart';
import '../presentation/widgets/watad_report_pdf_preview_dialog.dart';
import '../presentation/widgets/watad_report_table_view.dart';
import '../providers/report_presets_provider.dart';
import '../providers/stocktake_variance_report_provider.dart';

/// Stocktake Variance Report (`تقرير الفروق الجردية`) wired into Phase 9A Report Engine.
class StocktakeVarianceReportScreen extends ConsumerStatefulWidget {
  const StocktakeVarianceReportScreen({super.key});

  @override
  ConsumerState<StocktakeVarianceReportScreen> createState() =>
      _StocktakeVarianceReportScreenState();
}

class _StocktakeVarianceReportScreenState
    extends ConsumerState<StocktakeVarianceReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  bool _filtersExpanded = true;
  bool _modalOpen = false;
  String? _peekSessionId;

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(stocktakeVarianceReportProvider).searchQuery;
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
    StocktakeVarianceReportState state,
    List<dynamic> warehouses,
  ) {
    final map = <String, String>{};
    if (state.searchQuery.trim().isNotEmpty) {
      map['بحث'] = state.searchQuery.trim();
    }
    if (state.startDate != null) {
      map['من تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.startDate!);
    }
    if (state.endDate != null) {
      map['إلى تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.endDate!);
    }
    if (state.warehouseId != null) {
      for (final w in warehouses) {
        if (w.id == state.warehouseId) {
          map['المخزن'] = w.name;
          break;
        }
      }
    }
    map['الفلتر'] = state.varianceFilter.labelAr;
    if (state.groupBy != StocktakeVarianceGroupBy.none) {
      map['التجميع'] = state.groupBy.labelAr;
    }
    return map;
  }

  Future<void> _openColumnChooser() async {
    final state = ref.read(stocktakeVarianceReportProvider);
    final notifier = ref.read(stocktakeVarianceReportProvider.notifier);
    _modalOpen = true;
    final selected =
        await WatadReportColumnChooserDialog.show<StocktakeVarianceReportRow>(
      context,
      allColumns: stocktakeVarianceColumns,
      selectedColumnIds: state.visibleColumnIds,
      defaultColumnIds: ReportPresetsNotifier.builtInStocktakeVariancePresets
          .firstWhere((p) => p.id == 'preset_stk_all')
          .visibleColumnIds,
      essentialColumnIds: const [
        'sessionCode',
        'productCode',
        'productName',
        'systemQty',
        'countedQty',
        'varianceQty',
        'varianceCostValue',
      ],
      onSaveCustomPreset: (saved) {
        final created = ref
            .read(reportPresetsProvider.notifier)
            .saveCustomPreset(
              reportId: kStocktakeVarianceReportId,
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
    final state = ref.read(stocktakeVarianceReportProvider);
    final created = ref.read(reportPresetsProvider.notifier).saveCustomPreset(
          reportId: kStocktakeVarianceReportId,
          name: name.trim(),
          visibleColumnIds: state.visibleColumnIds,
          groupByKey: state.groupBy.key,
          sortColumnId: state.sortColumnId,
          sortAscending: state.sortAscending,
        );
    ref.read(stocktakeVarianceReportProvider.notifier).applyPreset(created);
    _toast.show(
      context,
      message: 'تم حفظ القالب "${created.name}"',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _openPdfPreview() async {
    final state = ref.read(stocktakeVarianceReportProvider);
    final result = ref.read(stocktakeVarianceFilteredResultProvider);
    final warehouses = ref.read(warehousesProvider);

    _modalOpen = true;
    await WatadReportPdfPreviewDialog.show<StocktakeVarianceReportRow>(
      context,
      reportTitle: 'تقرير الفروق الجردية',
      storeName: 'مول البركة',
      activeFiltersSummary: _buildFiltersSummary(state, warehouses),
      visibleColumns: state.visibleColumns,
      result: result,
      entityCode: 'STK-VAR-RPT',
    );
    _modalOpen = false;
  }

  Future<void> _exportExcel() async {
    final state = ref.read(stocktakeVarianceReportProvider);
    final result = ref.read(stocktakeVarianceFilteredResultProvider);
    final warehouses = ref.read(warehousesProvider);

    await exportWatadReportExcel<StocktakeVarianceReportRow>(
      context: context,
      ref: ref,
      toast: _toast,
      reportTitle: 'تقرير الفروق الجردية',
      sheetName: 'الفروق الجردية',
      filePrefix: 'Watad_Stocktake_Variance',
      entityCode: 'STK-VAR-RPT',
      activeFiltersSummary: _buildFiltersSummary(state, warehouses),
      visibleColumns: state.visibleColumns,
      result: result,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final state = ref.watch(stocktakeVarianceReportProvider);
    final notifier = ref.read(stocktakeVarianceReportProvider.notifier);
    final result = ref.watch(stocktakeVarianceFilteredResultProvider);
    final kpis = ref.watch(stocktakeVarianceKpiProvider);
    final warehouses = ref.watch(warehousesProvider);
    final presets = ref
        .watch(reportPresetsProvider)
        .where((p) => p.reportId == kStocktakeVarianceReportId)
        .toList(growable: false);

    final visibleCols = state.visibleColumns;
    StocktakeSession? peekSession;
    if (_peekSessionId != null) {
      peekSession = ref
          .watch(stocktakesProvider)
          .cast<StocktakeSession?>()
          .firstWhere((s) => s?.id == _peekSessionId, orElse: () => null);
    }

    return Stack(
      children: [
        SizedBox.expand(
          child: Material(
            color: colors.canvas,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Compact Header with Inline Presets
                WatadReportHeaderBar(
                  title: 'تقرير الفروق الجردية',
                  icon: Icons.fact_check_outlined,
                  accentPalette: colors.indigo,
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: stocktakeVarianceColumns.length,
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
                ),

                // 2. Slim KPI Strip
                WatadReportKpiStrip(
                  items: [
                    WatadReportKpiItem(
                      label: 'البنود المعروضة',
                      value: '${kpis.totalLines}',
                      palette: colors.blue,
                      icon: Icons.list_alt_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'بنود العجز',
                      value:
                          '${kpis.shortageCount} • ${WatadProduct.formatNumber(kpis.shortageCostTotal)} ج.م',
                      palette: colors.rose,
                      icon: Icons.trending_down_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'بنود الزيادة',
                      value:
                          '${kpis.surplusCount} • ${WatadProduct.formatNumber(kpis.surplusCostTotal)} ج.م',
                      palette: colors.emerald,
                      icon: Icons.trending_up_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'صافي قيمة الفروقات',
                      value:
                          '${WatadProduct.formatNumber(kpis.netVarianceCostTotal)} ج.م',
                      palette: kpis.netVarianceCostTotal < 0
                          ? colors.rose
                          : colors.indigo,
                      icon: Icons.balance_outlined,
                    ),
                  ],
                ),

                // 3. Compact 36px-Aligned Filter Bar
                if (_filtersExpanded)
                  WatadReportFilterBar(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        SizedBox(
                          width: 195,
                          child: WatadTextField(
                            label: 'بحث',
                            controller: _searchCtrl,
                            hintText: 'كود جلسة، صنف، باركود...',
                            prefixIcon: const Icon(Icons.search, size: 15),
                            suffixIcon: state.searchQuery.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      notifier.setSearchQuery('');
                                    },
                                    icon: const Icon(Icons.close, size: 14),
                                  )
                                : null,
                            onChanged: notifier.setSearchQuery,
                          ),
                        ),
                        WatadCompactDateRangeFields(
                          startLabel: 'من تاريخ',
                          endLabel: 'إلى تاريخ',
                          startDate: state.startDate,
                          endDate: state.endDate,
                          fieldWidth: 142,
                          toastController: _toast,
                          onChanged: notifier.setDateRange,
                        ),
                        SizedBox(
                          width: 155,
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
                          width: 148,
                          child: WatadDropdownField<StocktakeVarianceTypeFilter>(
                            label: 'نوع الفرق',
                            value: state.varianceFilter,
                            items: [
                              for (final v in StocktakeVarianceTypeFilter.values)
                                DropdownMenuItem(
                                  value: v,
                                  child: Text(v.labelAr),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) notifier.setVarianceFilter(v);
                            },
                          ),
                        ),
                        WatadMerchandiseFilterBar(
                          selection: state.merchandiseFilter,
                          onChanged: notifier.setMerchandiseFilter,
                          showLabels: true,
                          itemWidthOverride: 142,
                        ),
                        SizedBox(
                          width: 155,
                          child: WatadDropdownField<StocktakeVarianceGroupBy>(
                            label: 'تجميع حسب',
                            value: state.groupBy,
                            items: [
                              for (final g in StocktakeVarianceGroupBy.values)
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
                    child: WatadReportTableView<StocktakeVarianceReportRow>(
                      visibleColumns: visibleCols,
                      result: result,
                      sortColumnId: state.sortColumnId,
                      sortAscending: state.sortAscending,
                      onSortColumn: notifier.toggleSort,
                      selectedRowPredicate: (r) =>
                          _peekSessionId == r.sessionId,
                      onRowTap: (row) => setState(() {
                        _peekSessionId = row.sessionId;
                      }),
                    ),
                  ),
                ),

                // 5. Pinned Bottom Footer
                WatadReportBottomFooter(
                  footerKey:
                      const Key('stocktake_variance_report_bottom_footer'),
                  statPills: [
                    WatadReportFooterStatPill(
                      label: 'البنود',
                      value: '${result.totalRowCount}',
                      palette: colors.blue,
                    ),
                    WatadReportFooterStatPill(
                      label: 'العجز',
                      value:
                          '${WatadProduct.formatNumber(kpis.shortageCostTotal)} ج.م',
                      palette: colors.rose,
                    ),
                    WatadReportFooterStatPill(
                      label: 'الزيادة',
                      value:
                          '${WatadProduct.formatNumber(kpis.surplusCostTotal)} ج.م',
                      palette: colors.emerald,
                    ),
                  ],
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: stocktakeVarianceColumns.length,
                  hasRows: result.totalRowCount > 0,
                  onOpenColumnChooser: _openColumnChooser,
                  onExportExcel: _exportExcel,
                  onOpenPdfPreview: _openPdfPreview,
                ),
              ],
            ),
          ),
        ),

        if (peekSession != null)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _peekSessionId = null),
              child: Container(
                color: colors.scrim,
                alignment: AlignmentDirectional.centerEnd,
                child: GestureDetector(
                  onTap: () {},
                  child: StocktakeQuickPeekDrawer(
                    session: peekSession,
                    onClose: () => setState(() => _peekSessionId = null),
                    onOpenEditor: () {
                      final s = peekSession!;
                      setState(() => _peekSessionId = null);
                      ref.read(workspaceProvider.notifier).openStocktakeEditorTab(
                            sessionId: s.id,
                            titleOverride: 'جرد ${s.code}',
                          );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
