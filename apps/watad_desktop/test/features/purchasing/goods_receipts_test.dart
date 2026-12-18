import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';
import 'package:watad_desktop/features/audit/models/audit_models.dart';
import 'package:watad_desktop/features/audit/providers/audit_log_provider.dart';
import 'package:watad_desktop/features/partners/providers/partners_provider.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/purchasing/models/goods_receipt_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_invoice_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/presentation/goods_receipts_screen.dart';
import 'package:watad_desktop/features/purchasing/providers/goods_receipts_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_invoices_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_orders_provider.dart';
import 'package:watad_desktop/features/purchasing/utils/goods_receipt_engine.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('GoodsReceiptEngine: 3-Way Matching & AVCO Revaluation', () {
    final now = DateTime(2026, 12, 3);
    const settings = PurchasingControlSettings(
      priceVarianceTolerancePercent: 3.0,
      blockOverInvoicingBeyondGrn: true,
    );

    final po = PurchaseOrder(
      id: 'po_m1',
      sequenceNumber: 1,
      supplierId: 's1',
      supplierCodeSnapshot: '1001',
      supplierNameSnapshot: 'مورد',
      warehouseId: 'wh_1',
      warehouseNameSnapshot: 'مخزن',
      orderDate: now,
      lines: const [
        PurchaseOrderLine(
          lineId: 'pol_1',
          productId: 'p1',
          productCode: '10001',
          productName: 'لبن جهينة 1 لتر',
          unitId: 'u1',
          unitName: 'كرتونة',
          conversionFactor: 12,
          orderedQty: 20,
          unitCost: 100,
        ),
      ],
    );

    final grn = GoodsReceiptNote(
      id: 'grn_m1',
      sequenceNumber: 1,
      supplierId: 's1',
      supplierCodeSnapshot: '1001',
      supplierNameSnapshot: 'مورد',
      warehouseId: 'wh_1',
      warehouseNameSnapshot: 'مخزن',
      receiptDate: now,
      status: GoodsReceiptStatus.posted,
      lines: const [
        GoodsReceiptLine(
          lineId: 'grnl_1',
          productId: 'p1',
          productCode: '10001',
          productName: 'لبن جهينة 1 لتر',
          unitId: 'u1',
          unitName: 'كرتونة',
          conversionFactor: 12,
          orderedQtySnapshot: 20,
          receivedQty: 15,
          provisionalUnitCost: 100,
        ),
      ],
    );

    PurchaseInvoice makeInv({required double qty, required double cost}) =>
        PurchaseInvoice(
          id: 'pi_m1',
          sequenceNumber: 1,
          supplierId: 's1',
          supplierCodeSnapshot: '1001',
          supplierNameSnapshot: 'مورد',
          warehouseId: 'wh_1',
          warehouseNameSnapshot: 'مخزن',
          invoiceDate: now,
          lines: [
            PurchaseInvoiceLine(
              lineId: 'pil_1',
              productId: 'p1',
              productCode: '10001',
              productName: 'لبن جهينة 1 لتر',
              unitId: 'u1',
              unitName: 'كرتونة',
              conversionFactor: 12,
              receivedQty: qty,
              unitNetCost: cost,
            ),
          ],
        );

    test('returns matched when qty <= GRN and price within 3% tolerance', () {
      final report = GoodsReceiptEngine.evaluateThreeWayMatch(
        invoice: makeInv(qty: 15, cost: 102.5), // +2.5%
        linkedGrns: [grn],
        linkedPos: [po],
        settings: settings,
      );
      expect(report.overallSeverity, ThreeWayMatchSeverity.matched);
      expect(report.issues, isEmpty);
      expect(report.isBlocked, isFalse);
    });

    test('returns warning when price exceeds PO/GRN cost by > 3%', () {
      final report = GoodsReceiptEngine.evaluateThreeWayMatch(
        invoice: makeInv(qty: 15, cost: 108), // +8%
        linkedGrns: [grn],
        linkedPos: [po],
        settings: settings,
      );
      expect(report.overallSeverity, ThreeWayMatchSeverity.warning);
      expect(report.hasWarnings, isTrue);
      expect(report.isBlocked, isFalse);
    });

    test('returns blocked when invoice qty exceeds GRN physically received qty', () {
      final report = GoodsReceiptEngine.evaluateThreeWayMatch(
        invoice: makeInv(qty: 18, cost: 100), // > 15
        linkedGrns: [grn],
        linkedPos: [po],
        settings: settings,
      );
      expect(report.overallSeverity, ThreeWayMatchSeverity.blocked);
      expect(report.isBlocked, isTrue);
    });

    test('computeCostRevaluationAdjustment handles full stock & partial already-sold split',
        () {
      // Case 1: All 100 pieces still on hand; delta = 1200 - 1000 = +200 -> +2.00/pc
      final full = GoodsReceiptEngine.computeCostRevaluationAdjustment(
        currentStockBase: 100,
        currentAverageCost: 10,
        receivedBasePieces: 100,
        provisionalTotalCost: 1000,
        finalInvoiceTotalCost: 1200,
      );
      expect(full.newAverageCost, closeTo(12.0, 0.001));
      expect(full.cogsVarianceForAlreadySoldPieces, closeTo(0.0, 0.001));

      // Case 2: Received 100 pieces, 40 sold already (60 left on hand); delta = +200
      // 60% (+120) goes to inventory (+2/pc -> 12.0), 40% (+80) goes to COGS variance
      final partial = GoodsReceiptEngine.computeCostRevaluationAdjustment(
        currentStockBase: 60,
        currentAverageCost: 10,
        receivedBasePieces: 100,
        provisionalTotalCost: 1000,
        finalInvoiceTotalCost: 1200,
      );
      expect(partial.newAverageCost, closeTo(12.0, 0.001));
      expect(partial.cogsVarianceForAlreadySoldPieces, closeTo(80.0, 0.001));
    });
  });

  group('GoodsReceiptsNotifier & Cross-Module Integration', () {
    test('postGrn adds accepted+bonus (excluding rejected), syncs PO, preserves supplier balance, and logs Audit',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sup = container
          .read(partnersProvider)
          .firstWhere((p) => p.isSupplier);
      final openPo = container
          .read(purchaseOrdersProvider)
          .orders
          .firstWhere((o) => o.isOpen && o.lines.isNotEmpty);
      final poLine = openPo.lines.first;
      final prodBefore = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == poLine.productId);

      final stockBefore = prodBefore.totalStock;
      final balanceBefore = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == sup.id)
          .payableBalance;

      final grnDraft = GoodsReceiptNote(
        id: '',
        sequenceNumber: 0,
        supplierId: sup.id,
        supplierCodeSnapshot: sup.code,
        supplierNameSnapshot: sup.nameAr,
        warehouseId: openPo.warehouseId,
        warehouseNameSnapshot: openPo.warehouseNameSnapshot,
        receiptDate: DateTime.now(),
        deliveryNoteNumber: 'DN-TEST-01',
        linkedPurchaseOrderIds: [openPo.id],
        linkedPurchaseOrderCodes: [openPo.code],
        lines: [
          GoodsReceiptLine(
            lineId: 'grnl_t1',
            productId: prodBefore.id,
            productCode: prodBefore.itemCode,
            productName: prodBefore.nameAr,
            unitId: poLine.unitId,
            unitName: poLine.unitName,
            conversionFactor: poLine.conversionFactor,
            orderedQtySnapshot: poLine.orderedQty,
            receivedQty: 5,
            bonusQty: 1,
            rejectedQty: 4, // MUST be excluded from stock!
            rejectionReason: 'تالف',
            provisionalUnitCost: 50,
            sourcePurchaseOrderId: openPo.id,
            sourcePurchaseOrderCode: openPo.code,
            sourcePurchaseOrderLineId: poLine.lineId,
          ),
        ],
      );

      final posted =
          container.read(goodsReceiptsProvider.notifier).postGrn(grnDraft);
      expect(posted.status, GoodsReceiptStatus.posted);
      expect(posted.code.startsWith('GRN'), isTrue);

      final prodAfter = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == prodBefore.id);
      // Accepted = 5 paid + 1 bonus = 6 units (4 rejected excluded)
      final expectedAddedPieces = 6 * poLine.conversionFactor;
      expect(
        prodAfter.totalStock,
        closeTo(stockBefore + expectedAddedPieces, 0.001),
      );

      // Supplier financial balance MUST NOT change on GRN
      final balanceAfter = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == sup.id)
          .payableBalance;
      expect(balanceAfter, closeTo(balanceBefore, 0.001));

      // PO received qty updated
      final poAfter = container.read(purchaseOrdersProvider).byId(openPo.id)!;
      expect(
        poAfter.lines.first.receivedQty,
        closeTo(poLine.receivedQty + 5, 0.001),
      );

      // Audit event logged
      final events = container.read(auditLogProvider);
      expect(
        events.any(
          (e) =>
              e.module == AuditModule.inventory &&
              e.entityType == 'goods_receipt' &&
              e.entityId == posted.id,
        ),
        isTrue,
      );
    });

    test('PurchaseInvoicesNotifier.postInvoice registers autoFromInvoice GRN automatically',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sup = container
          .read(partnersProvider)
          .firstWhere((p) => p.isSupplier);
      final prod = container.read(productsProvider).products.first;

      final res = container.read(purchaseInvoicesProvider.notifier).postInvoice(
            PurchaseInvoice(
              id: '',
              sequenceNumber: 0,
              supplierInvoiceNumber: 'AUTO-GRN-TEST-99',
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: 'wh_1',
              warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
              invoiceDate: DateTime.now(),
              lines: [
                PurchaseInvoiceLine(
                  lineId: 'pil_auto_1',
                  productId: prod.id,
                  productCode: prod.itemCode,
                  productName: prod.nameAr,
                  unitId: prod.baseUnit.unitId,
                  unitName: 'قطعة',
                  conversionFactor: 1,
                  receivedQty: 6,
                  unitNetCost: 40,
                ),
              ],
            ),
          );
      expect(res.error, isNull);
      final postedInv = res.posted!;
      expect(postedInv.autoGrnCode, isNotNull);

      final grns = container.read(goodsReceiptsProvider);
      expect(
        grns.any(
          (g) =>
              g.origin == GoodsReceiptOrigin.autoFromInvoice &&
              g.code == postedInv.autoGrnCode &&
              g.linkedInvoiceCodes.contains(postedInv.code),
        ),
        isTrue,
      );
    });

    test('goods_receipts is registered once under inventory in WatadNavigationRegistry',
        () {
      final matches = WatadNavigationRegistry.allScreens
          .where((s) => s.id == 'goods_receipts')
          .toList();
      expect(matches.length, 1);
      expect(matches.single.domainId, 'inventory');
    });
  });

  group('GoodsReceiptsScreen Widget at 1280x720', () {
    testWidgets(
        'renders with zero overflow and Blind Receiving Mode hides GRNI column & monetary KPI',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: WatadThemeBuilder.build(
              const ThemeSettings(
                mode: WatadThemeMode.enterpriseLight,
                density: WatadDensity.compact,
              ),
            ),
            home: const Scaffold(body: GoodsReceiptsScreen()),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('سندات التوريد المخزني (الاستلام)'), findsOneWidget);
      expect(find.text('القيمة التقديرية (GRNI)'), findsOneWidget);
      expect(find.text('الأسعار مخفية (وضع أمين المخزن)'), findsNothing);
      expect(tester.takeException(), isNull);

      // Toggle Blind Receiving Mode ON
      await tester.tap(find.text('وضع أمين المخزن (إخفاء الأسعار)'));
      await tester.pump();

      expect(find.text('القيمة التقديرية (GRNI)'), findsNothing);
      expect(find.text('الأسعار مخفية (وضع أمين المخزن)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
