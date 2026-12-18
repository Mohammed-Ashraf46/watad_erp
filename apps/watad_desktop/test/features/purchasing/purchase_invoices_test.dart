import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';
import 'package:watad_desktop/features/audit/models/audit_models.dart';
import 'package:watad_desktop/features/audit/providers/audit_log_provider.dart';
import 'package:watad_desktop/features/partners/providers/partners_provider.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_invoice_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_invoices_screen.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_invoices_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_orders_provider.dart';
import 'package:watad_desktop/features/purchasing/utils/purchase_invoice_engine.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('PurchaseInvoiceEngine', () {
    test('PaperInvoiceCostBreakdown computes cascading discounts, fixed discount, and tax',
        () {
      const breakdown = PaperInvoiceCostBreakdown(
        paperGrossUnitPrice: 200,
        discount1Percent: 10, // 180
        discount2Percent: 5, // 171
        fixedDiscountPerUnit: 1, // 170
        taxPercent: 14, // 193.80
      );
      expect(breakdown.computedNetUnitCost, closeTo(193.80, 0.001));
    });

    test('computeWeightedAverageCost handles positive, zero, negative stock and bonus dilution',
        () {
      // Positive stock: (100 * 10 + 50 * 16) / 150 = 1800 / 150 = 12.0
      expect(
        PurchaseInvoiceEngine.computeWeightedAverageCost(
          currentStockBase: 100,
          currentAverageCost: 10,
          incomingBasePieces: 50,
          incomingTotalNetCost: 800,
        ),
        closeTo(12.0, 0.001),
      );

      // Zero stock: 800 / (40 paid + 10 bonus = 50 pieces) = 16.0
      expect(
        PurchaseInvoiceEngine.computeWeightedAverageCost(
          currentStockBase: 0,
          currentAverageCost: 10,
          incomingBasePieces: 50,
          incomingTotalNetCost: 800,
        ),
        closeTo(16.0, 0.001),
      );

      // Negative stock: 800 / 50 = 16.0
      expect(
        PurchaseInvoiceEngine.computeWeightedAverageCost(
          currentStockBase: -20,
          currentAverageCost: 10,
          incomingBasePieces: 50,
          incomingTotalNetCost: 800,
        ),
        closeTo(16.0, 0.001),
      );
    });

    test('computeProRataLineNetTotal allocates percent and fixed header discounts',
        () {
      final now = DateTime(2026, 12, 2);
      const line1 = PurchaseInvoiceLine(
        lineId: 'l1',
        productId: 'p1',
        productCode: '10001',
        productName: 'صنف 1',
        unitId: 'u1',
        unitName: 'قطعة',
        conversionFactor: 1,
        receivedQty: 10,
        unitNetCost: 30, // 300
      );
      const line2 = PurchaseInvoiceLine(
        lineId: 'l2',
        productId: 'p2',
        productCode: '10002',
        productName: 'صنف 2',
        unitId: 'u1',
        unitName: 'قطعة',
        conversionFactor: 1,
        receivedQty: 10,
        unitNetCost: 70, // 700
      );

      final pctInv = PurchaseInvoice(
        id: 'pi_t1',
        sequenceNumber: 1,
        supplierId: 's1',
        supplierCodeSnapshot: '1001',
        supplierNameSnapshot: 'مورد',
        warehouseId: 'wh1',
        warehouseNameSnapshot: 'مخزن',
        invoiceDate: now,
        headerDiscountType: HeaderDiscountType.percent,
        headerDiscountValue: 10, // 100 off 1000
        lines: const [line1, line2],
      );
      expect(
        PurchaseInvoiceEngine.computeProRataLineNetTotal(pctInv, line1),
        closeTo(270.0, 0.001),
      );
      expect(
        PurchaseInvoiceEngine.computeProRataLineNetTotal(pctInv, line2),
        closeTo(630.0, 0.001),
      );

      final fixedInv = pctInv.copyWith(
        headerDiscountType: HeaderDiscountType.fixed,
        headerDiscountValue: 50,
      );
      expect(
        PurchaseInvoiceEngine.computeProRataLineNetTotal(fixedInv, line1),
        closeTo(285.0, 0.001),
      );
      expect(
        PurchaseInvoiceEngine.computeProRataLineNetTotal(fixedInv, line2),
        closeTo(665.0, 0.001),
      );
    });

    test('findDuplicateSupplierInvoice blocks same supplier non-cancelled paper numbers only',
        () {
      final now = DateTime(2026, 12, 2);
      final existing = [
        PurchaseInvoice(
          id: 'pi_1',
          sequenceNumber: 1,
          supplierId: 'sup_1',
          supplierCodeSnapshot: '1001',
          supplierNameSnapshot: 'مورد 1',
          supplierInvoiceNumber: ' INV-500 ',
          warehouseId: 'wh_1',
          warehouseNameSnapshot: 'مخزن',
          invoiceDate: now,
          status: PurchaseInvoiceStatus.posted,
        ),
        PurchaseInvoice(
          id: 'pi_2',
          sequenceNumber: 2,
          supplierId: 'sup_1',
          supplierCodeSnapshot: '1001',
          supplierNameSnapshot: 'مورد 1',
          supplierInvoiceNumber: 'CAN-999',
          warehouseId: 'wh_1',
          warehouseNameSnapshot: 'مخزن',
          invoiceDate: now,
          status: PurchaseInvoiceStatus.cancelled,
        ),
      ];

      expect(
        PurchaseInvoiceEngine.findDuplicateSupplierInvoice(
          existingInvoices: existing,
          supplierId: 'sup_1',
          supplierInvoiceNumber: 'inv-500',
        )?.id,
        'pi_1',
      );
      expect(
        PurchaseInvoiceEngine.findDuplicateSupplierInvoice(
          existingInvoices: existing,
          supplierId: 'sup_2',
          supplierInvoiceNumber: 'INV-500',
        ),
        isNull,
      );
      expect(
        PurchaseInvoiceEngine.findDuplicateSupplierInvoice(
          existingInvoices: existing,
          supplierId: 'sup_1',
          supplierInvoiceNumber: 'CAN-999',
        ),
        isNull,
      );
    });

    test('buildDraftLinesFromPurchaseOrder pulls only remaining unreceived quantities',
        () {
      final now = DateTime(2026, 12, 2);
      final po = PurchaseOrder(
        id: 'po_t1',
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
            productName: 'صنف مكتمل',
            unitId: 'u1',
            unitName: 'كرتونة',
            conversionFactor: 12,
            orderedQty: 10,
            receivedQty: 10,
            unitCost: 120,
          ),
          PurchaseOrderLine(
            lineId: 'pol_2',
            productId: 'p2',
            productCode: '10002',
            productName: 'صنف متبقي',
            unitId: 'u1',
            unitName: 'كرتونة',
            conversionFactor: 10,
            orderedQty: 20,
            bonusQty: 2,
            receivedQty: 5,
            receivedBonusQty: 1,
            unitCost: 100,
          ),
        ],
      );

      final lines = PurchaseInvoiceEngine.buildDraftLinesFromPurchaseOrder(
        po,
        const [],
      );
      expect(lines.length, 1);
      expect(lines.single.productId, 'p2');
      expect(lines.single.receivedQty, 15);
      expect(lines.single.bonusQty, 1);
      expect(lines.single.sourcePurchaseOrderLineId, 'pol_2');
    });
  });

  group('PurchaseInvoicesNotifier Integration', () {
    test('postInvoice updates stock, AVCO, lastNetCost, supplier balance/target, PO, and AuditLog',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final products = container.read(productsProvider).products;
      final targetProduct = products.first;
      final suppliers = container
          .read(partnersProvider)
          .where((p) => p.isSupplier)
          .toList();
      final supplier = suppliers.first;
      final orders = container.read(purchaseOrdersProvider).orders;
      final openPo = orders.firstWhere((o) => o.isOpen && o.lines.isNotEmpty);
      final poLine = openPo.lines.first;
      final whId = openPo.warehouseId;

      final prodBefore = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == poLine.productId);
      final stockBefore = prodBefore.totalStock;
      final avgBefore = prodBefore.averageCost;
      final balanceBefore = supplier.payableBalance;
      final monthlyBefore = supplier.performance.monthlyPurchases;

      final draft = PurchaseInvoice(
        id: '',
        sequenceNumber: 0,
        supplierInvoiceNumber: 'NEW-PAPER-777',
        supplierId: supplier.id,
        supplierCodeSnapshot: supplier.code,
        supplierNameSnapshot: supplier.nameAr,
        warehouseId: whId,
        warehouseNameSnapshot: openPo.warehouseNameSnapshot,
        invoiceDate: DateTime.now(),
        paymentMethod: PurchasePaymentMethod.credit,
        linkedPurchaseOrderIds: [openPo.id],
        linkedPurchaseOrderCodes: [openPo.code],
        lines: [
          PurchaseInvoiceLine(
            lineId: 'pil_new_1',
            productId: prodBefore.id,
            productCode: prodBefore.itemCode,
            productName: prodBefore.nameAr,
            unitId: poLine.unitId,
            unitName: poLine.unitName,
            conversionFactor: poLine.conversionFactor,
            receivedQty: 10,
            bonusQty: 2,
            unitNetCost: 120,
            sellingPrice: prodBefore.effectiveSalePrice(prodBefore.baseUnit),
            catalogSellingPriceSnapshot:
                prodBefore.effectiveSalePrice(prodBefore.baseUnit),
            sourcePurchaseOrderId: openPo.id,
            sourcePurchaseOrderCode: openPo.code,
            sourcePurchaseOrderLineId: poLine.lineId,
          ),
        ],
      );

      final res =
          container.read(purchaseInvoicesProvider.notifier).postInvoice(draft);
      expect(res.error, isNull);
      final posted = res.posted!;
      expect(posted.code.startsWith('PI'), isTrue);
      expect(posted.autoGrnCode?.startsWith('GRN'), isTrue);
      expect(posted.status, PurchaseInvoiceStatus.posted);

      final prodAfter = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == prodBefore.id);
      final addedPieces = 12 * poLine.conversionFactor;
      expect(prodAfter.totalStock, closeTo(stockBefore + addedPieces, 0.001));
      final expectedAvg = PurchaseInvoiceEngine.computeWeightedAverageCost(
        currentStockBase: stockBefore,
        currentAverageCost: avgBefore,
        incomingBasePieces: addedPieces,
        incomingTotalNetCost: 1200,
      );
      expect(prodAfter.averageCost, closeTo(expectedAvg, 0.001));
      expect(prodAfter.lastNetCost, closeTo(1200 / addedPieces, 0.001));

      final supplierAfter = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == supplier.id);
      expect(supplierAfter.payableBalance, closeTo(balanceBefore + 1200, 0.001));
      expect(
        supplierAfter.performance.monthlyPurchases,
        closeTo(monthlyBefore + 1200, 0.001),
      );

      final poAfter =
          container.read(purchaseOrdersProvider).byId(openPo.id)!;
      expect(poAfter.linkedInvoiceCodes.contains(posted.code), isTrue);

      final auditEvents = container.read(auditLogProvider);
      expect(
        auditEvents.any(
          (e) =>
              e.module == AuditModule.purchasing &&
              e.entityType == 'purchase_invoice' &&
              e.entityId == posted.id,
        ),
        isTrue,
      );

      // Verify targetProduct was read cleanly
      expect(targetProduct.id.isNotEmpty, isTrue);
    });

    test('recordPayment transitions unpaid -> partiallyPaid -> paid and reduces balance',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final invoices = container.read(purchaseInvoicesProvider);
      final unpaid = invoices.firstWhere(
        (i) =>
            i.status == PurchaseInvoiceStatus.posted &&
            i.paymentStatus == PurchasePaymentStatus.unpaid,
      );
      final supBefore = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == unpaid.supplierId)
          .payableBalance;

      final half = (unpaid.remainingDue / 2).roundToDouble();
      final err1 = container
          .read(purchaseInvoicesProvider.notifier)
          .recordPayment(
            invoiceId: unpaid.id,
            amount: half,
            method: PurchasePaymentMethod.cash,
          );
      expect(err1, isNull);

      final after1 =
          container.read(purchaseInvoicesProvider.notifier).byId(unpaid.id)!;
      expect(after1.paymentStatus, PurchasePaymentStatus.partiallyPaid);

      final err2 = container
          .read(purchaseInvoicesProvider.notifier)
          .recordPayment(
            invoiceId: unpaid.id,
            amount: after1.remainingDue,
            method: PurchasePaymentMethod.bankTransfer,
          );
      expect(err2, isNull);

      final after2 =
          container.read(purchaseInvoicesProvider.notifier).byId(unpaid.id)!;
      expect(after2.paymentStatus, PurchasePaymentStatus.paid);

      final supAfter = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == unpaid.supplierId)
          .payableBalance;
      expect(
        supAfter,
        closeTo((supBefore - unpaid.remainingDue).clamp(0.0, double.infinity), 0.05),
      );
    });

    test('purchase_invoices is registered under purchases in WatadNavigationRegistry',
        () {
      final screen = WatadNavigationRegistry.findById('purchase_invoices');
      expect(screen, isNotNull);
      expect(screen!.domainId, 'purchases');
      expect(screen.titleAr, 'فواتير الشراء');
    });
  });

  group('PurchaseInvoicesScreen Widget at 1280x720', () {
    testWidgets('renders KPIs, filter bar, table and searches by paper invoice and numeric PI shortcut',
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
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(body: PurchaseInvoicesScreen()),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('فواتير الشراء'), findsOneWidget);
      expect(find.text('إجمالي المشتريات المعتمدة'), findsOneWidget);
      expect(find.text('PI000000009'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Search by supplier paper invoice number
      await tester.enterText(find.byType(TextField).first, 'INV-88412');
      await tester.pump();
      expect(find.text('PI000000001'), findsOneWidget);
      expect(find.text('PI000000002'), findsNothing);

      // Search by bare numeric PI shortcut "4"
      await tester.enterText(find.byType(TextField).first, '4');
      await tester.pump();
      expect(find.text('PI000000004'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
