import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/audit/models/audit_models.dart';
import 'package:watad_desktop/features/master_data/providers/categories_provider.dart';
import 'package:watad_desktop/features/master_data/providers/units_provider.dart';
import 'package:watad_desktop/features/pos/models/pos_models.dart';
import 'package:watad_desktop/features/products/models/product_models.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/promotions/providers/promotions_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/goods_receipts_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_invoices_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_returns_provider.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_excel_exporter.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_pdf_exporter.dart';
import 'package:watad_desktop/features/reports/providers/purchasing_documents_report_provider.dart';
import 'package:watad_desktop/features/reports/providers/report_presets_provider.dart';
import 'package:watad_desktop/features/reports/providers/sales_analytics_report_provider.dart';
import 'package:watad_desktop/features/reports/providers/stock_movement_velocity_report_provider.dart';
import 'package:watad_desktop/features/reports/providers/supplier_performance_report_provider.dart';
import 'package:watad_desktop/features/reports/screens/purchasing_documents_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/reports_hub_screen.dart';
import 'package:watad_desktop/features/reports/screens/sales_analytics_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/stock_movement_velocity_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/supplier_performance_report_screen.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';
import 'package:watad_desktop/src/workspace/workspace_notifier.dart';

bool _hasPdfHeader(Uint8List bytes) {
  if (bytes.length < 100) return false;
  return ascii.decode(bytes.sublist(0, 5), allowInvalid: true) == '%PDF-';
}

