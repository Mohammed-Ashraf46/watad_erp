import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../printing/providers/print_providers.dart';
import '../../products/models/product_models.dart';
import '../../products/widgets/product_quick_peek_drawer.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../engine/watad_report_excel_exporter.dart';
import '../models/inventory_stock_report_models.dart';
import '../models/watad_report_date_range.dart';
import '../presentation/widgets/watad_compact_date_range_fields.dart';
import '../presentation/widgets/watad_report_chrome.dart';
import '../presentation/widgets/watad_report_column_chooser_dialog.dart';
import '../presentation/widgets/watad_report_pdf_preview_dialog.dart';
import '../presentation/widgets/watad_report_table_view.dart';
import '../providers/inventory_stock_report_provider.dart';
import '../providers/report_presets_provider.dart';

/// Flagship Dynamic Warehouse Stock & Valuation Report supporting 19 toggleable
/// columns, 6 built-in presets + custom presets, 3-level merchandise roll-up,
/// compact `36px` filter bar, drill-down Quick Peek, and WYSIWYG Excel/PDF.
class InventoryStockReportScreen extends ConsumerStatefulWidget {
  const InventoryStockReportScreen({super.key});

  @override
  ConsumerState<InventoryStockReportScreen> createState() =>
      _InventoryStockReportScreenState();
}

