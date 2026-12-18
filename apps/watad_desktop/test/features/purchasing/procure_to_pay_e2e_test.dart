import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';
import 'package:watad_desktop/features/partners/providers/partners_provider.dart';
import 'package:watad_desktop/features/products/models/product_models.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/purchasing/models/goods_receipt_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_invoice_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/presentation/goods_receipt_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_invoice_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/providers/goods_receipts_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_invoices_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_orders_provider.dart';
import 'package:watad_desktop/features/purchasing/utils/goods_receipt_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase 4D-2: Procure-to-Pay (PO -> GRN -> PI) Zero-Double-Stock & Guards',
      () {
    test(
        'PO -> GRN -> PI updates stock once, revalues AVCO cleanly, links GRN, and creates no Auto-GRN',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Seed a deterministic product with 100 base pieces @ 10.0 averageCost
      final sup = container
          .read(partnersProvider)
          .firstWhere((p) => p.isSupplier);
      final testProd = WatadProduct(
        id: 'prod_p2p_e2e',
        itemCode: '998877',
        nameAr: 'صنف اختبار المطابقة الثلاثية',
        type: WatadProductType.standard,
        categoryId: 'cat_104',
        averageCost: 10.0,
        lastNetCost: 10.0,
        lastOrderCost: 10.0,
        standardCost: 10.0,
        units: const [
          ProductUnitConfig(
            id: 'u_base',
            unitId: 'piece',
            conversionFactor: 1,
            isBaseUnit: true,
            salePrice: 18.0,
          ),
          ProductUnitConfig(
            id: 'u_ctn',
            unitId: 'carton',
            conversionFactor: 10,
            isDefaultPurchase: true,
            salePrice: 180.0,
          ),
        ],
        warehouseStocks: const [
          ProductWarehouseStock(warehouseId: 'wh_1', currentQty: 100),
        ],
        updatedAt: DateTime(2026, 12, 3),
      );
      container.read(productsProvider.notifier).upsertProduct(testProd);

      // 1. Create PO for 10 cartons @ 120.0
      final po = container.read(purchaseOrdersProvider.notifier).createOrder(
            PurchaseOrder(
              id: '',
              sequenceNumber: 0,
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: 'wh_1',
              warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
              orderDate: DateTime(2026, 12, 3),
              status: PurchaseOrderStatus.sent,
              lines: const [
                PurchaseOrderLine(
                  lineId: 'pol_e2e_1',
                  productId: 'prod_p2p_e2e',
                  productCode: '998877',
                  productName: 'صنف اختبار المطابقة الثلاثية',
                  unitId: 'carton',
                  unitName: 'كرتونة × 10',
                  conversionFactor: 10,
                  orderedQty: 10,
                  unitCost: 120.0,
                ),
              ],
            ),
          );

      final balanceBefore = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == sup.id)
          .payableBalance;
      final monthlyBefore = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == sup.id)
          .performance
          .monthlyPurchases;

      // 2. Post GRN: 10 accepted cartons + 2 rejected cartons @ provisional 120.0
      final grnDraft = GoodsReceiptNote(
        id: '',
        sequenceNumber: 0,
        supplierId: sup.id,
        supplierCodeSnapshot: sup.code,
        supplierNameSnapshot: sup.nameAr,
        warehouseId: 'wh_1',
        warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
        receiptDate: DateTime(2026, 12, 3),
        linkedPurchaseOrderIds: [po.id],
        linkedPurchaseOrderCodes: [po.code],
        lines: const [
          GoodsReceiptLine(
            lineId: 'grnl_e2e_1',
            productId: 'prod_p2p_e2e',
            productCode: '998877',
            productName: 'صنف اختبار المطابقة الثلاثية',
            unitId: 'carton',
            unitName: 'كرتونة × 10',
            conversionFactor: 10,
            orderedQtySnapshot: 10,
            receivedQty: 10,
            rejectedQty: 2,
            rejectionReason: 'كراتين تالفة',
            provisionalUnitCost: 120.0,
            sourcePurchaseOrderId: 'po_e2e',
            sourcePurchaseOrderCode: 'PO',
            sourcePurchaseOrderLineId: 'pol_e2e_1',
          ),
        ],
      );
      final postedGrn =
          container.read(goodsReceiptsProvider.notifier).postGrn(grnDraft);

      final prodAfterGrn = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == 'prod_p2p_e2e');
      expect(prodAfterGrn.totalStock, closeTo(200.0, 0.001));
      expect(prodAfterGrn.averageCost, closeTo(11.0, 0.001));
      expect(
        container
            .read(partnersProvider)
            .firstWhere((p) => p.id == sup.id)
            .payableBalance,
        closeTo(balanceBefore, 0.001),
      );

      // 3. Pull GRN into Purchase Invoice with final net cost 140.0/carton (14.0/piece)
      final pulledLines = GoodsReceiptEngine.buildInvoiceLinesFromGrn(
        postedGrn,
        container.read(productsProvider).products,
      );
      expect(pulledLines.length, 1);
      expect(pulledLines.single.isBackedByGrn, isTrue);

      final updatedInvLines = [
        pulledLines.single.copyWith(unitNetCost: 140.0),
      ];
      final invDraft = PurchaseInvoice(
        id: '',
        sequenceNumber: 0,
        supplierInvoiceNumber: 'P2P-FINAL-140',
        supplierId: sup.id,
        supplierCodeSnapshot: sup.code,
        supplierNameSnapshot: sup.nameAr,
        warehouseId: 'wh_1',
        warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
        invoiceDate: DateTime(2026, 12, 3),
        linkedPurchaseOrderIds: [po.id],
        linkedPurchaseOrderCodes: [po.code],
        linkedGrnIds: [postedGrn.id],
        linkedGrnCodes: [postedGrn.code],
        lines: updatedInvLines,
      );

      final postRes = container
          .read(purchaseInvoicesProvider.notifier)
          .postInvoice(invDraft);
      expect(postRes.error, isNull);
      final postedInv = postRes.posted!;
      expect(postedInv.autoGrnCode, isNull);

      final prodAfterPi = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == 'prod_p2p_e2e');
      // ZERO DOUBLE-STOCK: still 200!
      expect(prodAfterPi.totalStock, closeTo(200.0, 0.001));
      // AVCO revalued cleanly: (100*10 + 100*14)/200 = 12.0
      expect(prodAfterPi.averageCost, closeTo(12.0, 0.001));
      expect(prodAfterPi.lastNetCost, closeTo(14.0, 0.001));

      final supAfter = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == sup.id);
      expect(supAfter.payableBalance, closeTo(balanceBefore + 1400.0, 0.001));
      expect(
        supAfter.performance.monthlyPurchases,
        closeTo(monthlyBefore + 1400.0, 0.001),
      );

      final grnAfter =
          container.read(goodsReceiptsProvider.notifier).byId(postedGrn.id)!;
      expect(grnAfter.status, GoodsReceiptStatus.invoiced);
      expect(grnAfter.invoicingProgress, closeTo(1.0, 0.001));
      expect(grnAfter.linkedInvoiceCodes, contains(postedInv.code));
    });

    test(
        'ReceivingPolicy.requireGrnBeforeInvoice and 3-Way Match block invalid invoices',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container
          .read(purchasingControlSettingsProvider.notifier)
          .setReceivingPolicy(ReceivingPolicy.requireGrnBeforeInvoice);

      final sup = container
          .read(partnersProvider)
          .firstWhere((p) => p.isSupplier);
      final prod = container.read(productsProvider).products.first;

      // 1. Unlinked invoice blocked when requireGrnBeforeInvoice is ON
      final unlinkedRes =
          container.read(purchaseInvoicesProvider.notifier).postInvoice(
                PurchaseInvoice(
                  id: '',
                  sequenceNumber: 0,
                  supplierInvoiceNumber: 'UNLINKED-BLOCK-1',
                  supplierId: sup.id,
                  supplierCodeSnapshot: sup.code,
                  supplierNameSnapshot: sup.nameAr,
                  warehouseId: 'wh_1',
                  warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
                  invoiceDate: DateTime.now(),
                  lines: [
                    PurchaseInvoiceLine(
                      lineId: 'pil_ub_1',
                      productId: prod.id,
                      productCode: prod.itemCode,
                      productName: prod.nameAr,
                      unitId: prod.baseUnit.unitId,
                      unitName: 'قطعة',
                      conversionFactor: 1,
                      receivedQty: 5,
                      unitNetCost: 30,
                    ),
                  ],
                ),
              );
      expect(unlinkedRes.error, isNotNull);
      expect(unlinkedRes.error, contains('السياسة الرقابية'));

      // 2. Over-invoicing (12 cartons vs 10 received in GRN) blocked by 3-Way Match
      final grn = container.read(goodsReceiptsProvider.notifier).postGrn(
            GoodsReceiptNote(
              id: '',
              sequenceNumber: 0,
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: 'wh_1',
              warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
              receiptDate: DateTime.now(),
              lines: [
                GoodsReceiptLine(
                  lineId: 'grnl_guard_1',
                  productId: prod.id,
                  productCode: prod.itemCode,
                  productName: prod.nameAr,
                  unitId: prod.baseUnit.unitId,
                  unitName: 'قطعة',
                  conversionFactor: 1,
                  receivedQty: 10,
                  provisionalUnitCost: 30,
                ),
              ],
            ),
          );

      final pulled = GoodsReceiptEngine.buildInvoiceLinesFromGrn(
        grn,
        container.read(productsProvider).products,
      );
      final overRes =
          container.read(purchaseInvoicesProvider.notifier).postInvoice(
                PurchaseInvoice(
                  id: '',
                  sequenceNumber: 0,
                  supplierInvoiceNumber: 'OVER-GRN-BLOCK-2',
                  supplierId: sup.id,
                  supplierCodeSnapshot: sup.code,
                  supplierNameSnapshot: sup.nameAr,
                  warehouseId: 'wh_1',
                  warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
                  invoiceDate: DateTime.now(),
                  linkedGrnIds: [grn.id],
                  linkedGrnCodes: [grn.code],
                  lines: [pulled.single.copyWith(receivedQty: 12)],
                ),
              );
      expect(overRes.error, isNotNull);
      expect(overRes.error, contains('فشل المطابقة الثلاثية'));
    });
  });

  group('Phase 4D-2: Widget & Layout Tests', () {
    for (final size in const [Size(1280, 720), Size(1920, 1080)]) {
      testWidgets(
        'GoodsReceiptEditorScreen keeps footer flush with zero void/overflow at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: WatadThemeBuilder.build(
                  const ThemeSettings(
                    mode: WatadThemeMode.enterpriseDark,
                    density: WatadDensity.compact,
                  ),
                ),
                home: const Scaffold(body: GoodsReceiptEditorScreen()),
              ),
            ),
          );
          await tester.pump();

          expect(tester.takeException(), isNull);
          final footerText = find.textContaining('إجمالي القيمة التقديرية');
          expect(footerText, findsOneWidget);

          final footerContainer = find.ancestor(
            of: footerText,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Container &&
                  w.constraints?.minWidth == double.infinity,
            ),
          );
          final footerRect = tester.getRect(footerContainer.first);
          expect(
            (size.height - footerRect.bottom).abs(),
            lessThanOrEqualTo(2.0),
          );
          expect(
            (size.width - footerRect.width).abs(),
            lessThanOrEqualTo(2.0),
          );
        },
      );
    }

    testWidgets(
        'GoodsReceiptEditorScreen Blind Receiving Mode hides provisional cost columns and totals',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final openPo = container
          .read(purchaseOrdersProvider)
          .orders
          .firstWhere((o) => o.isOpen && o.lines.isNotEmpty);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: WatadThemeBuilder.build(
              const ThemeSettings(
                mode: WatadThemeMode.enterpriseLight,
                density: WatadDensity.compact,
              ),
            ),
            home: Scaffold(
              body: GoodsReceiptEditorScreen(
                sourcePurchaseOrderId: openPo.id,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('التكلفة التقديرية'), findsOneWidget);
      expect(find.textContaining('إجمالي القيمة التقديرية'), findsOneWidget);

      await tester.tap(find.text('وضع أمين المخزن (إخفاء الأسعار)'));
      await tester.pump();

      expect(find.text('التكلفة التقديرية'), findsNothing);
      expect(find.textContaining('إجمالي القيمة التقديرية'), findsNothing);
      expect(find.text('الأسعار مخفية — استلام مخزني أعمى'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'PurchaseInvoiceEditorScreen with sourceGrnId pre-populates GRN lines, chip, and 3-Way Match badge',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final grn = container
          .read(goodsReceiptsProvider)
          .firstWhere((g) => g.id == 'grn_6');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: WatadThemeBuilder.build(
              const ThemeSettings(
                mode: WatadThemeMode.enterpriseLight,
                density: WatadDensity.compact,
              ),
            ),
            home: Scaffold(
              body: PurchaseInvoiceEditorScreen(sourceGrnId: grn.id),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('محوّل من سند التوريد ${grn.code}'), findsOneWidget);
      expect(find.text('مطابقة ثلاثية ✓'), findsOneWidget);
      expect(
        find.text('مربوط بسند توريد (لن يُكرر رصيد المخزن)'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
