import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../auth/state/auth_controller.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/providers/partners_provider.dart';
import '../../printing/providers/print_providers.dart';
import '../../products/models/product_models.dart';
import '../../products/widgets/product_quick_peek_drawer.dart';
import '../../promotions/models/promotion_models.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../models/watad_report_date_range.dart';
import '../presentation/widgets/watad_compact_date_range_fields.dart';
import '../presentation/widgets/watad_report_chrome.dart';
import '../presentation/widgets/watad_report_column_chooser_dialog.dart';
import '../presentation/widgets/watad_report_pdf_preview_dialog.dart';
import '../presentation/widgets/watad_report_table_view.dart';
import '../providers/report_presets_provider.dart';
import '../providers/stock_movement_velocity_report_provider.dart';

/// Fast-Moving, Slow-Moving & Dead Stock Analysis with pre-filled editable
/// `من تاريخ`/`إلى تاريخ` window, compact 36px filter bar, and 1-click Clearance Flyer.
class StockMovementVelocityReportScreen extends ConsumerStatefulWidget {
  const StockMovementVelocityReportScreen({super.key});

  @override
  ConsumerState<StockMovementVelocityReportScreen> createState() =>
      _StockMovementVelocityReportScreenState();
}

class _StockMovementVelocityReportScreenState
    extends ConsumerState<StockMovementVelocityReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  bool _filtersExpanded = true;
  bool _modalOpen = false;
  WatadProduct? _peekProduct;

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(stockVelocityReportProvider).searchQuery;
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

  Map<String, String> _buildFiltersSummary(StockVelocityReportState state) {
    final map = <String, String>{};
    if (state.startDate != null) {
      map['من تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.startDate!);
    }
    if (state.endDate != null) {
      map['إلى تاريخ'] = WatadReportDateRangeHelper.formatYmd(state.endDate!);
    }
    if (state.classFilter != null) {
      map['تصنيف الحركة'] = state.classFilter!.labelAr;
    } else if (state.selectedClasses.isNotEmpty) {
      map['التصنيف'] =
          state.selectedClasses.map((e) => e.labelAr).join(' / ');
    }
    if (state.searchQuery.trim().isNotEmpty) {
      map['بحث'] = state.searchQuery.trim();
    }
    return map;
  }

  Future<void> _openColumnChooser() async {
    final state = ref.read(stockVelocityReportProvider);
    final notifier = ref.read(stockVelocityReportProvider.notifier);
    _modalOpen = true;
    final selected =
        await WatadReportColumnChooserDialog.show<StockVelocityRow>(
      context,
      allColumns: stockVelocityColumns,
      selectedColumnIds: state.visibleColumnIds,
      defaultColumnIds: ReportPresetsNotifier.builtInVelocityPresets
          .firstWhere((p) => p.id == 'preset_vel_all')
          .visibleColumnIds,
      essentialColumnIds: const [
        'code',
        'name',
        'velocityClass',
        'currentStock',
        'netUnitsSold',
      ],
      onSaveCustomPreset: (saved) {
        final created = ref
            .read(reportPresetsProvider.notifier)
            .saveCustomPreset(
              reportId: kStockVelocityReportId,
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

    final state = ref.read(stockVelocityReportProvider);
    final created = ref.read(reportPresetsProvider.notifier).saveCustomPreset(
          reportId: kStockVelocityReportId,
          name: name.trim(),
          visibleColumnIds: state.visibleColumnIds,
          groupByKey: state.groupBy.key,
          sortColumnId: state.sortColumnId,
          sortAscending: state.sortAscending,
        );
    ref.read(stockVelocityReportProvider.notifier).applyPreset(created);
    _toast.show(
      context,
      message: 'تم حفظ القالب "${created.name}"',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _openPdfPreview() async {
    final state = ref.read(stockVelocityReportProvider);
    final result = ref.read(stockVelocityResultProvider);
    _modalOpen = true;
    await WatadReportPdfPreviewDialog.show<StockVelocityRow>(
      context,
      reportTitle: 'تحليل الأصناف سريعة الحركة والراكدة',
      storeName: 'مول البركة',
      activeFiltersSummary: _buildFiltersSummary(state),
      visibleColumns: state.visibleColumns,
      result: result,
      entityCode: 'STK-VEL-RPT',
    );
    _modalOpen = false;
  }

  Future<void> _exportExcel() async {
    final state = ref.read(stockVelocityReportProvider);
    final result = ref.read(stockVelocityResultProvider);
    await exportWatadReportExcel<StockVelocityRow>(
      context: context,
      ref: ref,
      toast: _toast,
      reportTitle: 'تحليل الأصناف سريعة الحركة والراكدة',
      sheetName: 'دوران الأصناف والراكد',
      filePrefix: 'Watad_Stock_Velocity',
      entityCode: 'STK-VEL-RPT',
      activeFiltersSummary: _buildFiltersSummary(state),
      visibleColumns: state.visibleColumns,
      result: result,
    );
  }

  void _sendToPrintStudio() {
    final rows = ref.read(stockVelocityResultProvider).flatRows;
    if (rows.isEmpty) {
      _toast.show(
        context,
        message: 'لا توجد أصناف مطابقة للإرسال إلى مركز الطباعة.',
        tone: WatadToastTone.warning,
      );
      return;
    }
    final activeOffers = ref.read(activeProductOffersProvider);
    ref.read(printQueueProvider.notifier).loadFromProducts(
          [for (final r in rows) r.product],
          activeOffers,
          sourceTag: 'تحليل دوران الأصناف',
        );
    _toast.show(
      context,
      message: 'تم إرسال ${rows.length} صنف إلى مركز الطباعة والتيكت',
      tone: WatadToastTone.success,
      actionLabel: 'فتح الاستوديو',
      onAction: () => ref.read(workspaceProvider.notifier).openPrintStudioTab(),
    );
  }

  void _createClearancePromotion() {
    final rows = ref.read(stockVelocityResultProvider).flatRows;
    final candidates = rows
        .where(
          (r) =>
              r.velocityClass == StockVelocityClass.dead ||
              r.velocityClass == StockVelocityClass.slow,
        )
        .toList();
    if (candidates.isEmpty) {
      _toast.show(
        context,
        message: 'لا توجد أصناف راكدة أو بطيئة الحركة ضمن النتائج الحالية.',
        tone: WatadToastTone.warning,
      );
      return;
    }

    final promoNotifier = ref.read(promotionsProvider.notifier);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(today.year, today.month, today.day, 23, 59, 59)
        .add(const Duration(days: 14));
    final actor =
        ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';

    final items = <PromotionItem>[];
    var belowCostCount = 0;
    for (final r in candidates.take(40)) {
      if (r.sellingPrice <= 0) continue;
      final rawSuggested = r.sellingPrice * 0.85;
      final rounded = (rawSuggested * 4).round() / 4.0;
      final safePromo = math.min(
        math.max(0.25, rounded),
        math.max(0.25, r.sellingPrice - 0.05),
      );
      final cost = r.averageCost > 0 ? r.averageCost : r.product.lastNetCost;
      if (safePromo < cost - 0.001) belowCostCount++;
      items.add(
        PromotionItem(
          id: promoNotifier.nextItemId(),
          productId: r.productId,
          productCode: r.code,
          productName: r.name,
          barcode: r.barcode.isEmpty ? null : r.barcode,
          unitName: r.unitName,
          regularPrice: r.sellingPrice,
          costPrice: cost,
          promoPrice: double.parse(safePromo.toStringAsFixed(2)),
        ),
      );
    }

    if (items.isEmpty) {
      _toast.show(
        context,
        message: 'تعذر تجهيز أصناف بأسعار بيع صالحة للتصفية.',
        tone: WatadToastTone.warning,
      );
      return;
    }

    final dateLabel = WatadReportDateRangeHelper.formatYmd(today);
    final draft = PromotionCampaign(
      id: '',
      code: '',
      name: 'تصفية الأصناف الراكدة — $dateLabel',
      notes:
          'تم الإنشاء تلقائياً من تقرير تحليل دوران الأصناف بنسبة خصم مبدئية 15%.',
      startDate: today,
      endDate: end,
      isDraft: true,
      isEnabled: true,
      priority: 5,
      items: items,
      createdAt: now,
      updatedAt: now,
      createdBy: actor,
    );

    final created = promoNotifier.saveDraft(draft);
    ref.read(workspaceProvider.notifier).openPromotionEditorTab(
          campaignId: created.id,
          titleOverride: created.name,
        );
    _toast.show(
      context,
      message:
          'تم إنشاء مسودة مجلة التصفية (${created.items.length} صنف${belowCostCount > 0 ? ' • تنبيه: $belowCostCount أقل من التكلفة' : ''})',
      tone: belowCostCount > 0
          ? WatadToastTone.warning
          : WatadToastTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final state = ref.watch(stockVelocityReportProvider);
    final notifier = ref.read(stockVelocityReportProvider.notifier);
    final result = ref.watch(stockVelocityResultProvider);
    final kpis = ref.watch(stockVelocityKpiProvider);
    final visibleCols = state.visibleColumns;

    final presets = ref
        .watch(reportPresetsProvider)
        .where((p) => p.reportId == kStockVelocityReportId)
        .toList(growable: false);

    final warehouses = ref.watch(warehousesProvider);
    final categories = ref.watch(categoriesProvider);
    final units = ref.watch(unitsProvider);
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
                  title: 'تحليل الأصناف سريعة الحركة والراكدة',
                  icon: Icons.speed_outlined,
                  accentPalette: colors.rose,
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: stockVelocityColumns.length,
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
                      label: 'الأصناف المحللة',
                      value: '${kpis.totalSkusAnalyzed} صنف',
                      palette: colors.blue,
                      icon: Icons.inventory_2_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'سريعة الحركة',
                      value: '${kpis.fastCount} صنف',
                      palette: colors.emerald,
                      icon: Icons.bolt_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'بطيئة / راكدة تماماً',
                      value:
                          '${kpis.slowCount + kpis.deadCount} صنف (${kpis.deadCount} راكد)',
                      palette: colors.amber,
                      icon: Icons.hourglass_bottom_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'رأس مال مجمد (بطيء+راكد)',
                      value:
                          '${WatadProduct.formatNumber(kpis.deadAndSlowCapitalTiedUp)} ج.م',
                      palette: colors.rose,
                      icon: Icons.lock_outline,
                    ),
                    WatadReportKpiItem(
                      label: 'نافد وعليه سحب',
                      value: '${kpis.outOfStockMovingCount} صنف',
                      palette: colors.indigo,
                      icon: Icons.notification_important_outlined,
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
                            hintText: 'اسم الصنف، الكود، الباركود...',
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
                        WatadMerchandiseFilterBar(
                          selection: state.merchandiseFilter,
                          onChanged: notifier.setMerchandiseFilter,
                          showLabels: true,
                          itemWidthOverride: 142,
                        ),
                        SizedBox(
                          width: 148,
                          child: WatadDropdownField<StockVelocityClass?>(
                            label: 'تصنيف الحركة',
                            value: state.classFilter,
                            items: [
                              const DropdownMenuItem<StockVelocityClass?>(
                                value: null,
                                child: Text('كل التصنيفات'),
                              ),
                              for (final cls in StockVelocityClass.values)
                                DropdownMenuItem<StockVelocityClass?>(
                                  value: cls,
                                  child: Text(cls.labelAr),
                                ),
                            ],
                            onChanged: notifier.setClassFilter,
                          ),
                        ),
                        SizedBox(
                          width: 148,
                          child: WatadDropdownField<StockVelocityGroupBy>(
                            label: 'تجميع حسب',
                            value: state.groupBy,
                            items: [
                              for (final g in StockVelocityGroupBy.values)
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

                // 4. Expanded Data Table
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: WatadReportTableView<StockVelocityRow>(
                      visibleColumns: visibleCols,
                      result: result,
                      sortColumnId: state.sortColumnId,
                      sortAscending: state.sortAscending,
                      onSortColumn: notifier.toggleSort,
                      selectedRowPredicate: (r) =>
                          _peekProduct?.id == r.productId,
                      onRowTap: (row) => setState(() {
                        _peekProduct = row.product;
                      }),
                    ),
                  ),
                ),

                // 5. Pinned Bottom Footer
                WatadReportBottomFooter(
                  footerKey:
                      const Key('stock_velocity_report_bottom_footer'),
                  statPills: [
                    WatadReportFooterStatPill(
                      label: 'الأصناف',
                      value: '${result.totalRowCount}',
                      palette: colors.blue,
                    ),
                    WatadReportFooterStatPill(
                      label: 'الراكد والبطيء',
                      value:
                          '${WatadProduct.formatNumber(kpis.deadAndSlowCapitalTiedUp)} ج.م',
                      palette: colors.rose,
                    ),
                  ],
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: stockVelocityColumns.length,
                  hasRows: result.totalRowCount > 0,
                  onOpenColumnChooser: _openColumnChooser,
                  onExportExcel: _exportExcel,
                  onOpenPdfPreview: _openPdfPreview,
                  extraActions: [
                    SizedBox(
                      height: 34,
                      child: OutlinedButton.icon(
                        onPressed: result.totalRowCount == 0
                            ? null
                            : _createClearancePromotion,
                        icon: Icon(
                          Icons.campaign_outlined,
                          size: 15,
                          color: colors.amber.primary,
                        ),
                        label: const Text('إنشاء مجلة تصفية للراكد'),
                      ),
                    ),
                    SizedBox(
                      height: 34,
                      child: OutlinedButton.icon(
                        onPressed: result.totalRowCount == 0
                            ? null
                            : _sendToPrintStudio,
                        icon: const Icon(Icons.print_outlined, size: 15),
                        label: const Text('إرسال لمركز الطباعة'),
                      ),
                    ),
                  ],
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
                final prod = _peekProduct!;
                setState(() => _peekProduct = null);
                ref.read(workspaceProvider.notifier).openProductEditorTab(
                      productId: prod.id,
                      titleOverride: 'تعديل: ${prod.nameAr}',
                    );
              },
              onDuplicate: () {
                final prod = _peekProduct!;
                setState(() => _peekProduct = null);
                ref.read(workspaceProvider.notifier).openProductEditorTab(
                      productId: prod.id,
                      isDuplicate: true,
                      titleOverride: 'استنساخ: ${prod.nameAr}',
                    );
              },
            ),
          ),
      ],
    );
  }
}
