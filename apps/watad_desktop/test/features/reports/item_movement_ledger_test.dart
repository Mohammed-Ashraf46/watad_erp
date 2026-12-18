import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/master_data/providers/categories_provider.dart';
import 'package:watad_desktop/features/master_data/providers/units_provider.dart';
import 'package:watad_desktop/features/master_data/providers/warehouses_provider.dart';
import 'package:watad_desktop/features/pos/models/pos_models.dart';
import 'package:watad_desktop/features/products/models/product_models.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/products/widgets/product_quick_peek_drawer.dart';
import 'package:watad_desktop/features/promotions/models/promotion_models.dart';
import 'package:watad_desktop/features/promotions/providers/promotions_provider.dart';
import 'package:watad_desktop/features/purchasing/models/goods_receipt_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_invoice_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_return_models.dart';
import 'package:watad_desktop/features/reports/engine/stock_ledger_engine.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_excel_exporter.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_pdf_exporter.dart';
import 'package:watad_desktop/features/reports/models/inventory_stock_report_models.dart';
import 'package:watad_desktop/features/reports/providers/inventory_stock_report_provider.dart';
import 'package:watad_desktop/features/reports/providers/item_movement_report_provider.dart';
import 'package:watad_desktop/features/reports/screens/inventory_stock_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/item_movement_card_screen.dart';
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

  group('Part A: Multi-Magazine Farthest Offer Expiry Resolution', () {
    test(
        'InventoryStockReport uses farthestActiveEndDate across overlapping active magazines & null when no offer exists',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final targetFarthestEnd = DateTime(
        today.year,
        today.month,
        today.day,
        23,
        59,
        59,
      ).add(const Duration(days: 25));

      final prod = container.read(productsProvider).products.first;
      final base = prod.baseUnit;
      // Publish a second active magazine with a higher price than promo_seed_1,
      // but a FARTHER endDate (+25 days).
      final published = container.read(promotionsProvider.notifier).publishCampaign(
            PromotionCampaign(
              id: '',
              code: '',
              name: 'مجلة تمديد العروض',
              startDate: today.subtract(const Duration(days: 1)),
              endDate: targetFarthestEnd,
              isDraft: false,
              isEnabled: true,
              priority: 1,
              items: [
                PromotionItem(
                  id: 'it_far_1',
                  productId: prod.id,
                  productCode: prod.itemCode,
                  productName: prod.nameAr,
                  unitName: 'قطعة',
                  regularPrice: base.salePrice,
                  costPrice: prod.averageCost,
                  promoPrice: base.salePrice - 0.50,
                ),
              ],
              createdAt: now,
              updatedAt: now,
              createdBy: 'مدير',
            ),
          );
      expect(published.id, isNotEmpty);

      final rows = container.read(inventoryStockRowsRawProvider);
      final prodRows = rows.where((r) => r.productId == prod.id).toList();
      expect(prodRows, isNotEmpty);
      expect(prodRows.first.promoPrice, 12.50);
      expect(prodRows.first.offerEndDate, targetFarthestEnd);
      expect(prodRows.first.activePromoCampaignCount, greaterThanOrEqualTo(2));

      // Products with no active magazine MUST show null offerEndDate
      final noPromoRow = rows.firstWhere((r) => !r.hasActivePromo);
      expect(noPromoRow.offerEndDate, isNull);

      // Date range filter on offerEndDate isolates the extended offer cleanly
      final notifier = container.read(inventoryStockReportProvider.notifier);
      notifier.setOfferExpiryFilter(InventoryOfferExpiryFilter.within30Days);
      notifier.setOfferDateRange(
        today.add(const Duration(days: 20)),
        today.add(const Duration(days: 26)),
      );
      final filtered =
          container.read(inventoryStockFilteredResultProvider).flatRows;
      expect(filtered.any((r) => r.productId == prod.id), isTrue);
      expect(filtered.every((r) => r.offerEndDate != null), isTrue);
    });
  });

  group('Part B: StockLedgerEngine Chronological Reconciliation & Exports', () {
    test(
        'StockLedgerEngine combines GRN, Direct PI (zero double-counting), PR, POS Sale & POS Return with exact opening/closing balance math',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final product = container.read(productsProvider).products.first.copyWith(
        warehouseStocks: const [
          ProductWarehouseStock(warehouseId: 'wh_1', currentQty: 140),
          ProductWarehouseStock(warehouseId: 'wh_2', currentQty: 25),
        ],
      );
      final warehouses = container.read(warehousesProvider);
      final units = container.read(unitsProvider);
      final base = product.baseUnit;

      final t0 = DateTime(2026, 6, 1, 9, 0);
      final t1 = DateTime(2026, 6, 2, 10, 0);
      final t2 = DateTime(2026, 6, 3, 14, 0);
      final t3 = DateTime(2026, 6, 4, 16, 0);
      final t4 = DateTime(2026, 6, 5, 18, 0);

      // 1. Posted Manual GRN: +50 pcs to wh_1 (and reject 4 -> excluded!)
      final grn1 = GoodsReceiptNote(
        id: 'grn_t1',
        sequenceNumber: 101,
        status: GoodsReceiptStatus.invoiced,
        supplierId: 'sup_1',
        supplierCodeSnapshot: '201',
        supplierNameSnapshot: 'مورد الاختبار',
        warehouseId: 'wh_1',
        warehouseNameSnapshot: 'المخزن الرئيسي',
        receiptDate: t0,
        postedAt: t0,
        linkedInvoiceIds: const ['pi_linked'],
        linkedInvoiceCodes: const ['PI000000501'],
        lines: [
          GoodsReceiptLine(
            lineId: 'grnl_t1',
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            unitId: base.unitId,
            unitName: 'قطعة',
            conversionFactor: 1,
            receivedQty: 45,
            bonusQty: 5,
            rejectedQty: 4,
            provisionalUnitCost: 10,
          ),
        ],
      );

      // 2a. PI linked to grn_t1 -> MUST BE IGNORED (Zero Double Counting!)
      final piLinked = PurchaseInvoice(
        id: 'pi_linked',
        sequenceNumber: 501,
        supplierId: 'sup_1',
        supplierCodeSnapshot: '201',
        supplierNameSnapshot: 'مورد الاختبار',
        warehouseId: 'wh_1',
        warehouseNameSnapshot: 'المخزن الرئيسي',
        invoiceDate: t0,
        postedAt: t0,
        status: PurchaseInvoiceStatus.posted,
        linkedGrnIds: const ['grn_t1'],
        linkedGrnCodes: const ['GRN000000101'],
        lines: [
          PurchaseInvoiceLine(
            lineId: 'pil_dup',
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            unitId: base.unitId,
            unitName: 'قطعة',
            conversionFactor: 1,
            receivedQty: 45,
            bonusQty: 5,
            unitNetCost: 10,
            sourceGrnId: 'grn_t1',
            sourceGrnLineId: 'grnl_t1',
          ),
        ],
      );

      // 2b. Direct unlinked PI: +20 pcs to wh_2
      final piDirect = PurchaseInvoice(
        id: 'pi_direct',
        sequenceNumber: 502,
        supplierId: 'sup_1',
        supplierCodeSnapshot: '201',
        supplierNameSnapshot: 'مورد الاختبار',
        warehouseId: 'wh_2',
        warehouseNameSnapshot: 'مخزن التبريد',
        invoiceDate: t1,
        postedAt: t1,
        status: PurchaseInvoiceStatus.posted,
        lines: [
          PurchaseInvoiceLine(
            lineId: 'pil_dir',
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            unitId: base.unitId,
            unitName: 'قطعة',
            conversionFactor: 1,
            receivedQty: 20,
            unitNetCost: 11,
          ),
        ],
      );

      // 3. Purchase Return: -10 pcs from wh_1
      final pr1 = PurchaseReturn(
        id: 'pr_t1',
        sequenceNumber: 301,
        supplierId: 'sup_1',
        supplierCodeSnapshot: '201',
        supplierNameSnapshot: 'مورد الاختبار',
        warehouseId: 'wh_1',
        warehouseNameSnapshot: 'المخزن الرئيسي',
        returnDate: t2,
        postedAt: t2,
        status: PurchaseReturnStatus.posted,
        lines: [
          PurchaseReturnLine(
            lineId: 'prl_1',
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            unitId: base.unitId,
            unitName: 'قطعة',
            conversionFactor: 1,
            returnQty: 10,
            unitNetCost: 10,
          ),
        ],
      );

      // 4. POS Sale: -15 pcs from wh_1
      final posSale = PosTransaction(
        id: 'tx_s1',
        sequenceNumber: 701,
        shiftId: 'sh_1',
        mode: PosMode.sale,
        timestamp: t3,
        cashierName: 'محمود',
        warehouseId: 'wh_1',
        paymentMethod: PosPaymentMethod.cash,
        subtotal: 300,
        discountAmount: 0,
        netTotal: 300,
        amountTendered: 300,
        changeGiven: 0,
        lines: [
          PosCartLine(
            lineId: 'pl_1',
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            unitId: base.unitId,
            unitName: 'قطعة',
            conversionFactor: 1,
            qty: 15,
            unitPrice: 20,
            originalCatalogPrice: 20,
            costSnapshot: 10,
          ),
        ],
      );

      // 5. POS Return: +3 pcs back into wh_1
      final posReturn = PosTransaction(
        id: 'tx_r1',
        sequenceNumber: 702,
        shiftId: 'sh_1',
        mode: PosMode.returnMode,
        timestamp: t4,
        cashierName: 'محمود',
        warehouseId: 'wh_1',
        paymentMethod: PosPaymentMethod.cash,
        subtotal: 60,
        discountAmount: 0,
        netTotal: 60,
        amountTendered: 0,
        changeGiven: 0,
        lines: [
          PosCartLine(
            lineId: 'pl_2',
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            unitId: base.unitId,
            unitName: 'قطعة',
            conversionFactor: 1,
            qty: 3,
            unitPrice: 20,
            originalCatalogPrice: 20,
            costSnapshot: 10,
          ),
        ],
      );

      // A) Full consolidated card across wh_1 + wh_2 (total live = 165)
      final fullCard = StockLedgerEngine.buildItemMovementCard(
        product: product,
        goodsReceipts: [grn1],
        purchaseInvoices: [piLinked, piDirect],
        purchaseReturns: [pr1],
        posTransactions: [posSale, posReturn],
        warehouses: warehouses,
        units: units,
      );

      // Should have 5 entries (piLinked skipped cleanly!)
      expect(fullCard.entries.length, 5);
      expect(
        fullCard.entries.any((e) => e.docId == 'pi_linked'),
        isFalse,
      );
      expect(fullCard.totalIn, closeTo(50 + 20 + 3, 0.001)); // 73
      expect(fullCard.totalOut, closeTo(10 + 15, 0.001)); // 25
      expect(fullCard.closingBalance, closeTo(165, 0.001));
      expect(
        fullCard.openingBalance + fullCard.totalIn - fullCard.totalOut,
        closeTo(fullCard.closingBalance, 0.001),
      );
      // Opening = 165 - (73 - 25) = 117
      expect(fullCard.openingBalance, closeTo(117, 0.001));
      expect(fullCard.entries.first.balanceBefore, closeTo(117, 0.001));
      expect(fullCard.entries.last.balanceAfter, closeTo(165, 0.001));

      // B) Date-filtered slice: 2026-06-03 to 2026-06-05 (skips grn1 +50 and piDirect +20 -> opening = 117 + 70 = 187)
      final sliceCard = StockLedgerEngine.buildItemMovementCard(
        product: product,
        goodsReceipts: [grn1],
        purchaseInvoices: [piLinked, piDirect],
        purchaseReturns: [pr1],
        posTransactions: [posSale, posReturn],
        warehouses: warehouses,
        units: units,
        startDate: DateTime(2026, 6, 3),
        endDate: DateTime(2026, 6, 5),
      );
      expect(sliceCard.entries.length, 3);
      expect(sliceCard.openingBalance, closeTo(187, 0.001));
      expect(sliceCard.closingBalance, closeTo(165, 0.001));

      // C) Single-warehouse slice (wh_1 live = 140)
      final wh1Card = StockLedgerEngine.buildItemMovementCard(
        product: product,
        goodsReceipts: [grn1],
        purchaseInvoices: [piLinked, piDirect],
        purchaseReturns: [pr1],
        posTransactions: [posSale, posReturn],
        warehouses: warehouses,
        units: units,
        warehouseId: 'wh_1',
      );
      expect(wh1Card.entries.length, 4);
      expect(wh1Card.closingBalance, closeTo(140, 0.001));
      expect(wh1Card.currentLiveStock, closeTo(140, 0.001));
    });

    test('ItemMovement Excel + Arabic RTL PDF export cleanly', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final state = container.read(itemMovementReportProvider);
      final res = container.read(itemMovementReportResultProvider);
      expect(res.flatRows, isNotEmpty);

      final xlsx = WatadReportExcelExporter.buildXlsxBytes<StockMovementEntry>(
        reportTitle: 'كارت حركة الصنف',
        sheetName: 'حركة الصنف',
        activeFiltersSummary: const {'المخزن': 'الكل'},
        visibleColumns: state.visibleColumns,
        result: res,
      );
      expect(_hasZipHeader(xlsx), isTrue);
      final decoded = Excel.decodeBytes(xlsx);
      expect(decoded.tables, isNotEmpty);

      final pdf = await WatadReportPdfExporter.buildPdfBytes<StockMovementEntry>(
        reportTitle: 'كارت حركة الصنف',
        activeFiltersSummary: const {'المخزن': 'الكل'},
        visibleColumns: state.visibleColumns,
        result: res,
      );
      expect(_hasPdfHeader(pdf), isTrue);
    });
  });

  group('Part B: Widget, Responsive & Cross-Module Navigation Tests', () {
    testWidgets(
        'ItemMovementCardScreen renders flush footer & zero overflow at 1280x720, 1920x1080, 720x800, supports F2 product switch and date filtering',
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
          _wrapApp(container, const ItemMovementCardScreen()),
        );
        await tester.pumpAndSettle();

        final footer = find.byKey(const Key('item_movement_card_bottom_footer'));
        expect(footer, findsOneWidget);
        expect(find.text('من تاريخ'), findsOneWidget);
        expect(find.text('إلى تاريخ'), findsOneWidget);
        expect(find.text('رصيد أول المدة'), findsOneWidget);
        expect(find.text('الرصيد النهائي'), findsOneWidget);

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
          expect(
            tester.getRect(tableFinder).height,
            greaterThanOrEqualTo(280.0),
          );
        }
        expect(tester.takeException(), isNull);
      }

      // Product switch via F2 omnibox (type itemCode of prod_2 + submit)
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prod2 = container.read(productsProvider).products[1];

      await tester.pumpWidget(
        _wrapApp(container, const ItemMovementCardScreen()),
      );
      await tester.pumpAndSettle();

      final omnibox = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'باركود، كود، أو اسم الصنف...',
      );
      expect(omnibox, findsOneWidget);
      await tester.enterText(omnibox, prod2.itemCode);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(
        container.read(itemMovementSelectedProductProvider)?.id,
        prod2.id,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ProductQuickPeekDrawer & InventoryStockReportScreen jump cleanly to ItemMovementCardScreen with target product selected',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prod = container.read(productsProvider).products[2];

      await tester.pumpWidget(
        _wrapApp(
          container,
          ProductQuickPeekDrawer(
            product: prod,
            categories: container.read(categoriesProvider),
            units: container.read(unitsProvider),
            warehouses: container.read(warehousesProvider),
            onClose: () {},
            onEditInTab: () {},
            onDuplicate: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('حركة الصنف'));
      await tester.pumpAndSettle();

      expect(container.read(selectedItemMovementProductIdProvider), prod.id);
      expect(
        container.read(workspaceProvider).activeTab?.screenId,
        'item_movement',
      );
      expect(tester.takeException(), isNull);

      // Verify InventoryStockReportScreen shows offer expiry filter cleanly with zero overflow
      await tester.pumpWidget(
        _wrapApp(container, const InventoryStockReportScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('حالة انتهاء العرض'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
