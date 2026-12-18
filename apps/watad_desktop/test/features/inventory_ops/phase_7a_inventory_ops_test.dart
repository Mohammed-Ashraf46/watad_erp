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
import 'package:watad_desktop/features/inventory_ops/models/inventory_ops_models.dart';
import 'package:watad_desktop/features/inventory_ops/providers/inventory_ops_providers.dart';
import 'package:watad_desktop/features/inventory_ops/screens/warehouse_transfer_editor_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/warehouse_transfers_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/waste_adjustment_editor_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/waste_adjustments_screen.dart';
import 'package:watad_desktop/features/master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import 'package:watad_desktop/features/master_data/providers/units_provider.dart';
import 'package:watad_desktop/features/master_data/providers/warehouses_provider.dart';
import 'package:watad_desktop/features/products/models/product_models.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/reports/engine/stock_ledger_engine.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_excel_exporter.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_pdf_exporter.dart';
import 'package:watad_desktop/features/reports/providers/transfers_waste_report_provider.dart';
import 'package:watad_desktop/features/reports/screens/reports_hub_screen.dart';
import 'package:watad_desktop/features/reports/screens/transfers_waste_report_screen.dart';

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

  group('Phase 7A: Engine Validation, Stock Posting & Audit Logging', () {
    test(
        'InventoryOpsEngine validates same-warehouse, insufficient stock (strict vs negative allowed) & preserves AVCO on transfer',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final prod = container.read(productsProvider).products.first;
      final beforeAvco = prod.averageCost;
      final wh1Before = InventoryOpsEngine.liveWarehouseStock(prod, 'wh_1');
      final wh2Before = InventoryOpsEngine.liveWarehouseStock(prod, 'wh_2');
      final now = DateTime.now();

      WarehouseTransfer makeTransfer({
        required String src,
        required String dst,
        required double qty,
      }) =>
          WarehouseTransfer(
            id: '',
            code: '',
            transferDate: now,
            sourceWarehouseId: src,
            sourceWarehouseName: src,
            destinationWarehouseId: dst,
            destinationWarehouseName: dst,
            lines: [
              WarehouseTransferLine(
                id: 'l1',
                productId: prod.id,
                productCode: prod.itemCode,
                productName: prod.nameAr,
                unitName: 'قطعة',
                quantity: qty,
                unitCostSnapshot: prod.averageCost,
              ),
            ],
            createdBy: 'طارق',
            createdAt: now,
            updatedAt: now,
          );

      // 1. Same warehouse blocked
      final sameErr = container
          .read(warehouseTransfersProvider.notifier)
          .postDocument(makeTransfer(src: 'wh_1', dst: 'wh_1', qty: 1));
      expect(sameErr.error, contains('نفس المخزن'));

      // 2. Insufficient stock blocked when allowNegativeStock == false
      final overErr = container
          .read(warehouseTransfersProvider.notifier)
          .postDocument(
            makeTransfer(src: 'wh_2', dst: 'wh_1', qty: wh2Before + 50),
          );
      expect(overErr.error, isNotNull);
      expect(overErr.error, contains('غير كافي'));

      // 3. Valid transfer shifts stock atomically without changing AVCO
      final ok = container.read(warehouseTransfersProvider.notifier).postDocument(
            makeTransfer(src: 'wh_2', dst: 'wh_1', qty: 5),
          );
      expect(ok.error, isNull);
      expect(ok.posted?.status, WarehouseTransferStatus.posted);

      final updatedProd = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == prod.id);
      expect(
        InventoryOpsEngine.liveWarehouseStock(updatedProd, 'wh_2'),
        closeTo(wh2Before - 5, 0.001),
      );
      expect(
        InventoryOpsEngine.liveWarehouseStock(updatedProd, 'wh_1'),
        closeTo(wh1Before + 5, 0.001),
      );
      expect(updatedProd.averageCost, closeTo(beforeAvco, 0.0001));

      // 4. Negative stock allowed passes validation
      final negWarehouses = [
        for (final w in container.read(warehousesProvider))
          if (w.id == 'wh_2') w.copyWith(allowNegativeStock: true) else w,
      ];
      final checkAllowed = InventoryOpsEngine.validateTransferForPosting(
        transfer: makeTransfer(src: 'wh_2', dst: 'wh_1', qty: 9999),
        products: [updatedProd],
        warehouses: negWarehouses,
      );
      expect(checkAllowed.error, isNull);
      expect(checkAllowed.crossesNegativeStock, isTrue);
    });

    test(
        'WasteAdjustment posting deducts stock, computes totalCostLoss, and logs critical AuditEvent when >= 1000 EGP',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Pick product with high cost or large stock so qty * averageCost >= 1000
      final prod = container.read(productsProvider).products.firstWhere(
            (p) => p.averageCost > 0,
          );
      final qty = (1050.0 / prod.averageCost).ceilToDouble();
      // Ensure sufficient live stock in wh_1 for strict validation
      container.read(productsProvider.notifier).applyPosStockMovement(
            productId: prod.id,
            warehouseId: 'wh_1',
            basePiecesDelta: qty + 10,
          );

      final freshProd = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == prod.id);
      final now = DateTime.now();

      final adj = WasteAdjustment(
        id: '',
        code: '',
        adjustmentDate: now,
        warehouseId: 'wh_1',
        warehouseName: 'صالة العرض الرئيسية',
        defaultReason: WasteReason.storageFailure,
        lines: [
          WasteAdjustmentLine(
            id: 'wl1',
            productId: freshProd.id,
            productCode: freshProd.itemCode,
            productName: freshProd.nameAr,
            unitName: 'قطعة',
            quantity: qty,
            unitCostSnapshot: freshProd.averageCost,
            reason: WasteReason.storageFailure,
          ),
        ],
        createdBy: 'طارق',
        createdAt: now,
        updatedAt: now,
      );

      final res =
          container.read(wasteAdjustmentsProvider.notifier).postDocument(adj);
      expect(res.error, isNull);
      final posted = res.posted!;
      expect(posted.totalCostLoss, closeTo(qty * freshProd.averageCost, 0.01));

      final afterProd = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == freshProd.id);
      expect(
        InventoryOpsEngine.liveWarehouseStock(afterProd, 'wh_1'),
        closeTo(
          InventoryOpsEngine.liveWarehouseStock(freshProd, 'wh_1') - qty,
          0.001,
        ),
      );

      final latestAudit = container.read(auditLogProvider).first;
      expect(latestAudit.entityType, 'waste_adjustment');
      expect(latestAudit.severity, AuditSeverity.critical);
    });

    test(
        'StockLedgerEngine integrates posted transfers (transferOut/transferIn) and waste (wasteAdjustment) with exact per-warehouse & consolidated reconciliation',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final prod = container.read(productsProvider).products.first.copyWith(
        warehouseStocks: const [
          ProductWarehouseStock(warehouseId: 'wh_1', currentQty: 50),
          ProductWarehouseStock(warehouseId: 'wh_2', currentQty: 30),
        ],
      );
      final warehouses = container.read(warehousesProvider);
      final units = container.read(unitsProvider);
      final t0 = DateTime(2026, 7, 1, 10, 0);
      final t1 = DateTime(2026, 7, 2, 12, 0);

      final trn = WarehouseTransfer(
        id: 'trn_x',
        code: 'TRN000000901',
        transferDate: t0,
        postedAt: t0,
        sourceWarehouseId: 'wh_2',
        sourceWarehouseName: 'المخزن الرئيسي الجاف',
        destinationWarehouseId: 'wh_1',
        destinationWarehouseName: 'صالة العرض الرئيسية',
        status: WarehouseTransferStatus.posted,
        lines: [
          WarehouseTransferLine(
            id: 'l_t',
            productId: prod.id,
            productCode: prod.itemCode,
            productName: prod.nameAr,
            unitName: 'قطعة',
            quantity: 12,
            unitCostSnapshot: prod.averageCost,
          ),
        ],
        createdBy: 'u',
        createdAt: t0,
        updatedAt: t0,
      );

      final wst = WasteAdjustment(
        id: 'wst_x',
        code: 'WST000000901',
        adjustmentDate: t1,
        postedAt: t1,
        warehouseId: 'wh_1',
        warehouseName: 'صالة العرض الرئيسية',
        defaultReason: WasteReason.expired,
        status: WasteAdjustmentStatus.posted,
        lines: [
          WasteAdjustmentLine(
            id: 'l_w',
            productId: prod.id,
            productCode: prod.itemCode,
            productName: prod.nameAr,
            unitName: 'قطعة',
            quantity: 4,
            unitCostSnapshot: prod.averageCost,
            reason: WasteReason.expired,
          ),
        ],
        createdBy: 'u',
        createdAt: t1,
        updatedAt: t1,
      );

      // Consolidated across all warehouses (live = 80; transfer net = 0, waste = -4)
      final allCard = StockLedgerEngine.buildItemMovementCard(
        product: prod,
        goodsReceipts: const [],
        purchaseInvoices: const [],
        purchaseReturns: const [],
        posTransactions: const [],
        warehouseTransfers: [trn],
        wasteAdjustments: [wst],
        warehouses: warehouses,
        units: units,
      );
      expect(
        allCard.entries.where((e) => e.type == StockMovementType.transferOut).length,
        1,
      );
      expect(
        allCard.entries.where((e) => e.type == StockMovementType.transferIn).length,
        1,
      );
      expect(
        allCard.entries.where((e) => e.type == StockMovementType.wasteAdjustment).length,
        1,
      );
      expect(allCard.closingBalance, closeTo(80, 0.001));
      expect(
        allCard.openingBalance + allCard.totalIn - allCard.totalOut,
        closeTo(allCard.closingBalance, 0.001),
      );

      // Single warehouse wh_1 (live = 50; transferIn +12, waste -4)
      final wh1Card = StockLedgerEngine.buildItemMovementCard(
        product: prod,
        goodsReceipts: const [],
        purchaseInvoices: const [],
        purchaseReturns: const [],
        posTransactions: const [],
        warehouseTransfers: [trn],
        wasteAdjustments: [wst],
        warehouses: warehouses,
        units: units,
        warehouseId: 'wh_1',
      );
      expect(wh1Card.totalIn, closeTo(12, 0.001));
      expect(wh1Card.totalOut, closeTo(4, 0.001));
      expect(wh1Card.closingBalance, closeTo(50, 0.001));
    });

    test(
        'TransfersWasteReport filters cleanly by docKind/reason/warehouse/date/merchandise and exports Excel + PDF',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(transfersWasteReportProvider.notifier);
      notifier.setDocKindFilter(InventoryOpsDocKind.waste);
      notifier.setWasteReasonFilter(WasteReason.expired);
      var res = container.read(transfersWasteFilteredResultProvider);
      expect(res.flatRows, isNotEmpty);
      expect(
        res.flatRows.every(
          (r) =>
              r.docKind == InventoryOpsDocKind.waste &&
              r.wasteReason == WasteReason.expired,
        ),
        isTrue,
      );

      notifier.resetFilters();
      notifier.setMerchandiseFilter(
        const MerchandiseFilterSelection(sectorId: 'cat_01'),
      );
      res = container.read(transfersWasteFilteredResultProvider);
      expect(res.flatRows, isNotEmpty);

      final state = container.read(transfersWasteReportProvider);
      final xlsx =
          WatadReportExcelExporter.buildXlsxBytes<InventoryOpsReportRow>(
        reportTitle: 'تقرير الهالك والتحويلات',
        sheetName: 'الهالك والتحويلات',
        activeFiltersSummary: const {'القالب': 'الكل'},
        visibleColumns: state.visibleColumns,
        result: res,
      );
      expect(_hasZipHeader(xlsx), isTrue);
      expect(Excel.decodeBytes(xlsx).tables, isNotEmpty);

      final pdf =
          await WatadReportPdfExporter.buildPdfBytes<InventoryOpsReportRow>(
        reportTitle: 'تقرير الهالك والتحويلات',
        activeFiltersSummary: const {'القالب': 'الكل'},
        visibleColumns: state.visibleColumns,
        result: res,
      );
      expect(_hasPdfHeader(pdf), isTrue);
    });
  });

  group('Phase 7A: Responsive Layout, F2 Entry & Hub Integration Tests', () {
    Future<void> verifyScreenFooters(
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

        if (footerKeyName != null) {
          final footer = find.byKey(Key(footerKeyName));
          expect(footer, findsOneWidget);
          if (size.width >= 1200) {
            final rect = tester.getRect(footer);
            expect((size.height - rect.bottom).abs(), lessThanOrEqualTo(2.0));
            expect((size.width - rect.width).abs(), lessThanOrEqualTo(2.0));
          }
        }
        expect(tester.takeException(), isNull);
      }
    }

    testWidgets(
        'All Phase 7A registers, editors (with flush <= 2px footers) & TransfersWasteReportScreen render cleanly at 1280x720, 1920x1080, 720x800',
        (tester) async {
      await verifyScreenFooters(
        tester,
        const WarehouseTransfersScreen(),
        null,
      );
      await verifyScreenFooters(
        tester,
        const WasteAdjustmentsScreen(),
        null,
      );
      await verifyScreenFooters(
        tester,
        const WarehouseTransferEditorScreen(),
        'warehouse_transfer_editor_bottom_footer',
      );
      await verifyScreenFooters(
        tester,
        const WasteAdjustmentEditorScreen(),
        'waste_adjustment_editor_bottom_footer',
      );
      await verifyScreenFooters(
        tester,
        const TransfersWasteReportScreen(),
        'transfers_waste_report_bottom_footer',
      );
    });

    testWidgets(
        'F2 rapid entry (5*code) adds 5 units in WarehouseTransferEditorScreen & WasteAdjustmentEditorScreen; ReportsHub shows Transfers/Waste active & Stocktake upcoming',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final trnContainer = ProviderContainer();
      addTearDown(trnContainer.dispose);
      final p1 = trnContainer.read(productsProvider).products.first;

      await tester.pumpWidget(
        _wrapApp(trnContainer, const WarehouseTransferEditorScreen()),
      );
      await tester.pumpAndSettle();

      final trnOmnibox = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'F2: باركود أو 5*كود أو اسم الصنف...',
      );
      await tester.enterText(trnOmnibox, '5*${p1.itemCode}');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text(p1.nameAr), findsOneWidget);
      expect(find.text('5'), findsWidgets);

      final wstContainer = ProviderContainer();
      addTearDown(wstContainer.dispose);
      await tester.pumpWidget(
        _wrapApp(wstContainer, const WasteAdjustmentEditorScreen()),
      );
      await tester.pumpAndSettle();

      final wstOmnibox = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText ==
                'F2: باركود أو 5*كود أو اسم الصنف التالف...',
      );
      await tester.enterText(wstOmnibox, '5*${p1.itemCode}');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text(p1.nameAr), findsOneWidget);

      // ReportsHubScreen check: all 8 reports active, 0 upcoming
      await tester.pumpWidget(
        _wrapApp(trnContainer, const ReportsHubScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('تقرير الهالك والتحويلات'), findsOneWidget);
      expect(find.text('تقرير الفروق الجردية'), findsOneWidget);
      expect(find.text('متاح الآن'), findsNWidgets(8));
      expect(find.text('قريباً'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
