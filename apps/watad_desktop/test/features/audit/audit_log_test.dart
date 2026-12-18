import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';
import 'package:watad_desktop/features/audit/models/audit_models.dart';
import 'package:watad_desktop/features/audit/presentation/audit_log_screen.dart';
import 'package:watad_desktop/features/audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import 'package:watad_desktop/features/audit/providers/audit_log_provider.dart';
import 'package:watad_desktop/features/audit/utils/audit_diff_engine.dart';
import 'package:watad_desktop/features/auth/state/auth_controller.dart';
import 'package:watad_desktop/features/partners/models/partner_models.dart';
import 'package:watad_desktop/features/partners/providers/partners_provider.dart';
import 'package:watad_desktop/features/products/models/product_models.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_orders_provider.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('AuditDiffEngine', () {
    test('diffProduct detects price, cost, and POS control diffs accurately', () {
      final now = DateTime(2026, 12, 2, 10, 0);
      final before = WatadProduct(
        id: 'p_1',
        itemCode: '10001',
        nameAr: 'لبن جهينة 1 لتر',
        type: WatadProductType.standard,
        categoryId: 'cat_104',
        averageCost: 35.0,
        lastNetCost: 36.0,
        lastOrderCost: 36.0,
        standardCost: 35.0,
        units: const [
          ProductUnitConfig(
            id: 'u_1',
            unitId: 'piece',
            conversionFactor: 1,
            isBaseUnit: true,
            salePrice: 42.0,
          ),
        ],
        updatedAt: now,
      );
      final after = before.copyWith(
        lastNetCost: 38.0,
        posControls: const ProductPosControls(allowBelowCost: true),
        units: const [
          ProductUnitConfig(
            id: 'u_1',
            unitId: 'piece',
            conversionFactor: 1,
            isBaseUnit: true,
            salePrice: 45.0,
          ),
        ],
      );

      final diffs = AuditDiffEngine.diffProduct(before, after);
      expect(diffs.length, 3);
      expect(diffs.any((d) => d.fieldKey == 'salePrice' && d.isSensitive), isTrue);
      expect(diffs.any((d) => d.fieldKey == 'lastNetCost'), isTrue);
      expect(
        diffs.any(
          (d) =>
              d.fieldKey == 'allowBelowCost' &&
              d.oldValue == 'لا' &&
              d.newValue == 'نعم',
        ),
        isTrue,
      );
    });

    test('diffPartner detects creditLimit and paymentDays diffs', () {
      final now = DateTime(2026, 12, 2, 10, 0);
      final before = WatadPartner(
        id: 'prt_1',
        code: '1001',
        role: PartnerRole.customer,
        nameAr: 'سوبر ماركت النور',
        allowCredit: true,
        creditLimit: 10000,
        paymentDays: 15,
        updatedAt: now,
      );
      final after = before.copyWith(creditLimit: 25000, paymentDays: 30);

      final diffs = AuditDiffEngine.diffPartner(before, after);
      expect(diffs.length, 2);
      expect(diffs.first.fieldKey, 'paymentDays');
      expect(diffs.last.fieldKey, 'creditLimit');
      expect(diffs.last.isSensitive, isTrue);
    });

    test('diffPurchaseOrder detects status and header discount changes', () {
      final now = DateTime(2026, 12, 2, 10, 0);
      final before = PurchaseOrder(
        id: 'po_1',
        sequenceNumber: 1,
        supplierId: 's_1',
        supplierCodeSnapshot: '1001',
        supplierNameSnapshot: 'جهينة',
        warehouseId: 'wh_1',
        warehouseNameSnapshot: 'المخزن الرئيسي',
        orderDate: now,
        status: PurchaseOrderStatus.draft,
      );
      final after = before.copyWith(status: PurchaseOrderStatus.sent);

      final diffs = AuditDiffEngine.diffPurchaseOrder(before, after);
      expect(diffs.length, 1);
      expect(diffs.single.fieldKey, 'status');
      expect(diffs.single.oldValue, 'مسودة');
      expect(diffs.single.newValue, 'مرسل للمورد');
    });
  });

  group('AuditLogNotifier & Cross-Module Instrumentation', () {
    test('seeds realistic events and appends internal notes & filters', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initial = container.read(auditLogProvider);
      expect(initial.length, greaterThanOrEqualTo(18));

      final noteEvent = container.read(auditLogProvider.notifier).addInternalNote(
            module: AuditModule.purchasing,
            entityType: 'purchase_order',
            entityId: 'po_1',
            entityCode: 'PO000000001',
            entityTitle: 'أمر شراء PO000000001',
            noteText: 'مراجعة المندوب قبل التسليم',
          );
      expect(noteEvent, isNotNull);
      expect(noteEvent!.isInternalNote, isTrue);

      final scoped = container.read(
        entityAuditEventsProvider((entityType: 'purchase_order', entityId: 'po_1')),
      );
      expect(scoped.first.id, noteEvent.id);
      expect(
        container.read(
          entityAuditCountProvider((entityType: 'purchase_order', entityId: 'po_1')),
        ),
        scoped.length,
      );

      container
          .read(auditLogFilterProvider.notifier)
          .setSeverity(AuditSeverity.critical);
      final critical = container.read(filteredAuditEventsProvider);
      expect(critical.isNotEmpty, isTrue);
      expect(
        critical.every((e) => e.severity == AuditSeverity.critical),
        isTrue,
      );
    });

    test('instruments Products, Partners, PurchaseOrders, and AuthController', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Auth login & lock
      final loggedIn = container.read(authControllerProvider.notifier).loginWithPin('1111');
      expect(loggedIn, isTrue);
      container.read(authControllerProvider.notifier).lockSession();

      // Products price change
      final products = container.read(productsProvider).products;
      final firstProd = products.first;
      final updatedProd = firstProd.copyWith(
        units: [
          firstProd.units.first.copyWith(
            salePrice: firstProd.units.first.salePrice + 5,
          ),
          ...firstProd.units.skip(1),
        ],
      );
      container.read(productsProvider.notifier).upsertProduct(updatedProd);

      // Partners credit change
      final partners = container.read(partnersProvider);
      final firstPartner = partners.first;
      container.read(partnersProvider.notifier).upsertPartner(
            firstPartner.copyWith(creditLimit: firstPartner.creditLimit + 5000),
          );

      // PurchaseOrders status transition
      final po = container.read(purchaseOrdersProvider).orders.firstWhere(
            (o) => o.status == PurchaseOrderStatus.draft,
            orElse: () => container.read(purchaseOrdersProvider).orders.first,
          );
      container
          .read(purchaseOrdersProvider.notifier)
          .transitionStatus(po.id, PurchaseOrderStatus.cancelled, reason: 'اختبار');

      final events = container.read(auditLogProvider);
      expect(
        events.any(
          (e) =>
              e.module == AuditModule.security &&
              e.action == AuditAction.sessionLocked,
        ),
        isTrue,
      );
      expect(
        events.any(
          (e) =>
              e.module == AuditModule.products &&
              e.entityId == firstProd.id &&
              e.action == AuditAction.priceChanged,
        ),
        isTrue,
      );
      expect(
        events.any(
          (e) =>
              e.module == AuditModule.partners &&
              e.entityId == firstPartner.id &&
              e.severity == AuditSeverity.critical,
        ),
        isTrue,
      );
      expect(
        events.any(
          (e) =>
              e.module == AuditModule.purchasing &&
              e.entityId == po.id &&
              e.action == AuditAction.cancelled,
        ),
        isTrue,
      );
    });

    test('audit_log is registered once under admin in WatadNavigationRegistry', () {
      final matches = WatadNavigationRegistry.allScreens
          .where((s) => s.id == 'audit_log')
          .toList();
      expect(matches.length, 1);
      expect(matches.single.domainId, 'admin');
      expect(matches.single.titleAr, 'سجل الرقابة والمراجعة');
    });
  });

  group('Audit UI Widgets at 1280x720', () {
    testWidgets('AuditLogScreen renders KPIs, table, and opens detail drawer without overflow',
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
              child: Scaffold(body: AuditLogScreen()),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('سجل الرقابة والمراجعة الشامل'), findsOneWidget);
      expect(find.text('إجمالي الأحداث المسجلة'), findsOneWidget);
      expect(find.text('أحداث حرجة'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tap first row to open detail drawer
      await tester.tap(find.text('لبن جهينة كامل الدسم 1 لتر').first);
      await tester.pump();

      expect(find.text('تفاصيل حدث التدقيق'), findsOneWidget);
      expect(find.text('عرض سجل المستند بالكامل'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('WatadAuditTimelineDrawer posts internal note cleanly',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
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
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: WatadAuditTimelineDrawer(
                    module: AuditModule.products,
                    entityType: 'product',
                    entityId: 'prod_1',
                    entityCode: '10001',
                    entityTitle: 'لبن جهينة كامل الدسم 1 لتر',
                    onClose: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(
        find.byType(TextField),
        'ملاحظة اختبارية من واجهة التدقيق',
      );
      await tester.tap(find.text('إرسال'));
      await tester.pump();

      expect(find.text('ملاحظة اختبارية من واجهة التدقيق'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