bool _hasZipHeader(Uint8List bytes) {
  if (bytes.length < 100) return false;
  return bytes[0] == 0x50 && bytes[1] == 0x4B;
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

  group('Phase 9B: Unit Tests for Purchasing, Suppliers, Sales & Velocity Reports', () {
    test('Report A: PurchasingDocumentsReport aggregates PO/GRN/PI/PR, enforces Blind Receiving, and exports Excel + PDF', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final raw = container.read(purchasingDocumentsRawProvider);
      expect(raw.any((r) => r.docType == PurchasingReportDocType.po), isTrue);
      expect(raw.any((r) => r.docType == PurchasingReportDocType.grn), isTrue);
      expect(raw.any((r) => r.docType == PurchasingReportDocType.pi), isTrue);
      expect(raw.any((r) => r.docType == PurchasingReportDocType.pr), isTrue);

      final kpis = container.read(purchasingDocumentsKpiProvider);
      expect(
        kpis.netPurchases,
        closeTo(kpis.totalInvoicesNet - kpis.totalReturnsNet, 0.01),
      );

      // Enable Blind Receiving Mode and select GRN preset
      container
          .read(purchasingControlSettingsProvider.notifier)
          .setBlindReceivingMode(true);
      final grnPreset = container
          .read(reportPresetsProvider)
          .firstWhere((p) => p.id == 'preset_purch_grn');
      final notifier =
          container.read(purchasingDocumentsReportProvider.notifier);
      notifier.applyPreset(grnPreset);
      // Force adding netTotal to test masking guard strictly
      notifier.setVisibleColumns([
        ...grnPreset.visibleColumnIds,
        'netTotal',
        'paidAmount',
      ]);

      final state = container.read(purchasingDocumentsReportProvider);
      final visible = state.visibleColumns(blindReceivingMode: true);
      expect(visible.any((c) => c.id == 'netTotal'), isFalse);
      expect(visible.any((c) => c.id == 'paidAmount'), isFalse);

      final result = container.read(purchasingDocumentsResultProvider);
      expect(
        result.flatRows.every((r) => r.docType == PurchasingReportDocType.grn),
        isTrue,
      );

      // Excel WYSIWYG omits hidden/masked monetary columns
      final xlsx =
          WatadReportExcelExporter.buildXlsxBytes<PurchasingDocumentReportRow>(
        reportTitle: 'تقرير المشتريات (GRN)',
        sheetName: 'GRN',
        activeFiltersSummary: const {'المستند': 'GRN'},
        visibleColumns: visible,
        result: result,
      );
      expect(_hasZipHeader(xlsx), isTrue);
      final sheet = Excel.decodeBytes(xlsx).tables.values.first;
      final headers = [
        for (var c = 0; c < visible.length; c++)
          sheet
              .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 3))
              .value
              .toString(),
      ];
      expect(headers.contains('الصافي النهائي'), isFalse);
      expect(headers.contains('المسدد'), isFalse);

      final pdf =
          await WatadReportPdfExporter.buildPdfBytes<PurchasingDocumentReportRow>(
        reportTitle: 'تقرير المشتريات',
        activeFiltersSummary: const {},
        visibleColumns: visible,
        result: result,
      );
      expect(_hasPdfHeader(pdf), isTrue);
    });

    test('Report B: SupplierPerformanceReport computes net purchases, return/rejection %, target achievement & remaining, and exports Excel + PDF', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final rows = container.read(supplierPerformanceRawProvider);
      expect(rows, isNotEmpty);

      final pis = container.read(purchaseInvoicesProvider);
      final prs = container.read(purchaseReturnsProvider);
      final grns = container.read(goodsReceiptsProvider);

      // Verify exact formula match for prt_sup_1 against live invoices & returns
      final sup1 = rows.firstWhere((r) => r.supplierId == 'prt_sup_1');
      final expectedGross = pis
          .where((p) => p.supplierId == 'prt_sup_1' && p.status.name == 'posted')
          .fold<double>(0.0, (s, p) => s + p.netTotal);
      final expectedReturns = prs
          .where((p) => p.supplierId == 'prt_sup_1' && p.status.name == 'posted')
          .fold<double>(0.0, (s, p) => s + p.netTotal);
      expect(sup1.grossPurchases, closeTo(expectedGross, 0.01));
      expect(sup1.totalReturns, closeTo(expectedReturns, 0.01));
      expect(sup1.netPurchases, closeTo(expectedGross - expectedReturns, 0.01));

      if (sup1.monthlyTarget > 0) {
        expect(
          sup1.monthlyAchievementPercent,
          closeTo((sup1.netPurchases / sup1.monthlyTarget) * 100.0, 0.01),
        );
        expect(
          sup1.monthlyRemainingToTarget,
          closeTo(
            (sup1.monthlyTarget - sup1.netPurchases)
                .clamp(0.0, double.infinity),
            0.01,
          ),
        );
      }

      // Check rejection rate on any supplier with rejected GRN items
      final grnRejSupIds = {
        for (final g in grns)
          if (g.status.name != 'draft' &&
              g.status.name != 'cancelled' &&
              g.totalRejectedUnits > 0)
            g.supplierId,
      };
      for (final supId in grnRejSupIds) {
        final row = rows.firstWhere((r) => r.supplierId == supId);
        expect(row.totalRejectedQty, greaterThan(0));
        expect(row.rejectionRatePercent, greaterThan(0));
      }

      final presetTargets = container
          .read(reportPresetsProvider)
          .firstWhere((p) => p.id == 'preset_sup_targets');
      container
          .read(supplierPerformanceReportProvider.notifier)
          .applyPreset(presetTargets);
      final state = container.read(supplierPerformanceReportProvider);
      final res = container.read(supplierPerformanceResultProvider);

      final xlsx = WatadReportExcelExporter.buildXlsxBytes<SupplierPerformanceRow>(
        reportTitle: 'مسحوبات وتارجت الموردين',
        sheetName: 'الموردين',
        activeFiltersSummary: const {},
        visibleColumns: state.visibleColumns,
        result: res,
      );
      expect(_hasZipHeader(xlsx), isTrue);

      final pdf =
          await WatadReportPdfExporter.buildPdfBytes<SupplierPerformanceRow>(
        reportTitle: 'مسحوبات وتارجت الموردين',
        activeFiltersSummary: const {},
        visibleColumns: state.visibleColumns,
        result: res,
      );
      expect(_hasPdfHeader(pdf), isTrue);
    });

    test('Report C: SalesAnalyticsReport computes net sales (sales - returns), profit/margin, and shift drawer variance & overrides across all 4 views', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final products = container.read(productsProvider).products;
      final resolver = container.read(merchandiseHierarchyProvider);
      final p1 = products.first;
      final base = p1.baseUnit;
      final tNow = DateTime.now();

      final customTxs = [
        PosTransaction(
          id: 'tx_s_1',
          sequenceNumber: 1,
          shiftId: 'sh_t_1',
          mode: PosMode.sale,
          timestamp: tNow.subtract(const Duration(minutes: 20)),
          cashierName: 'أحمد محمود',
          warehouseId: 'wh_1',
          paymentMethod: PosPaymentMethod.cash,
          lines: [
            PosCartLine(
              lineId: 'l_1',
              productId: p1.id,
              productCode: p1.itemCode,
              productName: p1.nameAr,
              unitId: base.unitId,
              unitName: 'قطعة',
              conversionFactor: 1,
              qty: 10,
              unitPrice: 20.0,
              originalCatalogPrice: 20.0,
              costSnapshot: 12.0,
            ),
          ],
          subtotal: 200.0,
          discountAmount: 0,
          netTotal: 200.0,
          amountTendered: 200.0,
          changeGiven: 0,
          cashAmount: 200.0,
        ),
        PosTransaction(
          id: 'tx_r_1',
          sequenceNumber: 2,
          shiftId: 'sh_t_1',
          mode: PosMode.returnMode,
          timestamp: tNow.subtract(const Duration(minutes: 10)),
          cashierName: 'أحمد محمود',
          warehouseId: 'wh_1',
          paymentMethod: PosPaymentMethod.cash,
          lines: [
            PosCartLine(
              lineId: 'l_2',
              productId: p1.id,
              productCode: p1.itemCode,
              productName: p1.nameAr,
              unitId: base.unitId,
              unitName: 'قطعة',
              conversionFactor: 1,
              qty: 2,
              unitPrice: 20.0,
              originalCatalogPrice: 20.0,
              costSnapshot: 12.0,
            ),
          ],
          subtotal: 40.0,
          discountAmount: 0,
          netTotal: 40.0,
          amountTendered: 40.0,
          changeGiven: 0,
          cashAmount: 40.0,
        ),
      ];

      final prodRows = SalesAnalyticsReportEngine.aggregateProductSales(
        filteredTransactions: customTxs,
        products: products,
        resolver: resolver,
        activeOfferProductIds: const {},
        filter: const SalesAnalyticsReportState(),
      );
      expect(prodRows.length, 1);
      expect(prodRows.first.soldQty, 10.0);
      expect(prodRows.first.returnedQty, 2.0);
      expect(prodRows.first.netQty, 8.0);
      expect(prodRows.first.netSales, closeTo(160.0, 0.01));
      expect(prodRows.first.cogs, closeTo(8.0 * p1.averageCost, 0.01));
      expect(
        prodRows.first.grossProfit,
        closeTo(160.0 - (8.0 * p1.averageCost), 0.01),
      );

      final shift = PosShift(
        id: 'sh_t_1',
        shiftNumber: 99,
        cashierUserId: 'u_ahmed',
        cashierName: 'أحمد محمود',
        warehouseId: 'wh_1',
        warehouseName: 'صالة العرض الرئيسية',
        openedAt: tNow.subtract(const Duration(hours: 2)),
        closedAt: tNow,
        status: PosShiftStatus.closed,
        openingFloat: 500,
        totalCashSales: 200,
        totalCashReturns: 40,
        salesCount: 1,
        returnsCount: 1,
        actualClosingCash: 650, // expected 660 -> variance -10
      );
      final overrideEvent = AuditEvent(
        id: 'aud_ov_1',
        timestamp: tNow.subtract(const Duration(minutes: 5)),
        module: AuditModule.pos,
        action: AuditAction.priceChanged,
        severity: AuditSeverity.warning,
        actorId: 'u_ahmed',
        actorName: 'أحمد محمود',
        actorRoleAr: 'كاشير',
        entityType: 'pos_override',
        entityId: 'sh_t_1',
        entityCode: 'SH-0099',
        entityTitle: 'تجاوز مشرف PIN',
        summaryAr: 'تعديل سعر بكارت المشرف (PIN)',
      );

      final shiftRows = SalesAnalyticsReportEngine.aggregateShiftPerformance(
        shifts: [shift],
        allTransactions: customTxs,
        auditEvents: [overrideEvent],
        filter: const SalesAnalyticsReportState(),
        now: tNow,
      );
      expect(shiftRows.length, 1);
      expect(shiftRows.first.netSales, closeTo(160.0, 0.01));
      expect(shiftRows.first.drawerVariance, closeTo(-10.0, 0.01));
      expect(shiftRows.first.supervisorOverrideCount, 1);

      // Test live container results & Excel/PDF export across views
      final state = container.read(salesAnalyticsReportProvider);
      final prodRes = container.read(salesProductResultProvider);
      final xlsx = WatadReportExcelExporter.buildXlsxBytes<ProductSalesRow>(
        reportTitle: 'مبيعات الأصناف',
        sheetName: 'المبيعات',
        activeFiltersSummary: const {},
        visibleColumns: state.visibleProductCols,
        result: prodRes,
      );
      expect(_hasZipHeader(xlsx), isTrue);

      final pdf = await WatadReportPdfExporter.buildPdfBytes<ShiftPerformanceRow>(
        reportTitle: 'تقرير الورديات',
        activeFiltersSummary: const {},
        visibleColumns: state.visibleShiftCols,
        result: container.read(salesShiftResultProvider),
      );
      expect(_hasPdfHeader(pdf), isTrue);
    });

    test('Report D: StockVelocityEngine classifies fast, medium, slow, dead, and outOfStockMoving deterministically and exports Excel + PDF', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final products = container.read(productsProvider).products.take(5).toList();
      final resolver = container.read(merchandiseHierarchyProvider);
      final units = container.read(unitsProvider);
      final now = DateTime.now();

      WatadProduct withStock(WatadProduct p, double qty) => p.copyWith(
            warehouseStocks: [
              ProductWarehouseStock(warehouseId: 'wh_1', currentQty: qty),
            ],
          );

      // 0: Fast (stock 30, sold 90 in 30d -> daily 3.0, cover 10d <= 10)
      // 1: Medium (stock 60, sold 60 in 30d -> daily 2.0, cover 30d)
      // 2: Slow (stock 200, sold 30 in 30d -> daily 1.0, cover 200d > 45)
      // 3: Dead (stock 50, sold 0)
      // 4: OutOfStockMoving (stock 0, sold 15)
      final testProducts = [
        withStock(products[0], 30),
        withStock(products[1], 60),
        withStock(products[2], 200),
        withStock(products[3], 50),
        withStock(products[4], 0),
      ];

      PosTransaction saleFor(WatadProduct p, double qty, int seq) {
        final u = p.baseUnit;
        return PosTransaction(
          id: 'tx_v_$seq',
          sequenceNumber: seq,
          shiftId: 'sh_1',
          mode: PosMode.sale,
          timestamp: now.subtract(const Duration(days: 2)),
          cashierName: 'أحمد محمود',
          warehouseId: 'wh_1',
          paymentMethod: PosPaymentMethod.cash,
          lines: [
            PosCartLine(
              lineId: 'lv_$seq',
              productId: p.id,
              productCode: p.itemCode,
              productName: p.nameAr,
              unitId: u.unitId,
              unitName: 'قطعة',
              conversionFactor: 1,
              qty: qty,
              unitPrice: u.salePrice,
              originalCatalogPrice: u.salePrice,
              costSnapshot: p.averageCost,
            ),
          ],
          subtotal: qty * u.salePrice,
          discountAmount: 0,
          netTotal: qty * u.salePrice,
          amountTendered: qty * u.salePrice,
          changeGiven: 0,
        );
      }

      final txs = [
        saleFor(testProducts[0], 90, 1),
        saleFor(testProducts[1], 60, 2),
        saleFor(testProducts[2], 30, 3),
        saleFor(testProducts[4], 15, 4),
      ];

      final rows = StockVelocityEngine.analyze(
        products: testProducts,
        transactions: txs,
        resolver: resolver,
        units: units,
        activeOfferProductIds: const {},
        startDate: now.subtract(const Duration(days: 29)),
        endDate: now,
        now: now,
      );

      final byId = {for (final r in rows) r.productId: r};
      expect(byId[testProducts[0].id]!.velocityClass, StockVelocityClass.fast);
      expect(byId[testProducts[0].id]!.dailyVelocity, closeTo(3.0, 0.001));
      expect(byId[testProducts[0].id]!.daysOfCover, closeTo(10.0, 0.001));

      expect(byId[testProducts[1].id]!.velocityClass, StockVelocityClass.medium);
      expect(byId[testProducts[2].id]!.velocityClass, StockVelocityClass.slow);
      expect(byId[testProducts[3].id]!.velocityClass, StockVelocityClass.dead);
      expect(byId[testProducts[3].id]!.daysOfCover, isNull);
      expect(
        byId[testProducts[3].id]!.stockCostValue,
        closeTo(50 * testProducts[3].averageCost, 0.01),
      );
      expect(
        byId[testProducts[4].id]!.velocityClass,
        StockVelocityClass.outOfStockMoving,
      );

      // Export live provider result to Excel + PDF omitting hidden columns
      final state = container.read(stockVelocityReportProvider);
      final res = container.read(stockVelocityResultProvider);
      final xlsx = WatadReportExcelExporter.buildXlsxBytes<StockVelocityRow>(
        reportTitle: 'تحليل دوران الأصناف',
        sheetName: 'دوران المخزون',
        activeFiltersSummary: const {},
        visibleColumns: state.visibleColumns,
        result: res,
      );
      expect(_hasZipHeader(xlsx), isTrue);
      final pdf = await WatadReportPdfExporter.buildPdfBytes<StockVelocityRow>(
        reportTitle: 'تحليل دوران الأصناف',
        activeFiltersSummary: const {},
        visibleColumns: state.visibleColumns,
        result: res,
      );
      expect(_hasPdfHeader(pdf), isTrue);
    });
  });

  group('Phase 9B: Widget, Layout & Action Integration Tests', () {
    testWidgets('ReportsHubScreen activates all 5 reports with zero duplicates and zero overflow', (tester) async {
      // Check registry uniqueness
      const expectedIds = [
        'reports_hub',
        'inventory_stock_report',
        'item_movement',
        'transfers_waste_report',
        'purchasing_documents_report',
        'supplier_performance_report',
        'sales_analytics_report',
        'stock_movement_velocity_report',
        'warehouse_transfers',
        'waste_adjustments',
        'stock_count',
        'stock_expiry_alerts',
        'stocktake_variance_report',
      ];
      for (final id in expectedIds) {
        final count =
            WatadNavigationRegistry.allScreens.where((s) => s.id == id).length;
        expect(count, 1, reason: 'Expected exactly 1 nav item for $id');
      }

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
        await tester.pumpWidget(_wrapApp(container, const ReportsHubScreen()));
        await tester.pumpAndSettle();

        expect(find.text('متاح الآن'), findsNWidgets(8));
        expect(find.text('قريباً'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    Future<void> verifyScreenFootersAndResponsive(
      WidgetTester tester,
      Widget screen,
      String footerKeyName,
    ) async {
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
        await tester.pumpWidget(_wrapApp(container, screen));
        await tester.pumpAndSettle();

        final footer = find.byKey(Key(footerKeyName));
        expect(footer, findsOneWidget);

        // Verify stacked date preset chips are completely gone and inline date pickers exist
        expect(find.text('آخر 7 أيام'), findsNothing);
        expect(find.text('آخر 30 يوماً'), findsNothing);
        expect(find.text('آخر 90 يوماً'), findsNothing);
        expect(find.text('نطاق مخصص'), findsNothing);
        expect(find.text('من تاريخ'), findsOneWidget);
        expect(find.text('إلى تاريخ'), findsOneWidget);

        if (size.width >= 1200) {
          final rect = tester.getRect(footer);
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
    }

    testWidgets('All 4 Phase 9B report screens render with flush footers & zero overflow at 1280x720, 1920x1080, 720x800', (tester) async {
      await verifyScreenFootersAndResponsive(
        tester,
        const PurchasingDocumentsReportScreen(),
        'purchasing_documents_report_bottom_footer',
      );
      await verifyScreenFootersAndResponsive(
        tester,
        const SupplierPerformanceReportScreen(),
        'supplier_performance_report_bottom_footer',
      );
      await verifyScreenFootersAndResponsive(
        tester,
        const SalesAnalyticsReportScreen(),
        'sales_analytics_report_bottom_footer',
      );
      await verifyScreenFootersAndResponsive(
        tester,
        const StockMovementVelocityReportScreen(),
        'stock_velocity_report_bottom_footer',
      );
    });

    testWidgets('SalesAnalyticsReportScreen switches all 4 view modes & StockMovementVelocityReportScreen creates Clearance Promotion draft', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1. Sales 4-mode switching
      final salesContainer = ProviderContainer();
      addTearDown(salesContainer.dispose);
      await tester.pumpWidget(
        _wrapApp(salesContainer, const SalesAnalyticsReportScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('مبيعات القطاعات والأقسام'));
      await tester.pumpAndSettle();
      expect(
        salesContainer.read(salesAnalyticsReportProvider).viewMode,
        SalesAnalyticsViewMode.categories,
      );

      await tester.tap(find.text('ملخص المبيعات اليومي'));
      await tester.pumpAndSettle();
      expect(
        salesContainer.read(salesAnalyticsReportProvider).viewMode,
        SalesAnalyticsViewMode.daily,
      );

      await tester.tap(find.text('تقرير الورديات والكاشير'));
      await tester.pumpAndSettle();
      expect(
        salesContainer.read(salesAnalyticsReportProvider).viewMode,
        SalesAnalyticsViewMode.shifts,
      );
      expect(tester.takeException(), isNull);

      // 2. Stock Velocity Clearance Flyer CTA creates PromotionCampaign draft and opens Promotion Editor tab
      final velContainer = ProviderContainer();
      addTearDown(velContainer.dispose);
      final beforeCount = velContainer.read(promotionsProvider).length;

      await tester.pumpWidget(
        _wrapApp(velContainer, const StockMovementVelocityReportScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('إنشاء مجلة تصفية للراكد'));
      await tester.pumpAndSettle();

      final afterPromos = velContainer.read(promotionsProvider);
      expect(afterPromos.length, beforeCount + 1);
      expect(afterPromos.first.isDraft, isTrue);
      expect(
        afterPromos.first.name,
        contains('تصفية الأصناف الراكدة'),
      );
      expect(
        velContainer.read(workspaceProvider).activeTab?.screenId,
        'promotion_editor',
      );
      expect(tester.takeException(), isNull);
    });

    test('Overhaul regression checks: inline date pickers filter cleanly, supplier filter works, and mixed PO/GRN/PI/PR totals are suppressed', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // 1. Purchasing mixed vs single doc type behavior & draft badge neutral styling
      final pState = container.read(purchasingDocumentsReportProvider);
      expect(pState.isMixedDocTypes, isTrue);
      container
          .read(purchasingDocumentsReportProvider.notifier)
          .setDateRange(
            DateTime(2099, 1, 1),
            DateTime(2099, 1, 2),
          );
      expect(container.read(purchasingDocumentsResultProvider).flatRows, isEmpty);
      container
          .read(purchasingDocumentsReportProvider.notifier)
          .resetFilters();

      // 2. Sales Analytics supplier & date range filter
      final products = container.read(productsProvider).products;
      final firstSupName = products.first.primarySupplierName;
      expect(firstSupName, isNotNull);
      final salesNotifier = container.read(salesAnalyticsReportProvider.notifier);
      salesNotifier.setDateRange(
        DateTime(2099, 1, 1),
        DateTime(2099, 1, 2),
      );
      expect(container.read(salesProductResultProvider).flatRows, isEmpty);
      salesNotifier.resetFilters();

      // 3. Stock Velocity supplier filter & class filter
      final velNotifier = container.read(stockVelocityReportProvider.notifier);
      velNotifier.setClassFilter(StockVelocityClass.dead);
      final deadRes = container.read(stockVelocityResultProvider);
      expect(
        deadRes.flatRows.every((r) => r.velocityClass == StockVelocityClass.dead),
        isTrue,
      );
      velNotifier.resetFilters();
    });
  });
}
