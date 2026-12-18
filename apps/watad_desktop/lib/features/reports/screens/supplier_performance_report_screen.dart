import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partner_groups_provider.dart';
import '../../partners/providers/partners_provider.dart';
import '../../partners/widgets/partner_quick_peek_drawer.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../models/watad_report_date_range.dart';
import '../presentation/widgets/watad_compact_date_range_fields.dart';
import '../presentation/widgets/watad_report_chrome.dart';
import '../presentation/widgets/watad_report_column_chooser_dialog.dart';
import '../presentation/widgets/watad_report_pdf_preview_dialog.dart';
import '../presentation/widgets/watad_report_table_view.dart';
import '../providers/report_presets_provider.dart';
import '../providers/supplier_performance_report_provider.dart';

/// Suppliers Purchases, Returns, Quality & Monthly/Annual Targets Performance Report.
class SupplierPerformanceReportScreen extends ConsumerStatefulWidget {
  const SupplierPerformanceReportScreen({super.key});

  @override
  ConsumerState<SupplierPerformanceReportScreen> createState() =>
      _SupplierPerformanceReportScreenState();
}

class _SupplierPerformanceReportScreenState
    extends ConsumerState<SupplierPerformanceReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  bool _filtersExpanded = true;
  bool _modalOpen = false;
  WatadPartner? _peekPartner;

  @override
  void initState() {
    super.initState();
    _searchCtrl.text =
        ref.read(supplierPerformanceReportProvider).searchQuery;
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
    SupplierPerformanceReportState state,
    List<WatadPartnerGroup> groups,
    List<WatadPartner> suppliers,
  ) {
    final map = <String, String>{};
    if (state.startDate != null) {
      map['من تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.startDate!);
    }
    if (state.endDate != null) {
      map['إلى تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.endDate!);
    }
    if (state.supplierId != null) {
      for (final s in suppliers) {
        if (s.id == state.supplierId) {
          map['المورد'] = s.nameAr;
          break;
        }
      }
    }
    if (state.supplierGroupId != null) {
      for (final g in groups) {
        if (g.id == state.supplierGroupId) {
          map['مجموعة الموردين'] = g.nameAr;
          break;
        }
      }
    }
    if (state.onlyWithTarget) map['التارجت'] = 'لديهم تارجت فقط';
    if (state.onlyExceededMonthlyTarget) {
      map['الإنجاز'] = 'تجاوزوا التارجت الشهري';
    }
    if (state.onlyWithReturnsOrRejections) {
      map['الجودة'] = 'عليهم مرتجعات / مرفوضات';
    }
    if (state.searchQuery.trim().isNotEmpty) {
      map['بحث'] = state.searchQuery.trim();
    }
    return map;
  }

  Future<void> _openColumnChooser() async {
    final state = ref.read(supplierPerformanceReportProvider);
    final notifier = ref.read(supplierPerformanceReportProvider.notifier);
    _modalOpen = true;
    final selected =
        await WatadReportColumnChooserDialog.show<SupplierPerformanceRow>(
      context,
      allColumns: supplierPerformanceColumns,
      selectedColumnIds: state.visibleColumnIds,
      defaultColumnIds: ReportPresetsNotifier.builtInSupplierPresets
          .firstWhere((p) => p.id == 'preset_sup_summary')
          .visibleColumnIds,
      essentialColumnIds: const [
        'supplierCode',
        'supplierName',
        'netPurchases',
        'currentBalance',
      ],
      onSaveCustomPreset: (saved) {
        final created = ref
            .read(reportPresetsProvider.notifier)
            .saveCustomPreset(
              reportId: kSupplierPerformanceReportId,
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

    final state = ref.read(supplierPerformanceReportProvider);
    final created = ref.read(reportPresetsProvider.notifier).saveCustomPreset(
          reportId: kSupplierPerformanceReportId,
          name: name.trim(),
          visibleColumnIds: state.visibleColumnIds,
          groupByKey: state.groupBy.key,
          sortColumnId: state.sortColumnId,
          sortAscending: state.sortAscending,
        );
    ref.read(supplierPerformanceReportProvider.notifier).applyPreset(created);
    _toast.show(
      context,
      message: 'تم حفظ القالب "${created.name}"',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _openPdfPreview() async {
    final state = ref.read(supplierPerformanceReportProvider);
    final result = ref.read(supplierPerformanceResultProvider);
    final groups = [
      for (final g in ref.read(partnerGroupsProvider))
        if (g.kind == PartnerGroupKind.supplierGroup) g,
    ];
    final suppliers = [
      for (final p in ref.read(partnersProvider))
        if (p.isSupplier) p,
    ];

    _modalOpen = true;
    await WatadReportPdfPreviewDialog.show<SupplierPerformanceRow>(
      context,
      reportTitle: 'تقرير مسحوبات وتارجت الموردين',
      storeName: 'مول البركة',
      activeFiltersSummary: _buildFiltersSummary(state, groups, suppliers),
      visibleColumns: state.visibleColumns,
      result: result,
      entityCode: 'SUP-PERF-RPT',
    );
    _modalOpen = false;
  }

  Future<void> _exportExcel() async {
    final state = ref.read(supplierPerformanceReportProvider);
    final result = ref.read(supplierPerformanceResultProvider);
    final groups = [
      for (final g in ref.read(partnerGroupsProvider))
        if (g.kind == PartnerGroupKind.supplierGroup) g,
    ];
    final suppliers = [
      for (final p in ref.read(partnersProvider))
        if (p.isSupplier) p,
    ];

    await exportWatadReportExcel<SupplierPerformanceRow>(
      context: context,
      ref: ref,
      toast: _toast,
      reportTitle: 'تقرير مسحوبات وتارجت الموردين',
      sheetName: 'أداء الموردين',
      filePrefix: 'Watad_Supplier_Perf',
      entityCode: 'SUP-PERF-RPT',
      activeFiltersSummary: _buildFiltersSummary(state, groups, suppliers),
      visibleColumns: state.visibleColumns,
      result: result,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final state = ref.watch(supplierPerformanceReportProvider);
    final notifier = ref.read(supplierPerformanceReportProvider.notifier);
    final result = ref.watch(supplierPerformanceResultProvider);
    final kpis = ref.watch(supplierPerformanceKpiProvider);
    final visibleCols = state.visibleColumns;

    final presets = ref
        .watch(reportPresetsProvider)
        .where((p) => p.reportId == kSupplierPerformanceReportId)
        .toList(growable: false);

    final supGroups = [
      for (final g in ref.watch(partnerGroupsProvider))
        if (g.kind == PartnerGroupKind.supplierGroup) g,
    ];
    final suppliers = [
      for (final p in ref.watch(partnersProvider))
        if (p.isSupplier) p,
    ];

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
                  title: 'تقرير مسحوبات وتارجت الموردين',
                  icon: Icons.handshake_outlined,
                  accentPalette: colors.amber,
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: supplierPerformanceColumns.length,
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
                      label: 'الموردون النشطون',
                      value: '${kpis.activeSuppliersCount} مورد',
                      palette: colors.blue,
                      icon: Icons.business_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'صافي المشتريات',
                      value:
                          '${WatadProduct.formatNumber(kpis.totalNetPurchases)} ج.م',
                      palette: colors.emerald,
                      icon: Icons.payments_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'إجمالي المرتجعات',
                      value:
                          '${WatadProduct.formatNumber(kpis.totalReturns)} ج.م',
                      palette: colors.rose,
                      icon: Icons.assignment_return_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'متوسط تحقيق التارجت',
                      value:
                          '${WatadProduct.formatNumber(kpis.avgTargetAchievementPercent, decimals: 1)}%',
                      palette: colors.indigo,
                      icon: Icons.track_changes_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'موردون حققوا التارجت',
                      value: '${kpis.suppliersMeetingTargetCount} مورد',
                      palette: kpis.suppliersMeetingTargetCount > 0
                          ? colors.emerald
                          : colors.amber,
                      icon: Icons.emoji_events_outlined,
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
                          width: 185,
                          child: WatadTextField(
                            label: 'بحث',
                            controller: _searchCtrl,
                            hintText: 'اسم المورد أو الكود...',
                            prefixIcon: const Icon(Icons.search, size: 15),
                            onChanged: notifier.setSearchQuery,
                          ),
                        ),
                        WatadCompactDateRangeFields(
                          startDate: state.startDate,
                          endDate: state.endDate,
                          fieldWidth: 145,
                          toastController: _toast,
                          onChanged: notifier.setDateRange,
                        ),
                        SizedBox(
                          width: 170,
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
                          width: 165,
                          child: WatadDropdownField<String?>(
                            label: 'مجموعة الموردين',
                            value: supGroups
                                    .any((g) => g.id == state.supplierGroupId)
                                ? state.supplierGroupId
                                : null,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('كل المجموعات'),
                              ),
                              for (final g in supGroups)
                                DropdownMenuItem<String?>(
                                  value: g.id,
                                  child: Text(
                                    g.nameAr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: notifier.setSupplierGroupId,
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: WatadDropdownField<SupplierPerformanceGroupBy>(
                            label: 'تجميع حسب',
                            value: state.groupBy,
                            items: [
                              for (final g
                                  in SupplierPerformanceGroupBy.values)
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
                        WatadReportTogglePill(
                          label: 'لديهم تارجت فقط',
                          active: state.onlyWithTarget,
                          tone: colors.indigo,
                          onTap: () => notifier
                              .setOnlyWithTarget(!state.onlyWithTarget),
                        ),
                        WatadReportTogglePill(
                          label: 'تجاوزوا التارجت',
                          active: state.onlyExceededMonthlyTarget,
                          tone: colors.emerald,
                          onTap: () => notifier.setOnlyExceededMonthlyTarget(
                            !state.onlyExceededMonthlyTarget,
                          ),
                        ),
                        WatadReportTogglePill(
                          label: 'عليهم مرتجعات',
                          active: state.onlyWithReturnsOrRejections,
                          tone: colors.rose,
                          onTap: () =>
                              notifier.setOnlyWithReturnsOrRejections(
                            !state.onlyWithReturnsOrRejections,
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

                // 4. Expanded Table
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: WatadReportTableView<SupplierPerformanceRow>(
                      visibleColumns: visibleCols,
                      result: result,
                      sortColumnId: state.sortColumnId,
                      sortAscending: state.sortAscending,
                      onSortColumn: notifier.toggleSort,
                      selectedRowPredicate: (r) =>
                          _peekPartner?.id == r.supplierId,
                      onRowTap: (row) => setState(() {
                        _peekPartner = row.partner;
                      }),
                    ),
                  ),
                ),

                // 5. Pinned Bottom Footer
                WatadReportBottomFooter(
                  footerKey:
                      const Key('supplier_performance_report_bottom_footer'),
                  statPills: [
                    WatadReportFooterStatPill(
                      label: 'الموردون',
                      value: '${result.totalRowCount}',
                      palette: colors.blue,
                    ),
                    WatadReportFooterStatPill(
                      label: 'صافي المسحوبات',
                      value:
                          '${WatadProduct.formatNumber(kpis.totalNetPurchases)} ج.م',
                      palette: colors.emerald,
                    ),
                    WatadReportFooterStatPill(
                      label: 'المرتجعات',
                      value:
                          '${WatadProduct.formatNumber(kpis.totalReturns)} ج.م',
                      palette: colors.rose,
                    ),
                  ],
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: supplierPerformanceColumns.length,
                  hasRows: result.totalRowCount > 0,
                  onOpenColumnChooser: _openColumnChooser,
                  onExportExcel: _exportExcel,
                  onOpenPdfPreview: _openPdfPreview,
                ),
              ],
            ),
          ),
        ),
        if (_peekPartner != null)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _peekPartner = null),
              child: Container(
                color: colors.scrim,
                alignment: AlignmentDirectional.centerEnd,
                child: GestureDetector(
                  onTap: () {},
                  child: PartnerQuickPeekDrawer(
                    partner: _peekPartner!,
                    initialViewRole: PartnerRole.supplier,
                    onClose: () => setState(() => _peekPartner = null),
                    onEditInTab: () {
                      final p = _peekPartner!;
                      setState(() => _peekPartner = null);
                      ref.read(workspaceProvider.notifier).openPartnerEditorTab(
                            partnerId: p.id,
                            initialRole: PartnerRole.supplier,
                            titleOverride: 'تعديل: ${p.nameAr}',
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
