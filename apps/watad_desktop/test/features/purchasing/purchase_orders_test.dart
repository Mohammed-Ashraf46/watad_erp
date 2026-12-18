import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_desktop/features/auth/state/auth_controller.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_orders_provider.dart';
import 'package:watad_desktop/features/purchasing/utils/purchase_order_utils.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';
import 'package:watad_desktop/main.dart';
import 'package:watad_desktop/src/workspace/workspace_notifier.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  test('Phase 4A-1: PO code formatting & accounting math with bonus/discounts/tax', () {
    expect(PurchaseOrder.formatCode(1), 'PO000000001');
    expect(PurchaseOrder.formatCode(12), 'PO000000012');

    // 10 ordered @ 100 EGP + 2 free bonus = 12 units (each 10 pcs = 120 pcs)
    // Line discount 10% => taxable 900; tax 14% => netTotal = 1026
    // effectiveUnitCost = 1026 / 12 = 85.5
    // effectivePieceNetCost = 1026 / 120 = 8.55
    // lastNetCostSnapshot = 80 => variance = ((85.5 - 80) / 80) * 100 = +6.875%
    const line = PurchaseOrderLine(
      lineId: 'l1',
      productId: 'p1',
      productCode: '10001',
      productName: 'صنف اختبار',
      primaryBarcode: '6221001001',
      unitId: 'uom_4',
      unitName: 'كرتونة × 10',
      conversionFactor: 10,
      orderedQty: 10,
      bonusQty: 2,
      receivedQty: 5,
      receivedBonusQty: 1,
      unitCost: 100,
      lastNetCostSnapshot: 80,
      lineDiscountPercent: 10,
      taxPercent: 14,
    );

    expect(line.grossAmount, closeTo(1000.0, 0.001));
    expect(line.discountAmount, closeTo(100.0, 0.001));
    expect(line.taxableAmount, closeTo(900.0, 0.001));
    expect(line.taxAmount, closeTo(126.0, 0.001));
    expect(line.netTotal, closeTo(1026.0, 0.001));
    expect(line.totalExpectedUnits, closeTo(12.0, 0.001));
    expect(line.totalReceivedUnits, closeTo(6.0, 0.001));
    expect(line.remainingQty, closeTo(6.0, 0.001));
    expect(line.receivingProgress, closeTo(0.5, 0.001));
    expect(line.effectiveUnitCost, closeTo(85.5, 0.001));
    expect(line.effectivePieceNetCost, closeTo(8.55, 0.001));
    expect(line.costVariancePercent, closeTo(6.875, 0.001));
    expect(line.hasPriceIncrease, isTrue);

    final yesterday = DateTime.now().subtract(const Duration(days: 2));
    final po = PurchaseOrder(
      id: 'po_test',
      sequenceNumber: 1,
      supplierId: 'sup_1',
      supplierCodeSnapshot: '20001',
      supplierNameSnapshot: 'شيبسي مصر',
      warehouseId: 'wh_2',
      warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
      orderDate: yesterday.subtract(const Duration(days: 1)),
      expectedDeliveryDate: yesterday,
      status: PurchaseOrderStatus.sent,
      headerDiscountPercent: 10,
      headerDiscountFixed: 26,
      lines: const [line],
    );

    // headerDiscount = 10% of 1026 (102.6) + 26 = 128.6 => netTotal = 897.4
    expect(po.headerDiscountAmount, closeTo(128.6, 0.001));
    expect(po.netTotal, closeTo(897.4, 0.001));
    expect(po.isOverdue, isTrue);
    expect(po.overdueDays, 2);
  });

  test('Phase 4A-1: PurchaseOrderSearchMatcher & PurchaseOrderShareFormatter', () {
    final po = PurchaseOrder(
      id: 'po_1',
      sequenceNumber: 1,
      supplierId: 'sup_1',
      supplierCodeSnapshot: '20001',
      supplierNameSnapshot: 'أرما للصناعات الغذائية',
      repNameSnapshot: 'تامر إبراهيم',
      repPhoneSnapshot: '01114455600',
      warehouseId: 'wh_2',
      warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
      orderDate: DateTime(2026, 11, 20),
      expectedDeliveryDate: DateTime(2026, 11, 22),
      lines: const [
        PurchaseOrderLine(
          lineId: 'l1',
          productId: 'prod_4',
          productCode: '10004',
          productName: 'زيت كريستال ذرة 1.6 لتر',
          primaryBarcode: '6223004001',
          unitId: 'uom_4',
          unitName: 'كرتونة × 6',
          conversionFactor: 6,
          orderedQty: 10,
          bonusQty: 1,
          unitCost: 850,
        ),
      ],
    );

    // Full code, bare numeric Numpad shortcut, supplier, and deep line product/barcode
    expect(PurchaseOrderSearchMatcher.matches(po, 'PO000000001'), isTrue);
    expect(PurchaseOrderSearchMatcher.matches(po, 'po000000001'), isTrue);
    expect(PurchaseOrderSearchMatcher.matches(po, '1'), isTrue);
    expect(PurchaseOrderSearchMatcher.matches(po, '001'), isTrue);
    expect(PurchaseOrderSearchMatcher.matches(po, 'أرما'), isTrue);
    expect(PurchaseOrderSearchMatcher.matches(po, 'كريستال'), isTrue);
    expect(PurchaseOrderSearchMatcher.matches(po, '6223004001'), isTrue);
    expect(PurchaseOrderSearchMatcher.matches(po, '999'), isFalse);

    final withPrices = PurchaseOrderShareFormatter.formatForWhatsApp(
      po,
      includePrices: true,
    );
    expect(withPrices, contains('PO000000001'));
    expect(withPrices, contains('+ 1 مجاني'));
    expect(withPrices, contains('الإجمالي الصافي'));
    expect(withPrices, contains('8,500.00'));

    final qtyOnly = PurchaseOrderShareFormatter.formatForWhatsApp(
      po,
      includePrices: false,
    );
    expect(qtyOnly, contains('PO000000001'));
    expect(qtyOnly, contains('+ 1 مجاني'));
    expect(qtyOnly, isNot(contains('الإجمالي الصافي')));
    expect(qtyOnly, isNot(contains('8,500.00')));
  });

  test('Phase 4A-1: PurchaseOrdersNotifier lifecycle mutations', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(purchaseOrdersProvider.notifier);
    final initialState = container.read(purchaseOrdersProvider);
    expect(initialState.orders.length, greaterThanOrEqualTo(10));
    expect(notifier.peekNextCode(), 'PO000000012');

    // Duplicate partial order po_2 -> resets receivedQty to 0, assigns new sequence
    final dup = notifier.duplicateOrder('po_2');
    expect(dup, isNotNull);
    expect(dup!.code, 'PO000000012');
    expect(dup.status, PurchaseOrderStatus.draft);
    expect(dup.source, PurchaseOrderSource.duplicated);
    expect(dup.totalReceivedUnits, 0);

    // Transition duplicated draft -> sent -> closeShort
    notifier.transitionStatus(dup.id, PurchaseOrderStatus.sent);
    expect(
      container.read(purchaseOrdersProvider).byId(dup.id)?.status,
      PurchaseOrderStatus.sent,
    );
    notifier.closeShort(dup.id, reason: 'نفاد المخزون');
    final closed = container.read(purchaseOrdersProvider).byId(dup.id)!;
    expect(closed.status, PurchaseOrderStatus.closedShort);
    expect(closed.auditLog.last.actionLabel, 'إغلاق بعجز');

    // Delete draft po_8 succeeds, delete non-draft po_1 fails
    expect(notifier.deleteDraft('po_8'), isTrue);
    expect(container.read(purchaseOrdersProvider).byId('po_8'), isNull);
    expect(notifier.deleteDraft('po_1'), isFalse);
  });

  testWidgets(
    'Phase 4A-1: PurchaseOrdersScreen renders, opens QuickPeek & Editor tab at 1440x900 and 1280x720',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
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

      final poNav = WatadNavigationRegistry.findById('purchase_orders')!;
      container.read(workspaceProvider.notifier).openNavScreen(poNav);
      await tester.pump();

      expect(find.text('أوامر الشراء (الطلبيات)'), findsOneWidget);
      expect(find.text('PO000000011'), findsOneWidget);

      // Tap PO000000010 -> opens PurchaseOrderQuickPeekDrawer
      await tester.tap(find.text('PO000000010'));
      await tester.pump();
      expect(find.text('نسخ للواتساب'), findsOneWidget);
      expect(find.text('الملخص المالي'), findsOneWidget);

      // Close drawer, then test 1280x720 and '+ أمر شراء جديد'
      await tester.tap(find.byTooltip('إغلاق (Esc)'));
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      await tester.pump();

      await tester.tap(find.text('+ أمر شراء جديد'));
      await tester.pump();
      expect(
        container.read(workspaceProvider).activeTab?.screenId,
        'purchase_order_editor',
      );
      expect(find.text('PO000000012'), findsOneWidget);
    },
  );
}
