import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import 'package:watad_desktop/features/master_data/providers/categories_provider.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_engine.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_excel_exporter.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_pdf_exporter.dart';
import 'package:watad_desktop/features/reports/models/inventory_stock_report_models.dart';
import 'package:watad_desktop/features/reports/models/watad_report_preset.dart';
import 'package:watad_desktop/features/reports/presentation/widgets/watad_report_column_chooser_dialog.dart';
import 'package:watad_desktop/features/reports/providers/inventory_stock_report_provider.dart';
import 'package:watad_desktop/features/reports/providers/report_presets_provider.dart';
import 'package:watad_desktop/features/reports/screens/inventory_stock_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/reports_hub_screen.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';
import 'package:watad_desktop/src/workspace/workspace_notifier.dart';

bool _hasPdfHeader(Uint8List bytes) {
  if (bytes.length < 100) return false;
  return ascii.decode(bytes.sublist(0, 5), allowInvalid: true) == '%PDF-';
}

bool _hasZipHeader(Uint8List bytes) {
  if (bytes.length < 100) return false;
  return bytes[0] == 0x50 && bytes[1] == 0x4B; // PK
}

Widget _wrapApp(ProviderContainer container, Widget child) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: WatadThemeBuilder.build(
        const ThemeSettings(
          mode: WatadThemeMode.enterpriseLight,
          density: WatadDensity.compact,
        ),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase 9A: Reports Engine, Filtering & Export Unit Tests', () {
    test('WatadReportEngine sorts, groups with subtotals, and computes grand totals accurately', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final rows = container.read(inventoryStockRowsRawProvider);
      expect(rows, isNotEmpty);

      final res = WatadReportEngine.process<InventoryStockRow>(
        rows: rows,
        visibleColumns: inventoryStockColumns,
        sortColumnId: 'totalCostValue',
        sortAscending: false,
        groupByKey: 'warehouse',
        groupTitleResolver: (r, _) => r.warehouseName,
      );

      expect(res.isGrouped, isTrue);
      expect(res.sections.length, greaterThanOrEqualTo(2));

      final sumSectionTotals = res.sections.fold<double>(
        0.0,
        (s, sec) => s + (sec.groupTotals['totalCostValue'] ?? 0.0),
      );
      expect(
        sumSectionTotals,
        closeTo(res.grandTotals['totalCostValue'] ?? 0.0, 0.01),
      );

      // Verify sorting order inside first section descending by totalCostValue
      for (final sec in res.sections) {
        for (var i = 1; i < sec.rows.length; i++) {
          expect(
            sec.rows[i - 1].totalCostValue,
            greaterThanOrEqualTo(sec.rows[i].totalCostValue),
          );
        }
      }
    });

    test('InventoryStockReport filters by warehouse, supplier, hierarchy, stock status, promos & expiry', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(inventoryStockReportProvider.notifier);
      final rawAll = container.read(inventoryStockRowsRawProvider);
      final resolver = container.read(merchandiseHierarchyProvider);

      // 1. Specific warehouse filter
      notifier.setWarehouseId('wh_3');
      final wh3Rows = container.read(inventoryStockFilteredResultProvider).flatRows;
      expect(wh3Rows.every((r) => r.warehouseId == 'wh_3'), isTrue);

      // 2. Supplier filter
      notifier.resetFilters();
      notifier.setSupplierId('prt_sup_1');
      final supRows =
          container.read(inventoryStockFilteredResultProvider).flatRows;
      expect(supRows, isNotEmpty);
      expect(supRows.every((r) => r.supplierId == 'prt_sup_1'), isTrue);

      // 3. 3-level merchandise hierarchy filter (cat_01 Hypermarket sector)
      notifier.resetFilters();
      notifier.setMerchandiseFilter(
        const MerchandiseFilterSelection(sectorId: 'cat_01'),
      );
      final sectorRows =
          container.read(inventoryStockFilteredResultProvider).flatRows;
      expect(sectorRows, isNotEmpty);
      expect(
        sectorRows.every(
          (r) => resolver.matchesFilter(
            productCategoryId: r.product.categoryId,
            sectorId: 'cat_01',
          ),
        ),
        isTrue,
      );

      // 4. Stock status filters (positive, low, zero, negative) using pure filter engine
      final pos = InventoryStockReportEngine.filterRows(
        rows: rawAll,
        filter: const InventoryStockReportState(
          stockStatusFilter: InventoryStockStatusFilter.positive,
        ),
        resolver: resolver,
      );
      expect(pos.every((r) => r.quantity > 0), isTrue);

      final low = InventoryStockReportEngine.filterRows(
        rows: rawAll,
        filter: const InventoryStockReportState(
          stockStatusFilter: InventoryStockStatusFilter.low,
        ),
        resolver: resolver,
      );
      expect(
        low.every((r) => r.healthLabel == InventoryStockHealthLabel.low),
        isTrue,
      );

      final zero = InventoryStockReportEngine.filterRows(
        rows: [
          ...rawAll,
          rawAll.first.copyWithZeroForTest(),
        ],
        filter: const InventoryStockReportState(
          stockStatusFilter: InventoryStockStatusFilter.zero,
        ),
        resolver: resolver,
      );
      expect(zero, isNotEmpty);
      expect(zero.every((r) => r.quantity == 0), isTrue);

      final neg = InventoryStockReportEngine.filterRows(
        rows: [
          ...rawAll,
          rawAll.first.copyWithQtyForTest(-4),
        ],
        filter: const InventoryStockReportState(
          stockStatusFilter: InventoryStockStatusFilter.negative,
        ),
        resolver: resolver,
      );
      expect(neg.length, 1);
      expect(neg.first.quantity, -4);

      // 5. Active promos only
      notifier.resetFilters();
      notifier.setOnlyActivePromos(true);
      final promoRows =
          container.read(inventoryStockFilteredResultProvider).flatRows;
      expect(promoRows, isNotEmpty);
      expect(promoRows.every((r) => r.hasActivePromo), isTrue);

      // 6. Offer expiry filter (`activeOffer`, `withoutOffer`) & offer date range
      notifier.resetFilters();
      notifier.setOfferExpiryFilter(InventoryOfferExpiryFilter.activeOffer);
      final expRows =
          container.read(inventoryStockFilteredResultProvider).flatRows;
      expect(expRows, isNotEmpty);
      expect(
        expRows.every((r) => r.hasActivePromo && r.offerEndDate != null),
        isTrue,
      );

      notifier.setOfferExpiryFilter(InventoryOfferExpiryFilter.withoutOffer);
      final noOfferRows =
          container.read(inventoryStockFilteredResultProvider).flatRows;
      expect(noOfferRows.every((r) => !r.hasActivePromo && r.offerEndDate == null), isTrue);
    });

    test('All 6 built-in presets apply exact visible columns & JSON round-trip works', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final presets = container
          .read(reportPresetsProvider)
          .where((p) => p.reportId == kInventoryStockReportId)
          .toList();
      expect(presets.length, 6);

      final notifier = container.read(inventoryStockReportProvider.notifier);

      // Verify `كميات فقط` hides barcode, averageCost, sellingPrice
      final qtyOnly = presets.firstWhere((p) => p.id == 'preset_qty_only');
      notifier.applyPreset(qtyOnly);
      var visibleIds = container
          .read(inventoryStockReportProvider)
          .visibleColumns
          .map((c) => c.id)
          .toList();
      expect(visibleIds, qtyOnly.visibleColumnIds);
      expect(visibleIds.contains('barcode'), isFalse);
      expect(visibleIds.contains('averageCost'), isFalse);
      expect(visibleIds.contains('sellingPrice'), isFalse);

      // Verify `أرصدة حسب المورد` applies groupBy supplier
      final bySup = presets.firstWhere((p) => p.id == 'preset_by_supplier');
      notifier.applyPreset(bySup);
      expect(
        container.read(inventoryStockReportProvider).groupBy,
        InventoryStockGroupBy.supplier,
      );

      // Custom preset save + JSON round-trip
      final saved = container
          .read(reportPresetsProvider.notifier)
          .saveCustomPreset(
            reportId: kInventoryStockReportId,
            name: 'قالب جرد خاص',
            visibleColumnIds: const ['code', 'name', 'quantity'],
            groupByKey: 'warehouse',
          );
      final restored = WatadReportPreset.fromJson(saved.toJson());
      expect(restored.name, 'قالب جرد خاص');
      expect(restored.visibleColumnIds, const ['code', 'name', 'quantity']);
      expect(restored.groupByKey, 'warehouse');
    });

    test('WatadReportExcelExporter generates valid WYSIWYG .xlsx omitting hidden columns and keeping numeric values', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(inventoryStockReportProvider.notifier);
      final qtyPreset = container
          .read(reportPresetsProvider)
          .firstWhere((p) => p.id == 'preset_qty_only');
      notifier.applyPreset(qtyPreset);

      final state = container.read(inventoryStockReportProvider);
      final result = container.read(inventoryStockFilteredResultProvider);
      final visibleCols = state.visibleColumns;

      final bytes = WatadReportExcelExporter.buildXlsxBytes<InventoryStockRow>(
        reportTitle: 'تقرير أرصدة وتقييم المخازن',
        sheetName: 'أرصدة المخزون',
        activeFiltersSummary: const {'القالب': 'كميات فقط'},
        visibleColumns: visibleCols,
        result: result,
        storeName: 'مول البركة',
      );

      expect(_hasZipHeader(bytes), isTrue);

      final decoded = Excel.decodeBytes(bytes);
      final sheet = decoded.tables.values.first;
      // Row index 3 contains column headers
      final headerLabels = [
        for (var c = 0; c < visibleCols.length; c++)
          sheet
              .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 3))
              .value
              .toString(),
      ];
      expect(headerLabels, [
        'كود الصنف',
        'اسم الصنف',
        'المخزن',
        'الوحدة',
        'الكمية',
        'حالة الرصيد',
      ]);
      expect(headerLabels.contains('الباركود'), isFalse);
      expect(headerLabels.contains('متوسط التكلفة'), isFalse);

      // First data row (rowIndex 4), quantity column (index 4) MUST be numeric (IntCellValue or DoubleCellValue)
      final qtyCell = sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 4))
          .value;
      expect(qtyCell, anyOf(isA<DoubleCellValue>(), isA<IntCellValue>()));
    });

    test('WatadReportPdfExporter emits valid PDFs in Portrait (<=7 cols) and Landscape (>7 cols), ungrouped & grouped', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final presets = container.read(reportPresetsProvider);
      final qtyPreset = presets.firstWhere((p) => p.id == 'preset_qty_only');
      final fullPreset = presets.firstWhere((p) => p.id == 'preset_full');

      // 1. Portrait (<= 7 cols) + grouped
      final bySup = presets.firstWhere((p) => p.id == 'preset_by_supplier');
      container.read(inventoryStockReportProvider.notifier).applyPreset(qtyPreset);
      var state = container.read(inventoryStockReportProvider);
      var res = container.read(inventoryStockFilteredResultProvider);
      expect(
        WatadReportPdfExporter.resolvePageFormat(state.visibleColumns),
        PdfPageFormat.a4,
      );
      final portraitBytes =
          await WatadReportPdfExporter.buildPdfBytes<InventoryStockRow>(
        reportTitle: 'تقرير أرصدة وتقييم المخازن',
        activeFiltersSummary: const {'المخزن': 'الكل'},
        visibleColumns: state.visibleColumns,
        result: res,
        storeName: 'مول البركة',
      );
      expect(_hasPdfHeader(portraitBytes), isTrue);

      // 2. Grouped
      container.read(inventoryStockReportProvider.notifier).applyPreset(bySup);
      state = container.read(inventoryStockReportProvider);
      res = container.read(inventoryStockFilteredResultProvider);
      final groupedBytes =
          await WatadReportPdfExporter.buildPdfBytes<InventoryStockRow>(
        reportTitle: 'أرصدة حسب المورد',
        activeFiltersSummary: const {},
        visibleColumns: state.visibleColumns,
        result: res,
        storeName: 'مول البركة',
      );
      expect(_hasPdfHeader(groupedBytes), isTrue);

      // 3. Landscape (> 7 cols)
      container.read(inventoryStockReportProvider.notifier).applyPreset(fullPreset);
      state = container.read(inventoryStockReportProvider);
      res = container.read(inventoryStockFilteredResultProvider);
      expect(
        WatadReportPdfExporter.resolvePageFormat(state.visibleColumns),
        PdfPageFormat.a4.landscape,
      );
      final landscapeBytes =
          await WatadReportPdfExporter.buildPdfBytes<InventoryStockRow>(
        reportTitle: 'تقرير شامل',
        activeFiltersSummary: const {},
        visibleColumns: state.visibleColumns,
        result: res,
        storeName: 'مول البركة',
      );
      expect(_hasPdfHeader(landscapeBytes), isTrue);
    });
  });

  group('Phase 9A: Reports Hub & Inventory Stock Screen Widget Tests', () {
    testWidgets(
      'ReportsHubScreen renders zero overflow across 1280x720, 1920x1080, 720x800 and navigates to InventoryStockReportScreen',
      (tester) async {
        // Verify navigation registration with zero duplicates
        final hubMatches = [
          for (final item in WatadNavigationRegistry.allScreens)
            if (item.id == 'reports_hub') item,
        ];
        final stockMatches = [
          for (final item in WatadNavigationRegistry.allScreens)
            if (item.id == 'inventory_stock_report') item,
        ];
        expect(hubMatches.length, 1);
        expect(stockMatches.length, 1);

        for (final size in const [
          Size(1280, 720),
          Size(1920, 1080),
          Size(720, 800),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer();
          addTearDown(container.dispose);

          await tester.pumpWidget(
            _wrapApp(container, const ReportsHubScreen()),
          );
          await tester.pumpAndSettle();

          expect(find.text('مركز التقارير والتحليلات'), findsOneWidget);
          expect(find.text('تقرير أرصدة وتقييم المخازن'), findsOneWidget);
          expect(tester.takeException(), isNull);

          if (size == const Size(1280, 720)) {
            await tester.tap(find.text('تقرير أرصدة وتقييم المخازن'));
            await tester.pumpAndSettle();
            expect(
              container.read(workspaceProvider).activeTab?.screenId,
              'inventory_stock_report',
            );
          }
        }
      },
    );

    testWidgets(
      'InventoryStockReportScreen footer is flush bottom at 1280x720 and 1920x1080, zero overflow at 720x800, and preset/column switches update immediately',
      (tester) async {
        for (final size in const [
          Size(1280, 720),
          Size(1920, 1080),
          Size(720, 800),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer();
          addTearDown(container.dispose);

          await tester.pumpWidget(
            _wrapApp(container, const InventoryStockReportScreen()),
          );
          await tester.pumpAndSettle();

          final footerFinder = find.byKey(
            const Key('inventory_stock_report_bottom_footer'),
          );
          expect(footerFinder, findsOneWidget);
          expect(find.text('من تاريخ'), findsOneWidget);
          expect(find.text('إلى تاريخ'), findsOneWidget);
          expect(find.text('آخر 7 أيام'), findsNothing);
          expect(find.text('نطاق مخصص'), findsNothing);

          if (size.width >= 1200) {
            final rect = tester.getRect(footerFinder);
            expect((size.height - rect.bottom).abs(), lessThanOrEqualTo(2.0));
            expect((size.width - rect.width).abs(), lessThanOrEqualTo(2.0));
          }
          if (size == const Size(1280, 720)) {
            final tableFinder = find.byWidgetPredicate(
              (w) => w.runtimeType.toString().startsWith('WatadReportTableView'),
            );
            expect(tableFinder, findsOneWidget);
            expect(tester.getRect(tableFinder).height, greaterThanOrEqualTo(280.0));
          }
          expect(tester.takeException(), isNull);
        }

        // Test live preset switch & Column Chooser toggling on 1440x900
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);
        await tester.pumpWidget(
          _wrapApp(container, const InventoryStockReportScreen()),
        );
        await tester.pumpAndSettle();

        // Switch preset: كميات فقط -> شامل العرض وتاريخ الانتهاء
        await tester.tap(find.text('كميات فقط'));
        await tester.pumpAndSettle();
        expect(find.text('الوحدة'), findsOneWidget);

        await tester.tap(find.text('شامل العرض وتاريخ الانتهاء'));
        await tester.pumpAndSettle();
        expect(find.text('الباركود'), findsOneWidget);
        expect(find.text('تاريخ انتهاء العرض'), findsOneWidget);

        // Open Column Chooser dialog and toggle `المورد` on
        await tester.tap(find.textContaining('تخصيص الأعمدة'));
        await tester.pumpAndSettle();
        expect(find.byType(WatadReportColumnChooserDialog<InventoryStockRow>), findsOneWidget);

        await tester.tap(find.text('المورد').last);
        await tester.pump();
        await tester.tap(find.text('تطبيق الأعمدة'));
        await tester.pumpAndSettle();

        expect(
          container
              .read(inventoryStockReportProvider)
              .visibleColumns
              .any((c) => c.id == 'supplierName'),
          isTrue,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}

extension on InventoryStockRow {
  InventoryStockRow copyWithZeroForTest() => copyWithQtyForTest(0.0);

  InventoryStockRow copyWithQtyForTest(double qty) => InventoryStockRow(
        rowKey: '${rowKey}_test_$qty',
        product: product,
        productId: productId,
        code: code,
        barcode: barcode,
        name: name,
        sectorName: sectorName,
        departmentName: departmentName,
        groupName: groupName,
        merchandisePath: merchandisePath,
        warehouseId: warehouseId,
        warehouseName: warehouseName,
        supplierId: supplierId,
        supplierName: supplierName,
        unitName: unitName,
        quantity: qty,
        minStock: minStock,
        criticalStock: criticalStock,
        averageCost: averageCost,
        lastNetCost: lastNetCost,
        sellingPrice: sellingPrice,
        promoPrice: promoPrice,
        promoCampaignName: promoCampaignName,
        promoEndDate: promoEndDate,
        expiryDate: expiryDate,
        batchNumber: batchNumber,
      );
}