class _InventoryStockReportScreenState
    extends ConsumerState<InventoryStockReportScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  bool _filtersExpanded = true;
  bool _modalOpen = false;
  WatadProduct? _selectedProductForPeek;

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(inventoryStockReportProvider).searchQuery;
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

  Map<String, String> _buildActiveFiltersSummary(
    InventoryStockReportState state,
    List<WatadWarehouse> warehouses,
    List<WatadPartner> suppliers,
  ) {
    final map = <String, String>{};
    if (state.searchQuery.trim().isNotEmpty) {
      map['بحث'] = state.searchQuery.trim();
    }
    if (state.warehouseId != null) {
      for (final w in warehouses) {
        if (w.id == state.warehouseId) {
          map['المخزن'] = w.name;
          break;
        }
      }
    }
    if (state.supplierId != null) {
      for (final s in suppliers) {
        if (s.id == state.supplierId) {
          map['المورد'] = s.nameAr;
          break;
        }
      }
    }
    if (state.stockStatusFilter != InventoryStockStatusFilter.all) {
      map['حالة الرصيد'] = state.stockStatusFilter.labelAr;
    }
    if (state.offerExpiryFilter != InventoryOfferExpiryFilter.all) {
      map['حالة انتهاء العرض'] = state.offerExpiryFilter.labelAr;
    }
    if (state.offerStartDate != null) {
      map['انتهاء العرض من'] =
          WatadReportDateRangeHelper.formatYmd(state.offerStartDate!);
    }
    if (state.offerEndDate != null) {
      map['انتهاء العرض إلى'] =
          WatadReportDateRangeHelper.formatYmd(state.offerEndDate!);
    }
    if (state.onlyActivePromos) {
      map['العروض'] = 'الأصناف عليها عروض فقط';
    }
    if (state.hideZeroStock) {
      map['الأرصدة'] = 'إخفاء الصفر';
    }
    if (state.groupBy != InventoryStockGroupBy.none) {
      map['التجميع'] = state.groupBy.labelAr;
    }
    return map;
  }

  Future<void> _openColumnChooser() async {
    final state = ref.read(inventoryStockReportProvider);
    final notifier = ref.read(inventoryStockReportProvider.notifier);
    _modalOpen = true;
    final selected = await WatadReportColumnChooserDialog.show<InventoryStockRow>(
      context,
      allColumns: inventoryStockColumns,
      selectedColumnIds: state.visibleColumnIds,
      defaultColumnIds: ReportPresetsNotifier.builtInInventoryPresets
          .firstWhere((p) => p.id == 'preset_cost_sell_profit')
          .visibleColumnIds,
      essentialColumnIds: const [
        'code',
        'name',
        'warehouseName',
        'unitName',
        'quantity',
        'stockStatus',
      ],
      onSaveCustomPreset: (saved) {
        final created = ref
            .read(reportPresetsProvider.notifier)
            .saveCustomPreset(
              reportId: kInventoryStockReportId,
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
    final state = ref.read(inventoryStockReportProvider);
    final created = ref.read(reportPresetsProvider.notifier).saveCustomPreset(
          reportId: kInventoryStockReportId,
          name: name.trim(),
          visibleColumnIds: state.visibleColumnIds,
          groupByKey: state.groupBy.key,
          sortColumnId: state.sortColumnId,
          sortAscending: state.sortAscending,
        );
    ref.read(inventoryStockReportProvider.notifier).applyPreset(created);
    _toast.show(
      context,
      message: 'تم حفظ القالب "${created.name}"',
      tone: WatadToastTone.success,
    );
  }

  Future<void> _openPdfPreview() async {
    final state = ref.read(inventoryStockReportProvider);
    final result = ref.read(inventoryStockFilteredResultProvider);
    final warehouses = ref.read(warehousesProvider);
    final partners = ref.read(partnersProvider);
    final suppliers = [for (final p in partners) if (p.isSupplier) p];

    _modalOpen = true;
    await WatadReportPdfPreviewDialog.show<InventoryStockRow>(
      context,
      reportTitle: 'تقرير أرصدة وتقييم المخازن',
      storeName: 'مول البركة',
      activeFiltersSummary:
          _buildActiveFiltersSummary(state, warehouses, suppliers),
      visibleColumns: state.visibleColumns,
      result: result,
      entityCode: 'INV-STOCK-RPT',
    );
    _modalOpen = false;
  }

  Future<void> _exportExcel() async {
    final state = ref.read(inventoryStockReportProvider);
    final result = ref.read(inventoryStockFilteredResultProvider);
    final warehouses = ref.read(warehousesProvider);
    final partners = ref.read(partnersProvider);
    final suppliers = [for (final p in partners) if (p.isSupplier) p];

    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final defaultFileName = 'Watad_Inventory_Stock_$stamp.xlsx';

    final bytes = WatadReportExcelExporter.buildXlsxBytes<InventoryStockRow>(
      reportTitle: 'تقرير أرصدة وتقييم المخازن',
      sheetName: 'أرصدة المخزون',
      activeFiltersSummary:
          _buildActiveFiltersSummary(state, warehouses, suppliers),
      visibleColumns: state.visibleColumns,
      result: result,
      storeName: 'مول البركة',
      exportedAt: now,
    );

    String? targetPath;
    var pickerAvailable = true;
    try {
      targetPath = await FilePicker.platform.saveFile(
        dialogTitle: 'حفظ تقرير المخزون (Excel)',
        fileName: defaultFileName,
        type: FileType.custom,
        allowedExtensions: const ['xlsx'],
      );
    } catch (_) {
      pickerAvailable = false;
    }

    if (pickerAvailable && targetPath == null) return;

    if (!pickerAvailable || targetPath == null || targetPath.trim().isEmpty) {
      final home = Platform.environment['USERPROFILE'] ?? '.';
      final dir = Directory(
        '$home${Platform.pathSeparator}Documents${Platform.pathSeparator}Watad_Reports',
      );
      if (!dir.existsSync()) dir.createSync(recursive: true);
      targetPath = '${dir.path}${Platform.pathSeparator}$defaultFileName';
    } else if (!targetPath.toLowerCase().endsWith('.xlsx')) {
      targetPath = '$targetPath.xlsx';
    }

    try {
      await File(targetPath).writeAsBytes(bytes, flush: true);
    } catch (e) {
      if (!mounted) return;
      _toast.show(
        context,
        message: 'تعذر كتابة ملف Excel: $e',
        tone: WatadToastTone.error,
      );
      return;
    }

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.reports,
          action: AuditAction.exported,
          severity: AuditSeverity.info,
          entityType: 'report_excel',
          entityId: 'rxlsx_${DateTime.now().microsecondsSinceEpoch}',
          entityCode: 'INV-STOCK-RPT',
          entityTitle: 'تقرير أرصدة وتقييم المخازن',
          summaryAr:
              'تصدير Excel لتقرير أرصدة وتقييم المخازن (${state.visibleColumns.length} عمود • ${result.totalRowCount} سطر)',
        );

    if (!mounted) return;
    _toast.show(
      context,
      message: 'تم تصدير Excel بنجاح: $targetPath',
      tone: WatadToastTone.success,
    );
  }

  void _sendFilteredToPrintStudio() {
    final result = ref.read(inventoryStockFilteredResultProvider);
    final activeOffers = ref.read(activeProductOffersProvider);
    final uniqueProducts = <WatadProduct>[];
    final seenIds = <String>{};
    for (final row in result.flatRows) {
      if (seenIds.add(row.productId)) {
        uniqueProducts.add(row.product);
      }
    }
    if (uniqueProducts.isEmpty) {
      _toast.show(
        context,
        message: 'لا توجد أصناف مطابقة للإرسال إلى مركز الطباعة.',
        tone: WatadToastTone.warning,
      );
      return;
    }

    ref.read(printQueueProvider.notifier).loadFromProducts(
          uniqueProducts,
          activeOffers,
          sourceTag: 'تقرير المخزون',
        );
    _toast.show(
      context,
      message:
          'تم إرسال ${uniqueProducts.length} صنف إلى قائمة الطباعة والتيكت',
      tone: WatadToastTone.success,
      actionLabel: 'فتح الاستوديو',
      onAction: () => ref.read(workspaceProvider.notifier).openPrintStudioTab(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final state = ref.watch(inventoryStockReportProvider);
    final notifier = ref.read(inventoryStockReportProvider.notifier);
    final result = ref.watch(inventoryStockFilteredResultProvider);
    final kpis = ref.watch(inventoryStockKpiProvider);
    final presets = ref
        .watch(reportPresetsProvider)
        .where((p) => p.reportId == kInventoryStockReportId)
        .toList(growable: false);

    final warehouses = ref.watch(warehousesProvider);
    final categories = ref.watch(categoriesProvider);
    final units = ref.watch(unitsProvider);
    final partners = ref.watch(partnersProvider);
    final suppliers = [for (final p in partners) if (p.isSupplier) p];

    final visibleCols = state.visibleColumns;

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
                  title: 'تقرير أرصدة وتقييم المخازن',
                  icon: Icons.inventory_2_outlined,
                  accentPalette: colors.amber,
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: inventoryStockColumns.length,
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

                // 2. Slim Enterprise KPI Strip
                WatadReportKpiStrip(
                  items: [
                    WatadReportKpiItem(
                      label: 'الأصناف المعروضة',
                      value: '${kpis.distinctSkusCount} صنف',
                      palette: colors.blue,
                      icon: Icons.category_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'إجمالي الوحدات',
                      value: _fmtQty(kpis.totalUnitsInStock),
                      palette: colors.teal,
                      icon: Icons.layers_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'التقييم بالتكلفة (AVCO)',
                      value:
                          '${WatadProduct.formatNumber(kpis.totalCostValuation)} ج.م',
                      palette: colors.indigo,
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'التقييم بسعر البيع',
                      value:
                          '${WatadProduct.formatNumber(kpis.totalSellingValuation)} ج.م',
                      palette: colors.emerald,
                      icon: Icons.point_of_sale_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'عروض نشطة',
                      value: kpis.nearExpiryOrExpiredCount > 0
                          ? '${kpis.activePromosCount} عرض • ${kpis.nearExpiryOrExpiredCount} قريب الانتهاء'
                          : '${kpis.activePromosCount} عرض نشط',
                      palette: kpis.nearExpiryOrExpiredCount > 0
                          ? colors.amber
                          : colors.emerald,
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
                          width: 190,
                          child: WatadTextField(
                            label: 'بحث',
                            controller: _searchCtrl,
                            hintText: 'الاسم، الكود، الباركود...',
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
                          width: 145,
                          child: WatadDropdownField<InventoryStockStatusFilter>(
                            label: 'حالة الرصيد',
                            value: state.stockStatusFilter,
                            items: [
                              for (final st
                                  in InventoryStockStatusFilter.values)
                                DropdownMenuItem(
                                  value: st,
                                  child: Text(
                                    st.labelAr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) notifier.setStockStatusFilter(v);
                            },
                          ),
                        ),
                        SizedBox(
                          width: 158,
                          child: WatadDropdownField<InventoryOfferExpiryFilter>(
                            label: 'حالة انتهاء العرض',
                            value: state.offerExpiryFilter,
                            items: [
                              for (final ex in InventoryOfferExpiryFilter.values)
                                DropdownMenuItem(
                                  value: ex,
                                  child: Text(
                                    ex.labelAr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) notifier.setOfferExpiryFilter(v);
                            },
                          ),
                        ),
                        WatadCompactDateRangeFields(
                          startLabel: 'من تاريخ',
                          endLabel: 'إلى تاريخ',
                          startDate: state.offerStartDate,
                          endDate: state.offerEndDate,
                          fieldWidth: 142,
                          toastController: _toast,
                          onChanged: notifier.setOfferDateRange,
                        ),
                        SizedBox(
                          width: 142,
                          child: WatadDropdownField<InventoryStockGroupBy>(
                            label: 'تجميع حسب',
                            value: state.groupBy,
                            items: [
                              for (final g in InventoryStockGroupBy.values)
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
                        WatadMerchandiseFilterBar(
                          selection: state.merchandiseFilter,
                          onChanged: notifier.setMerchandiseFilter,
                          showLabels: true,
                          itemWidthOverride: 142,
                        ),
                        if (state.warehouseId == null &&
                            state.groupBy != InventoryStockGroupBy.warehouse)
                          WatadReportTogglePill(
                            label: 'تفصيل كل مخزن',
                            active: state.perWarehouseRows,
                            onTap: () => notifier.setPerWarehouseRows(
                              !state.perWarehouseRows,
                            ),
                          ),
                        WatadReportTogglePill(
                          label: 'عليها عروض فقط',
                          active: state.onlyActivePromos,
                          onTap: () => notifier.setOnlyActivePromos(
                            !state.onlyActivePromos,
                          ),
                        ),
                        WatadReportTogglePill(
                          label: 'إخفاء الصفر',
                          active: state.hideZeroStock,
                          onTap: () => notifier.setHideZeroStock(
                            !state.hideZeroStock,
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
                    child: WatadReportTableView<InventoryStockRow>(
                      visibleColumns: visibleCols,
                      result: result,
                      sortColumnId: state.sortColumnId,
                      sortAscending: state.sortAscending,
                      onSortColumn: notifier.toggleSort,
                      selectedRowPredicate: (r) =>
                          _selectedProductForPeek?.id == r.productId,
                      onRowTap: (row) => setState(() {
                        _selectedProductForPeek = row.product;
                      }),
                    ),
                  ),
                ),

                // 5. Pinned Bottom Summary Footer Bar
                WatadReportBottomFooter(
                  footerKey:
                      const Key('inventory_stock_report_bottom_footer'),
                  statPills: [
                    WatadReportFooterStatPill(
                      label: 'الأسطر',
                      value: '${result.totalRowCount}',
                      palette: colors.blue,
                    ),
                    WatadReportFooterStatPill(
                      label: 'الكمية',
                      value: _fmtQty(kpis.totalUnitsInStock),
                      palette: colors.teal,
                    ),
                    WatadReportFooterStatPill(
                      label: 'إجمالي التكلفة',
                      value:
                          '${WatadProduct.formatNumber(kpis.totalCostValuation)} ج.م',
                      palette: colors.indigo,
                    ),
                    WatadReportFooterStatPill(
                      label: 'إجمالي البيع',
                      value:
                          '${WatadProduct.formatNumber(kpis.totalSellingValuation)} ج.م',
                      palette: colors.emerald,
                    ),
                  ],
                  visibleColumnCount: visibleCols.length,
                  totalColumnCount: inventoryStockColumns.length,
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
                            : _sendFilteredToPrintStudio,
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

        if (_selectedProductForPeek != null)
          Positioned.fill(
            child: ProductQuickPeekDrawer(
              product: _selectedProductForPeek!,
              categories: categories,
              units: units,
              warehouses: warehouses,
              onClose: () => setState(() => _selectedProductForPeek = null),
              onEditInTab: () {
                final prod = _selectedProductForPeek!;
                setState(() => _selectedProductForPeek = null);
                ref.read(workspaceProvider.notifier).openProductEditorTab(
                      productId: prod.id,
                      titleOverride: 'تعديل: ${prod.nameAr}',
                    );
              },
              onDuplicate: () {
                final prod = _selectedProductForPeek!;
                setState(() => _selectedProductForPeek = null);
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
