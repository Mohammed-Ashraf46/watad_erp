import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_desktop/features/auth/state/auth_controller.dart';
import 'package:watad_desktop/features/products/models/product_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_orders_provider.dart';
import 'package:watad_desktop/features/purchasing/utils/purchase_order_line_factory.dart';
import 'package:watad_desktop/main.dart';
import 'package:watad_desktop/src/workspace/workspace_notifier.dart';

WatadProduct _sampleProduct({
  String id = 'p_test',
  String itemCode = '10099',
  String nameAr = 'شيبسي عائلي',
  String supplierName = 'شيبسي مصر',
  double currentQty = 10,
  double minStock = 24,
  double criticalStock = 12,
  double maxStock = 72,
  double salePrice = 12,
}) {
  return WatadProduct(
    id: id,
    itemCode: itemCode,
    nameAr: nameAr,
    type: WatadProductType.standard,
    categoryId: 'cat_1',
    averageCost: 8.0,
    lastNetCost: 8.5,
    lastOrderCost: 9.0,
    standardCost: 8.0,
    vatPercent: 14,
    units: [
      ProductUnitConfig(
        id: 'pu_piece',
        unitId: 'u_piece',
        conversionFactor: 1,
        isBaseUnit: true,
        isDefaultSale: true,
        salePrice: salePrice,
        barcodes: const [
          ProductBarcodeEntry(barcode: '6221001001', isPrimary: true),
          ProductBarcodeEntry(
            barcode: '6221001002',
            variantLabel: 'طماطم',
          ),
        ],
      ),
      const ProductUnitConfig(
        id: 'pu_carton',
        unitId: 'u_carton',
        conversionFactor: 24,
        isDefaultPurchase: true,
        salePrice: 280,
        barcodes: [
          ProductBarcodeEntry(barcode: '6221001024', isPrimary: true),
        ],
      ),
    ],
    warehouseStocks: [
      ProductWarehouseStock(
        warehouseId: 'wh_2',
        currentQty: currentQty,
        minStock: minStock,
        criticalStock: criticalStock,
        maxStock: maxStock,
      ),
    ],
    suppliers: [
      ProductSupplierLink(
        supplierName: supplierName,
        supplierItemCode: 'SUP-01',
        lastCostFromSupplier: 9.0,
        isPrimary: true,
      ),
    ],
    updatedAt: DateTime(2026, 11, 1),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  test(
    'Phase 4A-3: Nullable expectedDeliveryDate, profit margin with bonus & unified HeaderDiscountType',
    () {
      final now = DateTime.now();
      final openNoDate = PurchaseOrder(
        id: 'po_nodate',
        sequenceNumber: 1,
        supplierId: 'sup_1',
        supplierCodeSnapshot: 'SUP-1',
        supplierNameSnapshot: 'مورد',
        warehouseId: 'wh_2',
        warehouseNameSnapshot: 'مخزن',
        orderDate: now.subtract(const Duration(days: 10)),
        expectedDeliveryDate: null,
        status: PurchaseOrderStatus.sent,
      );
      expect(openNoDate.isOverdue, isFalse);
      expect(openNoDate.overdueDays, 0);

      final openPastDate = openNoDate.copyWith(
        expectedDeliveryDate: now.subtract(const Duration(days: 3)),
      );
      expect(openPastDate.isOverdue, isTrue);
      expect(openPastDate.overdueDays, 3);

      // Profit math with bonus lowering effectivePieceNetCost
      const lineNoBonus = PurchaseOrderLine(
        lineId: 'l1',
        productId: 'p1',
        productCode: '100',
        productName: 'صنف',
        unitId: 'u1',
        unitName: 'قطعة',
        conversionFactor: 1,
        orderedQty: 10,
        bonusQty: 0,
        unitCost: 10,
        sellingPrice: 12,
      );
      expect(lineNoBonus.effectivePieceNetCost, 10.0);
      expect(lineNoBonus.pieceProfit, 2.0);
      expect(lineNoBonus.profitMarginPercent, closeTo(16.6667, 0.01));
      expect(lineNoBonus.isSellingBelowCost, isFalse);

      // Adding 10 bonus pieces halves effective piece cost to 5.0 -> margin rises
      final lineWithBonus = lineNoBonus.copyWith(bonusQty: 10);
      expect(lineWithBonus.effectivePieceNetCost, 5.0);
      expect(lineWithBonus.pieceProfit, 7.0);
      expect(lineWithBonus.profitMarginPercent, closeTo(58.3333, 0.01));

      // Selling below cost flag
      final lossLine = lineNoBonus.copyWith(sellingPrice: 9.0);
      expect(lossLine.isSellingBelowCost, isTrue);

      // Unified HeaderDiscountType (percent vs fixed + clamping)
      final poPct = PurchaseOrder(
        id: 'po_d1',
        sequenceNumber: 2,
        supplierId: 'sup_1',
        supplierCodeSnapshot: 'S1',
        supplierNameSnapshot: 'مورد',
        warehouseId: 'wh_2',
        warehouseNameSnapshot: 'مخزن',
        orderDate: now,
        headerDiscountType: HeaderDiscountType.percent,
        headerDiscountValue: 150, // clamped to 100%
        lines: const [lineNoBonus], // 100.0 net
      );
      expect(poPct.headerDiscountAmount, 100.0);
      expect(poPct.netTotal, 0.0);

      final poFixed = poPct.copyWith(
        headerDiscountType: HeaderDiscountType.fixed,
        headerDiscountValue: 25,
      );
      expect(poFixed.headerDiscountAmount, 25.0);
      expect(poFixed.netTotal, 75.0);
    },
  );

  test(
    'Phase 4A-3: ProductFastIndex O(1) lookup & searchByName capped at 8',
    () {
      final base = _sampleProduct();
      final catalog = <WatadProduct>[
        base,
        for (var i = 1; i <= 15; i++)
          _sampleProduct(
            id: 'p_extra_$i',
            itemCode: '${20000 + i}',
            nameAr: 'لبن جهينة $i',
          ),
      ];

      final index = ProductFastIndex.fromProducts(catalog);

      // O(1) numeric code
      expect(index.lookupExact('10099')?.product.id, base.id);
      // O(1) primary barcode
      expect(index.lookupExact('6221001001')?.matchedUnit?.unitId, 'u_piece');
      // O(1) UOM barcode
      expect(index.lookupExact('6221001024')?.matchedUnit?.unitId, 'u_carton');
      // O(1) multi-flavor alias barcode
      final flavor = index.lookupExact('6221001002');
      expect(flavor?.matchedFlavorLabel, 'طماطم');

      // searchByName ignores <2 chars or pure numeric, and caps at 8 items
      expect(index.searchByName('ل'), isEmpty);
      expect(index.searchByName('20001'), isEmpty);
      final nameResults = index.searchByName('لبن');
      expect(nameResults.length, 8);
    },
  );

  test(
    'Phase 4A-2: PurchaseOrderLineFactory barcode/flavor resolution, default UOM & UOM rescaling',
    () {
      final prod = _sampleProduct();
      final products = [prod];

      final primaryMatch =
          PurchaseOrderLineFactory.resolveQueryMatch('6221001001', products);
      expect(primaryMatch, isNotNull);
      expect(primaryMatch!.matchedUnit?.unitId, 'u_piece');

      final line = PurchaseOrderLineFactory.createLineFromProduct(prod);
      expect(line.unitId, 'u_carton');
      expect(line.conversionFactor, 24);
      expect(line.unitCost, 216.0);
      expect(line.lastNetCostSnapshot, 204.0);
      expect(line.sellingPrice, 12.0);
      expect(line.catalogSellingPriceSnapshot, 12.0);

      final pieceUnit = prod.units.firstWhere((u) => u.unitId == 'u_piece');
      final rescaled = PurchaseOrderLineFactory.recalculateForUomChange(
        line.copyWith(orderedQty: 3, bonusQty: 1),
        prod,
        pieceUnit,
      );
      expect(rescaled.unitId, 'u_piece');
      expect(rescaled.conversionFactor, 1);
      expect(rescaled.unitCost, 9.0);
      expect(rescaled.lastNetCostSnapshot, 8.5);
    },
  );

  test(
    'Phase 4A-2: PurchaseOrderShortageCalculator filters by supplier, excludes existing & ceils cartons',
    () {
      final criticalProd = _sampleProduct(
        id: 'p_crit',
        itemCode: '101',
        nameAr: 'صنف حرج',
        supplierName: 'شيبسي مصر',
        currentQty: 10,
        minStock: 24,
        criticalStock: 12,
        maxStock: 72,
      );
      final suggestions =
          PurchaseOrderShortageCalculator.calculateSupplierShortages(
        supplierId: 'sup_1',
        supplierName: 'شيبسي مصر',
        warehouseId: 'wh_2',
        allProducts: [criticalProd],
        existingProductIdsInOrder: const {},
      );
      expect(suggestions.length, 1);
      expect(suggestions.first.suggestedOrderUnits, 3);
    },
  );

  testWidgets(
    'Phase 4A-3: PurchaseOrderEditorScreen F1/F2 shortcuts, Undo/Redo without SnackBar overlap & unified discount',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ProviderScope(child: WatadDesktopApp()));
      await tester.pump();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(WatadDesktopApp)),
      );
      container
          .read(authControllerProvider.notifier)
          .loginWithCredentials('admin', '1234');
      await tester.pump();

      final expectedCode =
          container.read(purchaseOrdersProvider.notifier).peekNextCode();
      container.read(workspaceProvider.notifier).openPurchaseOrderEditorTab();
      await tester.pump();

      expect(find.text(expectedCode), findsOneWidget);

      // F1 focuses Supplier field, F2 focuses Direct Item Entry field
      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await tester.pump();
      final supplierFieldFinder = find.widgetWithText(
        TextField,
        'اسم المورد أو الكود...',
      );
      final supplierTf = tester.widget<TextField>(supplierFieldFinder);
      expect(supplierTf.focusNode?.hasFocus, isTrue);

      await tester.tap(find.textContaining('شيبسي').last);
      await tester.pump();

      // Collapse metadata header so spreadsheet grid has generous height at 1280x720
      await tester.tap(find.text('إخفاء بيانات الأمر'));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pump();
      final omniboxFinder = find.widgetWithText(
        TextField,
        'باركود أو كود الصنف...',
      );
      final omniboxTf = tester.widget<TextField>(omniboxFinder);
      expect(omniboxTf.focusNode?.hasFocus, isTrue);

      // Add line via F2 numeric code
      await tester.enterText(omniboxFinder, '10001');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.tap(find.text('إضافة'));
      await tester.pump();
      expect(find.text('البنود: 1'), findsOneWidget);

      // Delete line -> top floating toast appears, zero SnackBar covering bottom bar
      final deleteBtn = find.byIcon(Icons.delete_outline);
      await tester.ensureVisible(deleteBtn);
      await tester.tap(deleteBtn);
      await tester.pump();
      expect(find.text('البنود: 0'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining('الإجمالي الصافي:'), findsOneWidget);

      // Undo restores the deleted line; Redo deletes it again; Undo restores
      await tester.tap(find.byIcon(Icons.undo));
      await tester.pump();
      expect(find.text('البنود: 1'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.redo));
      await tester.pump();
      expect(find.text('البنود: 0'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.undo));
      await tester.pump();
      expect(find.text('البنود: 1'), findsOneWidget);

      // Switch unified discount between % and ج.م and save draft
      await tester.tap(find.text('ج.م').last);
      await tester.pump();

      await tester.tap(find.text('حفظ كمسودة'));
      await tester.pump();

      final orders = container.read(purchaseOrdersProvider).orders;
      final saved = orders.firstWhere((o) => o.code == expectedCode);
      expect(saved.lines.length, 1);
      expect(saved.expectedDeliveryDate, isNull);
      expect(saved.headerDiscountType, HeaderDiscountType.fixed);
    },
  );

  testWidgets(
    'Regression: PurchaseOrderEditorScreen bottom footer stays pinned flush & full-width at 1280x720 and 1920x1080 with 0 lines',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ProviderScope(child: WatadDesktopApp()));
      await tester.pump();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(WatadDesktopApp)),
      );
      container
          .read(authControllerProvider.notifier)
          .loginWithCredentials('admin', '1234');
      await tester.pump();

      container.read(workspaceProvider.notifier).openPurchaseOrderEditorTab();
      await tester.pump();

      final footerFinder = find.byKey(
        const Key('po_editor_bottom_summary_footer'),
      );
      expect(footerFinder, findsOneWidget);

      final rect1280 = tester.getRect(footerFinder);
      expect((720.0 - rect1280.bottom).abs(), lessThanOrEqualTo(2.0));
      expect((1280.0 - rect1280.width).abs(), lessThanOrEqualTo(2.0));

      // Verify at 1920x1080 as well
      await tester.binding.setSurfaceSize(const Size(1920, 1080));
      await tester.pump();

      final rect1920 = tester.getRect(footerFinder);
      expect((1080.0 - rect1920.bottom).abs(), lessThanOrEqualTo(2.0));
      expect((1920.0 - rect1920.width).abs(), lessThanOrEqualTo(2.0));
    },
  );
}
