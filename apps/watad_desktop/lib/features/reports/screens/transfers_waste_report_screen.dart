import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../inventory_ops/models/inventory_ops_models.dart';
import '../../inventory_ops/presentation/widgets/warehouse_transfer_quick_peek_drawer.dart';
import '../../inventory_ops/presentation/widgets/waste_adjustment_quick_peek_drawer.dart';
import '../../inventory_ops/providers/inventory_ops_providers.dart';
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
import '../providers/transfers_waste_report_provider.dart';

/// Unified Analytics Report for Inter-Warehouse Transfers & Waste/Damage Adjustments
/// wired to Phase 9A Report Engine (`Excel` + Arabic RTL `PDF`) & Quick Peek Drill-Down.
class TransfersWasteReportScreen extends ConsumerStatefulWidget {
  const TransfersWasteReportScreen({super.key});

  @override
  ConsumerState<TransfersWasteReportScreen> createState() =>
      _TransfersWasteReportScreenState();
}

class _TransfersWasteReportScreenState
    extends ConsumerState<TransfersWasteReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  bool _filtersExpanded = true;
  bool _modalOpen = false;
  ({InventoryOpsDocKind kind, String docId})? _peekTarget;

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(transfersWasteReportProvider).searchQuery;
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

  String _fmtQty(double v) => v % 1 == 0
      ? WatadProduct.formatNumber(v, decimals: 0)
      : WatadProduct.formatNumber(v, decimals: 2);

  Map<String, String> _buildFiltersSummary(
    TransfersWasteReportState state,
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
    if (state.docKindFilter != null) {
      map['العملية'] = state.docKindFilter!.labelAr;
    }
    if (state.warehouseId != null) {
      for (final w in warehouses) {
        if (w.id == state.warehouseId) {
          map['المخزن'] = w.name;
          break;
        }
      }
    }
    if (state.wasteReasonFilter != null) {
      map['سبب الهالك'] = state.wasteReasonFilter!.arabicLabel;
    }
    if (state.groupBy != InventoryOpsGroupBy.none) {
      map['التجميع'] = state.groupBy.labelAr;
    }
    return map;
  }

  Future<void> _openColumnChooser() async {
    final state = ref.read(transfersWasteReportProvider);
    final notifier = ref.read(transfersWasteReportProvider.notifier);
    _modalOpen = true;
    final selected =
        await WatadReportColumnChooserDialog.show<InventoryOpsReportRow>(
      context,
      allColumns: transfersWasteColumns,
      selectedColumnIds: state.visibleColumnIds,
      defaultColumnIds: ReportPresetsNotifier.builtInTransfersWastePresets
          .firstWhere((p) => p.id == 'preset_tw_all')
          .visibleColumnIds,
      essentialColumnIds: const [
        'docKind',
        'docCode',
        'docDate',
        'productName',
        'quantity',
        'totalCostValue',
      ],
      onSaveCustomPreset: (saved) {
        final created = ref
            .read(reportPresetsProvider.notifier)
            .saveCustomPreset(
              reportId: kTransfersWasteReportId,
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
    final state = ref.read(transfersWasteReportProvider);
    final created = ref.read(reportPresetsProvider.notifier).saveCustomPreset(
          reportId: kTransfersWasteReportId,
          name: name.trim(),
          visibleColumnIds: state.visibleColumnIds,
          groupByKey: state.groupBy.key,
          sortColumnId: state.sortColumnId,
          sortAscending: state.sortAscending,
        );
    ref.read(transfersWasteReportProvider.notifier).applyPreset(created);
    _toast.show(
      context,
      message: 'تم حفظ القالب "${created.name}"',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _openPdfPreview() async {
    final state = ref.read(transfersWasteReportProvider);
    final result = ref.read(transfersWasteFilteredResultProvider);
    final warehouses = ref.read(warehousesProvider);

    _modalOpen = true;
    await WatadReportPdfPreviewDialog.show<InventoryOpsReportRow>(
      context,
      reportTitle: 'تقرير الهالك والتحويلات',
      storeName: 'مول البركة',
      activeFiltersSummary: _buildFiltersSummary(state, warehouses),
      visibleColumns: state.visibleColumns,
      result: result,
      entityCode: 'INV-TRN-WST-RPT',
    );
    _modalOpen = false;
  }

  Future<void> _exportExcel() async {
    final state = ref.read(transfersWasteReportProvider);
    final result = ref.read(transfersWasteFilteredResultProvider);
    final warehouses = ref.read(warehousesProvider);

    await exportWatadReportExcel<InventoryOpsReportRow>(
      context: context,
      ref: ref,
      toast: _toast,
      reportTitle: 'تقرير الهالك والتحويلات',
      sheetName: 'الهالك والتحويلات',
      filePrefix: 'Watad_Transfers_Waste',
      entityCode: 'INV-TRN-WST-RPT',
      activeFiltersSummary: _buildFiltersSummary(state, warehouses),
      visibleColumns: state.visibleColumns,
      result: result,
    );
  }

  Widget? _buildQuickPeekDrawer() {
    final target = _peekTarget;
    if (target == null) return null;
    final workspace = ref.read(workspaceProvider.notifier);

    if (target.kind == InventoryOpsDocKind.transfer) {
      final trn = ref
          .watch(warehouseTransfersProvider)
          .cast<WarehouseTransfer?>()
          .firstWhere((t) => t?.id == target.docId, orElse: () => null);
      if (trn == null) return null;
      return WarehouseTransferQuickPeekDrawer(
        transfer: trn,
        onClose: () => setState(() => _peekTarget = null),
        onEditDraft: () {
          setState(() => _peekTarget = null);
          workspace.openWarehouseTransferEditorTab(
            transferId: trn.id,
            titleOverride: 'تحويل ${trn.code}',
          );
        },
      );
    } else {
      final wst = ref
          .watch(wasteAdjustmentsProvider)
          .cast<WasteAdjustment?>()
          .firstWhere((w) => w?.id == target.docId, orElse: () => null);
      if (wst == null) return null;
      return WasteAdjustmentQuickPeekDrawer(
        adjustment: wst,
        onClose: () => setState(() => _peekTarget = null),
        onEditDraft: () {
          setState(() => _peekTarget = null);
          workspace.openWasteAdjustmentEditorTab(
            adjustmentId: wst.id,
            titleOverride: 'هالك ${wst.code}',
          );
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final state = ref.watch(transfersWasteReportProvider);
    final notifier = ref.read(transfersWasteReportProvider.notifier);
    final result = ref.watch(transfersWasteFilteredResultProvider);
    final kpis = ref.watch(transfersWasteKpiProvider);
    final warehouses = ref.watch(warehousesProvider);
    final presets = ref
        .watch(reportPresetsProvider)
        .where((p) => p.reportId == kTransfersWasteReportId)
        .toList(growable: false);

    final visibleCols = state.visibleColumns;
    final drawer = _buildQuickPeekDrawer();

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
                  title: 'تقرير الهالك والتحويلات',
                  icon: Icons.swap_horiz_outlined,
                  accentPalette: colors.rose,
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: transfersWasteColumns.length,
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
                      label: 'الأسطر المعروضة',
                      value: '${kpis.totalRows}',
                      palette: colors.blue,
                      icon: Icons.format_list_numbered_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'كميات التحويلات',
                      value: _fmtQty(kpis.transferredQty),
                      palette: colors.indigo,
                      icon: Icons.swap_horiz_rounded,
                    ),
                    WatadReportKpiItem(
                      label: 'قيمة المنقول بالتكلفة',
                      value:
                          '${WatadProduct.formatNumber(kpis.transferredCost)} ج.م',
                      palette: colors.teal,
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'وحدات الهالك والتالف',
                      value: _fmtQty(kpis.wastedQty),
                      palette: colors.amber,
                      icon: Icons.delete_sweep_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'خسائر الهالك بالتكلفة',
                      value:
                          '${WatadProduct.formatNumber(kpis.wastedCostLoss)} ج.م',
                      palette: colors.rose,
                      icon: Icons.trending_down_outlined,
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
                            hintText: 'كود، صنف، مخزن، ملاحظة...',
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
                          width: 142,
                          child: WatadDropdownField<InventoryOpsDocKind?>(
                            label: 'نوع العملية',
                            value: state.docKindFilter,
                            items: [
                              const DropdownMenuItem<InventoryOpsDocKind?>(
                                value: null,
                                child: Text('الكل'),
                              ),
                              for (final k in InventoryOpsDocKind.values)
                                DropdownMenuItem<InventoryOpsDocKind?>(
                                  value: k,
                                  child: Text(k.labelAr),
                                ),
                            ],
                            onChanged: notifier.setDocKindFilter,
                          ),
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
                          width: 162,
                          child: WatadDropdownField<WasteReason?>(
                            label: 'سبب الهالك',
                            value: state.wasteReasonFilter,
                            items: [
                              const DropdownMenuItem<WasteReason?>(
                                value: null,
                                child: Text('كل الأسباب'),
                              ),
                              for (final r in WasteReason.values)
                                DropdownMenuItem<WasteReason?>(
                                  value: r,
                                  child: Text(
                                    r.arabicLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: notifier.setWasteReasonFilter,
                          ),
                        ),
                        WatadMerchandiseFilterBar(
                          selection: state.merchandiseFilter,
                          onChanged: notifier.setMerchandiseFilter,
                          showLabels: true,
                          itemWidthOverride: 142,
                        ),
                        SizedBox(
                          width: 165,
                          child: WatadDropdownField<InventoryOpsGroupBy>(
                            label: 'تجميع حسب',
                            value: state.groupBy,
                            items: [
                              for (final g in InventoryOpsGroupBy.values)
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
                    child: WatadReportTableView<InventoryOpsReportRow>(
                      visibleColumns: visibleCols,
                      result: result,
                      sortColumnId: state.sortColumnId,
                      sortAscending: state.sortAscending,
                      onSortColumn: notifier.toggleSort,
                      selectedRowPredicate: (r) =>
                          _peekTarget?.kind == r.docKind &&
                          _peekTarget?.docId == r.docId,
                      onRowTap: (row) => setState(() {
                        _peekTarget = (kind: row.docKind, docId: row.docId);
                      }),
                    ),
                  ),
                ),

                // 5. Pinned Bottom Footer
                WatadReportBottomFooter(
                  footerKey:
                      const Key('transfers_waste_report_bottom_footer'),
                  statPills: [
                    WatadReportFooterStatPill(
                      label: 'الأسطر',
                      value: '${result.totalRowCount}',
                      palette: colors.blue,
                    ),
                    WatadReportFooterStatPill(
                      label: 'قيمة المنقول',
                      value:
                          '${WatadProduct.formatNumber(kpis.transferredCost)} ج.م',
                      palette: colors.indigo,
                    ),
                    WatadReportFooterStatPill(
                      label: 'خسارة الهالك',
                      value:
                          '${WatadProduct.formatNumber(kpis.wastedCostLoss)} ج.م',
                      palette: colors.rose,
                    ),
                  ],
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: transfersWasteColumns.length,
                  hasRows: result.totalRowCount > 0,
                  onOpenColumnChooser: _openColumnChooser,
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
