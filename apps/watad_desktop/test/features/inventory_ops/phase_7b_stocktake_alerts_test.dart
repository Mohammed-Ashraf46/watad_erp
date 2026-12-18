import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/audit/models/audit_models.dart';
import 'package:watad_desktop/features/audit/providers/audit_log_provider.dart';
import 'package:watad_desktop/features/inventory_ops/engine/inventory_ops_engine.dart';
import 'package:watad_desktop/features/inventory_ops/engine/stocktake_engine.dart';
import 'package:watad_desktop/features/inventory_ops/models/inventory_alert_models.dart';
import 'package:watad_desktop/features/inventory_ops/models/inventory_ops_models.dart';
import 'package:watad_desktop/features/inventory_ops/models/stocktake_models.dart';
import 'package:watad_desktop/features/inventory_ops/providers/alerts_center_provider.dart';
import 'package:watad_desktop/features/inventory_ops/providers/inventory_ops_providers.dart';
import 'package:watad_desktop/features/inventory_ops/providers/stocktakes_provider.dart';
import 'package:watad_desktop/features/inventory_ops/screens/alerts_center_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/stocktake_editor_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/stocktakes_screen.dart';
import 'package:watad_desktop/features/master_data/providers/categories_provider.dart';
import 'package:watad_desktop/features/master_data/providers/units_provider.dart';
import 'package:watad_desktop/features/master_data/providers/warehouses_provider.dart';
import 'package:watad_desktop/features/products/models/product_models.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/promotions/models/promotion_models.dart';
import 'package:watad_desktop/features/promotions/providers/promotions_provider.dart';
import 'package:watad_desktop/features/purchasing/models/goods_receipt_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/providers/goods_receipts_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_orders_provider.dart';
import 'package:watad_desktop/features/reports/engine/stock_ledger_engine.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_excel_exporter.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_pdf_exporter.dart';
import 'package:watad_desktop/features/reports/providers/stocktake_variance_report_provider.dart';
import 'package:watad_desktop/features/reports/screens/reports_hub_screen.dart';
import 'package:watad_desktop/features/reports/screens/stocktake_variance_report_screen.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';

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

  group('Phase 7B: Stocktaking Engine, AVCO Preservation & Ledger Sync', () {
    test(
        'StocktakeEngine handles cumulative vs overwrite scanning, unexpected shelf SKUs, and mark-uncounted-as-zero',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final products = container.read(productsProvider).products;
      final resolver = container.read(merchandiseHierarchyProvider);
      final units = container.read(unitsProvider);
      final whId = container.read(warehousesProvider).first.id;

      var seq = 1;
      String nextId() => 'l_${seq++}';

      final fullLines = StocktakeEngine.buildLinesFromScope(
        products: products,
        warehouseId: whId,
        scopeType: StocktakeScopeType.fullWarehouse,
        resolver: resolver,
        units: units,
        idGenerator: nextId,
      );
      expect(fullLines.length, greaterThanOrEqualTo(products.where((p) => p.isActive && p.type != WatadProductType.service).length));

      final manualEmpty = StocktakeEngine.buildLinesFromScope(
        products: products,
        warehouseId: whId,
        scopeType: StocktakeScopeType.manualSelection,
        resolver: resolver,
        units: units,
        idGenerator: nextId,
      );
      expect(manualEmpty, isEmpty);

      // Start with first product only, then scan it cumulatively, overwrite it, and scan unexpected 2nd SKU
      final p1 = products[0];
      final p2 = products[1];
      final initial = [fullLines.firstWhere((l) => l.productId == p1.id)];

      final scan1 = StocktakeEngine.applyBarcodeScanToLines(
        lines: initial,
        product: p1,
        qty: 5,
        cumulative: true,
        warehouseId: whId,
        resolver: resolver,
        units: units,
        idGenerator: nextId,
      );
      expect(scan1.wasUnexpectedAdded, isFalse);
      expect(scan1.lines.first.countedQty, 5.0);
      expect(scan1.lines.first.isCounted, isTrue);

      final scan2 = StocktakeEngine.applyBarcodeScanToLines(
        lines: scan1.lines,
        product: p1,
        qty: 3,
        cumulative: true,
        warehouseId: whId,
        resolver: resolver,
        units: units,
        idGenerator: nextId,
      );
      expect(scan2.lines.first.countedQty, 8.0);

      final overwrite = StocktakeEngine.applyBarcodeScanToLines(
        lines: scan2.lines,
        product: p1,
        qty: 4,
        cumulative: false,
        warehouseId: whId,
        resolver: resolver,
        units: units,
        idGenerator: nextId,
      );
      expect(overwrite.lines.first.countedQty, 4.0);

      final unexpected = StocktakeEngine.applyBarcodeScanToLines(
        lines: overwrite.lines,
        product: p2,
        qty: 2,
        cumulative: true,
        warehouseId: whId,
        resolver: resolver,
        units: units,
        idGenerator: nextId,
      );
      expect(unexpected.wasUnexpectedAdded, isTrue);
      expect(unexpected.targetIndex, 0);
      expect(unexpected.lines.length, 2);
      expect(unexpected.lines[0].productId, p2.id);
      expect(unexpected.lines[0].countedQty, 2.0);

      // Mark uncounted as zero only flips uncounted rows
      final zeroed = StocktakeEngine.markUncountedAsZero([
        fullLines.firstWhere((l) => l.productId == p2.id),
        unexpected.lines[1],
      ]);
      expect(zeroed[0].isCounted, isTrue);
      expect(zeroed[0].countedQty, 0.0);
      expect(zeroed[1].countedQty, 4.0);
    });

    test(
        'StocktakesNotifier.postSession applies variance delta, preserves AVCO, logs audit & reconciles StockLedgerEngine',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final whId = container.read(warehousesProvider).first.id;
      final whName = container.read(warehousesProvider).first.name;
      final p0 = container.read(productsProvider).products[0];
      final p1 = container.read(productsProvider).products[1];
      final avcoBefore0 = p0.averageCost;
      final avcoBefore1 = p1.averageCost;
      final stockBefore0 = InventoryOpsEngine.liveWarehouseStock(p0, whId);
      final stockBefore1 = InventoryOpsEngine.liveWarehouseStock(p1, whId);

      // p0 surplus +4, p1 shortage -2
      final session = StocktakeSession(
        id: '',
        code: '',
        sessionDate: DateTime(2026, 12, 16, 14, 0),
        warehouseId: whId,
        warehouseName: whName,
        scopeType: StocktakeScopeType.manualSelection,
        scopeLabel: 'جرد اختباري',
        lines: [
          StocktakeLine(
            id: 'l_test_1',
            productId: p0.id,
            productCode: p0.itemCode,
            productName: p0.nameAr,
            unitName: 'قطعة',
            systemQtySnapshot: stockBefore0,
            countedQty: stockBefore0 + 4.0,
            isCounted: true,
            unitCostSnapshot: avcoBefore0,
          ),
          StocktakeLine(
            id: 'l_test_2',
            productId: p1.id,
            productCode: p1.itemCode,
            productName: p1.nameAr,
            unitName: 'قطعة',
            systemQtySnapshot: stockBefore1,
            countedQty: (stockBefore1 - 2.0).clamp(0.0, double.infinity),
            isCounted: true,
            unitCostSnapshot: avcoBefore1,
          ),
        ],
        createdBy: 'مدير المخزن',
        createdAt: DateTime(2026, 12, 16, 13, 0),
        updatedAt: DateTime(2026, 12, 16, 13, 0),
      );

      final res = container.read(stocktakesProvider.notifier).postSession(session);
      expect(res.error, isNull);
      expect(res.posted, isNotNull);
      expect(res.posted!.status, StocktakeStatus.posted);

      final updatedP0 = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == p0.id);
      final updatedP1 = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == p1.id);

      expect(
        InventoryOpsEngine.liveWarehouseStock(updatedP0, whId),
        closeTo(stockBefore0 + 4.0, 0.0001),
      );
      expect(
        InventoryOpsEngine.liveWarehouseStock(updatedP1, whId),
        closeTo((stockBefore1 - 2.0).clamp(0.0, double.infinity), 0.0001),
      );
      // AVCO strictly preserved
      expect(updatedP0.averageCost, avcoBefore0);
      expect(updatedP1.averageCost, avcoBefore1);

      // Audit event logged
      final auditEvents = container.read(auditLogProvider);
      expect(
        auditEvents.any(
          (e) =>
              e.module == AuditModule.inventory &&
              e.entityType == 'stocktake_session' &&
              e.entityId == res.posted!.id &&
              e.action == AuditAction.approved,
        ),
        isTrue,
      );

      // Ledger reconciles surplus (+4) for p0 cleanly
      final ledger = StockLedgerEngine.buildItemMovementCard(
        product: updatedP0,
        goodsReceipts: const [],
        purchaseInvoices: const [],
        purchaseReturns: const [],
        posTransactions: const [],
        warehouses: container.read(warehousesProvider),
        units: container.read(unitsProvider),
        stocktakes: container.read(stocktakesProvider),
        warehouseId: whId,
      );
      expect(
        ledger.entries.any(
          (e) =>
              e.sourceKind == StockMovementSourceKind.stocktake &&
              e.type == StockMovementType.stocktakeAdjustment &&
              e.docId == res.posted!.id &&
              (e.qtyIn - 4.0).abs() < 0.001,
        ),
        isTrue,
      );
    });
  });

  group('Phase 7B: Stocktake Variance Report & Exports', () {
    test('Builds rows, filters shortage vs surplus, and generates valid XLSX & Arabic PDF', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final allResult = container.read(stocktakeVarianceFilteredResultProvider);
      expect(allResult.flatRows, isNotEmpty);

      container
          .read(stocktakeVarianceReportProvider.notifier)
          .setVarianceFilter(StocktakeVarianceTypeFilter.shortageOnly);
      final shortageOnly =
          container.read(stocktakeVarianceFilteredResultProvider);
      expect(shortageOnly.flatRows.every((r) => r.isShortage), isTrue);

      container
          .read(stocktakeVarianceReportProvider.notifier)
          .setVarianceFilter(StocktakeVarianceTypeFilter.all);
      final fullResult =
          container.read(stocktakeVarianceFilteredResultProvider);
      final cols = stocktakeVarianceColumns.where((c) => c.defaultVisible).toList();

      final xlsx = WatadReportExcelExporter.buildXlsxBytes<
          StocktakeVarianceReportRow>(
        reportTitle: 'تقرير الفروق الجردية',
        sheetName: 'تقرير الفروق الجردية',
        activeFiltersSummary: const {'المستعرض': 'الكل'},
        visibleColumns: cols,
        result: fullResult,
      );
      expect(_hasZipHeader(xlsx), isTrue);
      final book = Excel.decodeBytes(xlsx);
      expect(book.tables.keys, isNotEmpty);

      final pdf = await WatadReportPdfExporter.buildPdfBytes<
          StocktakeVarianceReportRow>(
        reportTitle: 'تقرير الفروق الجردية',
        activeFiltersSummary: const {'المستعرض': 'الكل'},
        visibleColumns: cols,
        result: fullResult,
      );
      expect(_hasPdfHeader(pdf), isTrue);
    });
  });

  group('Phase 7B: Alerts Center Aggregation & 1-Click PO/Waste Actions', () {
    test(
        'Aggregates OOS, LowStock, GRN Expired/ExpiringSoon & OfferEndingSoon; creates Draft POs & Waste Documents',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final productsNotifier = container.read(productsProvider.notifier);
      final products = container.read(productsProvider).products;
      final whList = container.read(warehousesProvider);
      final wh1 = whList.first;
      final now = DateTime.now();

      // Drive a real stocked product to 0 inside one of its actual warehouses
      final p2 = products.firstWhere(
        (p) =>
            p.isActive &&
            p.type != WatadProductType.service &&
            p.warehouseStocks.any((w) => w.currentQty > 0),
      );
      final p0 = products.firstWhere(
        (p) =>
            p.id != p2.id &&
            p.isActive &&
            p.type != WatadProductType.service &&
            p.warehouseStocks.any((w) => w.currentQty > 0),
      );
      final p0WhId =
          p0.warehouseStocks.firstWhere((w) => w.currentQty > 0).warehouseId;
      final p0WhName = whList
          .firstWhere((w) => w.id == p0WhId, orElse: () => wh1)
          .name;

      final targetWhId =
          p2.warehouseStocks.firstWhere((w) => w.currentQty > 0).warehouseId;
      final stock2 = InventoryOpsEngine.liveWarehouseStock(p2, targetWhId);
      if (stock2 > 0) {
        productsNotifier.applyWasteDeduction(
          productId: p2.id,
          warehouseId: targetWhId,
          quantity: stock2,
        );
      }

      // Add a posted GRN with expired batch on p0 inside p0WhId (4 days ago)
      final grnState = container.read(goodsReceiptsProvider);
      final expiredGrn = GoodsReceiptNote(
        id: 'grn_exp_test',
        sequenceNumber: 901,
        status: GoodsReceiptStatus.posted,
        supplierId: 'prt_sup_1',
        supplierCodeSnapshot: '20001',
        supplierNameSnapshot: 'شيبسي مصر للصناعات الغذائية',
        warehouseId: p0WhId,
        warehouseNameSnapshot: p0WhName,
        receiptDate: now.subtract(const Duration(days: 20)),
        lines: [
          GoodsReceiptLine(
            lineId: 'grnl_exp_1',
            productId: p0.id,
            productCode: p0.itemCode,
            productName: p0.nameAr,
            unitId: p0.baseUnit.unitId,
            unitName: 'قطعة',
            conversionFactor: 1,
            receivedQty: 6,
            provisionalUnitCost: p0.averageCost,
            batchNumber: 'BATCH-EXP-9',
            expiryDate: now.subtract(const Duration(days: 4)),
          ),
        ],
      );
      container.read(goodsReceiptsProvider.notifier).state = [
        expiredGrn,
        ...grnState,
      ];

      // Add an active campaign ending in 2 days on a product without longer active campaigns
      final activeIds = container.read(activeProductOffersProvider).keys.toSet();
      final pPromo = products.firstWhere(
        (p) => !activeIds.contains(p.id),
        orElse: () => p2,
      );
      final basePromo = pPromo.baseUnit;
      container.read(promotionsProvider.notifier).publishCampaign(
            PromotionCampaign(
              id: '',
              code: '',
              name: 'عرض نهاية الأسبوع السريع',
              startDate: now.subtract(const Duration(days: 1)),
              endDate: now.add(const Duration(days: 2)),
              items: [
                PromotionItem(
                  id: 'pi_exp_1',
                  productId: pPromo.id,
                  productCode: pPromo.itemCode,
                  productName: pPromo.nameAr,
                  unitName: 'قطعة',
                  regularPrice: basePromo.salePrice,
                  costPrice: pPromo.averageCost,
                  promoPrice: (basePromo.salePrice * 0.8).clamp(
                    1.0,
                    basePromo.salePrice - 1,
                  ),
                ),
              ],
              createdAt: now,
              updatedAt: now,
              createdBy: 'طارق إبراهيم',
            ),
          );

      final alerts = container.read(alertsCenterAllProvider);
      final kpis = container.read(alertsCenterKpisProvider);
      expect(alerts.any((a) => a.alertType == InventoryAlertType.outOfStock && a.productId == p2.id), isTrue);
      expect(alerts.any((a) => a.alertType == InventoryAlertType.batchExpired && a.productId == p0.id), isTrue);
      expect(alerts.any((a) => a.alertType == InventoryAlertType.offerEndingSoon && a.productId == pPromo.id), isTrue);
      expect(kpis.outOfStockCount, greaterThanOrEqualTo(1));
      expect(kpis.expiredCount, greaterThanOrEqualTo(1));
      expect(kpis.offerEndingSoonCount, greaterThanOrEqualTo(1));

      // Filter & verify KPI click toggle
      container
          .read(alertsCenterFilterProvider.notifier)
          .toggleAlertType(InventoryAlertType.batchExpired);
      final onlyExpired = container.read(alertsCenterFilteredProvider);
      expect(onlyExpired, isNotEmpty);
      expect(
        onlyExpired.every((a) => a.alertType == InventoryAlertType.batchExpired),
        isTrue,
      );

      // 1-Click PO creation from OOS alert
      final oosAlert = alerts.firstWhere(
        (a) => a.alertType == InventoryAlertType.outOfStock && a.productId == p2.id,
      );
      final poCountBefore = container.read(purchaseOrdersProvider).orders.length;
      final createdPos = AlertsActionService.createDraftPurchaseOrdersFromAlerts(
        ContainerRefAdapter(container),
        [oosAlert],
      );
      expect(createdPos.length, 1);
      expect(createdPos.first.source, PurchaseOrderSource.autoShortages);
      expect(createdPos.first.status, PurchaseOrderStatus.draft);
      expect(
        container.read(purchaseOrdersProvider).orders.length,
        poCountBefore + 1,
      );

      // 1-Click Waste creation from expired batch alert
      final expAlert = onlyExpired.first;
      final wstCountBefore = container.read(wasteAdjustmentsProvider).length;
      final createdWastes =
          AlertsActionService.createDraftWasteAdjustmentsFromAlerts(
        ContainerRefAdapter(container),
        [expAlert],
      );
      expect(createdWastes.length, 1);
      expect(createdWastes.first.status, WasteAdjustmentStatus.draft);
      expect(createdWastes.first.lines.first.reason, WasteReason.expired);
      expect(
        container.read(wasteAdjustmentsProvider).length,
        wstCountBefore + 1,
      );
    });
  });

  group('Phase 7B: UI, Blind Mode, Scan Speed, Hub Activation & Flush Footers', () {
    testWidgets(
        'StocktakeEditorScreen Blind Count hides system columns and F2 rapid scan updates counted qty',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Load editable active counting session stk_seed_3
      await tester.pumpWidget(
        _wrapApp(container, const StocktakeEditorScreen(sessionId: 'stk_seed_3')),
      );
      await tester.pumpAndSettle();

      // Initially not blind -> system & variance columns visible
      expect(find.text('الدفتري'), findsOneWidget);
      expect(find.text('الفرق'), findsOneWidget);

      // Toggle Blind Count mode -> system & variance columns hidden!
      await tester.tap(find.text('وضع الجرد الأعمى (إخفاء الدفتري والفروقات)'));
      await tester.pumpAndSettle();
      expect(find.text('الدفتري'), findsNothing);
      expect(find.text('الفرق'), findsNothing);
      expect(find.text('قيمة الفرق'), findsNothing);

      // Toggle off Blind Count again and scan 5*<p1.itemCode> via F2 omnibox
      await tester.tap(find.text('وضع الجرد الأعمى (إخفاء الدفتري والفروقات)'));
      await tester.pumpAndSettle();
      expect(find.text('الدفتري'), findsOneWidget);

      final p1 = container.read(productsProvider).products.first;
      final omnibox = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'F2: مسح باركود أو 5*كود للجرد...',
      );
      expect(omnibox, findsOneWidget);
      await tester.enterText(omnibox, '5*${p1.itemCode}');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text(p1.nameAr), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ReportsHubScreen activates all 8 reports with zero upcoming cards & Registry stays deduplicated',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const expectedIds = [
        'stock_count',
        'stock_expiry_alerts',
        'stocktake_variance_report',
        'reports_hub',
        'item_movement',
        'transfers_waste_report',
      ];
      for (final id in expectedIds) {
        final count =
            WatadNavigationRegistry.allScreens.where((s) => s.id == id).length;
        expect(count, 1, reason: 'Duplicate or missing nav item for $id');
      }

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrapApp(container, const ReportsHubScreen()));
      await tester.pumpAndSettle();

      expect(find.text('تقرير الفروق الجردية'), findsOneWidget);
      expect(find.text('متاح الآن'), findsNWidgets(8));
      expect(find.text('قريباً'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    Future<void> verifyScreenFootersAndResponsive(
      WidgetTester tester,
      Widget screen,
      String? footerKeyName,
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

        expect(tester.takeException(), isNull);

        if (size.width >= 1280 && footerKeyName != null) {
          final footer = find.byKey(Key(footerKeyName));
          expect(footer, findsOneWidget);
          final bottom = tester.getBottomRight(footer).dy;
          expect(
            (size.height - bottom).abs(),
            lessThanOrEqualTo(2.0),
            reason:
                '$footerKeyName not flush at $size (bottom=$bottom vs ${size.height})',
          );
        }
      }
    }

    testWidgets(
        'StocktakesScreen, StocktakeEditorScreen, StocktakeVarianceReportScreen & AlertsCenterScreen pass flush footer & zero overflow across 1280x720, 1920x1080, 720x800',
        (tester) async {
      await verifyScreenFootersAndResponsive(
        tester,
        const StocktakesScreen(),
        null,
      );
      await verifyScreenFootersAndResponsive(
        tester,
        const StocktakeEditorScreen(),
        'stocktake_editor_bottom_footer',
      );
      await verifyScreenFootersAndResponsive(
        tester,
        const StocktakeVarianceReportScreen(),
        'stocktake_variance_report_bottom_footer',
      );
      await verifyScreenFootersAndResponsive(
        tester,
        const AlertsCenterScreen(),
        'alerts_center_bottom_footer',
      );
    });
  });
}
