import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/audit/models/audit_models.dart';
import 'package:watad_desktop/features/audit/providers/audit_log_provider.dart';
import 'package:watad_desktop/features/pos/models/pos_models.dart';
import 'package:watad_desktop/features/pos/providers/pos_provider.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/promotions/engine/promotion_pricing_engine.dart';
import 'package:watad_desktop/features/promotions/models/promotion_models.dart';
import 'package:watad_desktop/features/promotions/providers/promotions_provider.dart';
import 'package:watad_desktop/features/promotions/screens/promotion_editor_screen.dart';
import 'package:watad_desktop/features/promotions/screens/promotions_screen.dart';
import 'package:watad_desktop/src/screens/products_screen.dart';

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

PromotionItem _item({
  String id = 'i1',
  String productId = 'p1',
  double regular = 100.0,
  double cost = 80.0,
  double promo = 85.0,
  double minQty = 0.0,
  double maxQty = 0.0,
}) {
  return PromotionItem(
    id: id,
    productId: productId,
    productCode: '10001',
    productName: 'صنف اختبار',
    unitName: 'قطعة',
    regularPrice: regular,
    costPrice: cost,
    promoPrice: promo,
    minQty: minQty,
    maxQty: maxQty,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Promotion Models & Engine Unit Tests', () {
    test('PromotionCampaign.statusAt resolves all 5 lifecycle states', () {
      final now = DateTime(2026, 6, 15, 12, 0);
      final base = PromotionCampaign(
        id: 'c1',
        code: 'PRM000000001',
        name: 'حملة',
        startDate: DateTime(2026, 6, 10),
        endDate: DateTime(2026, 6, 20, 23, 59, 59),
        isDraft: false,
        isEnabled: true,
        items: const [],
        createdAt: now,
        updatedAt: now,
        createdBy: 'مدير',
      );

      expect(base.copyWith(isDraft: true).statusAt(now), PromotionStatus.draft);
      expect(base.statusAt(now), PromotionStatus.active);
      expect(
        base.copyWith(isEnabled: false).statusAt(now),
        PromotionStatus.paused,
      );
      expect(
        base.statusAt(DateTime(2026, 6, 9, 23, 0)),
        PromotionStatus.scheduled,
      );
      expect(
        base.statusAt(DateTime(2026, 6, 21, 0, 1)),
        PromotionStatus.expired,
      );
    });

    test(
      'resolveActiveOffersMap chooses lowest promoPrice then priority then updatedAt',
      () {
        final now = DateTime(2026, 6, 15, 12, 0);
        final c1 = PromotionCampaign(
          id: 'c1',
          code: 'PRM000000001',
          name: 'مجلة 1',
          startDate: DateTime(2026, 6, 1),
          endDate: DateTime(2026, 6, 30),
          priority: 10,
          items: [_item(id: 'i1', productId: 'p1', promo: 85.0)],
          createdAt: now,
          updatedAt: now.subtract(const Duration(days: 1)),
          createdBy: 'u',
        );
        final c2 = PromotionCampaign(
          id: 'c2',
          code: 'PRM000000002',
          name: 'مجلة 2 - أرخص',
          startDate: DateTime(2026, 6, 1),
          endDate: DateTime(2026, 6, 30),
          priority: 1,
          items: [_item(id: 'i2', productId: 'p1', promo: 79.0)],
          createdAt: now,
          updatedAt: now.subtract(const Duration(days: 2)),
          createdBy: 'u',
        );
        final c1Extended = c1.copyWith(endDate: DateTime(2026, 7, 15));
        final map = PromotionPricingEngine.resolveActiveOffersMap(
          [c1Extended, c2],
          now: now,
        );
        expect(map['p1']?.campaignId, 'c2');
        expect(map['p1']?.promoPrice, 79.0);
        // Lowest promoPrice wins for pricing, while farthestActiveEndDate uses
        // the latest endDate across ALL active magazines containing p1.
        expect(map['p1']?.farthestActiveEndDate, DateTime(2026, 7, 15));
        expect(map['p1']?.activeCampaignCount, 2);
        expect(map['p1']?.activeCampaignSummaries.length, 2);

        // Tie on promoPrice -> higher priority wins
        final tieHighPrio = c1.copyWith(
          id: 'c3',
          code: 'PRM000000003',
          priority: 20,
          items: [_item(id: 'i3', productId: 'p1', promo: 79.0)],
        );
        final mapTie = PromotionPricingEngine.resolveActiveOffersMap(
          [c2, tieHighPrio],
          now: now,
        );
        expect(mapTie['p1']?.campaignId, 'c3');

        // Tie on promoPrice and priority -> newer updatedAt wins
        final newer = tieHighPrio.copyWith(
          id: 'c4',
          code: 'PRM000000004',
          updatedAt: now,
        );
        final mapNewer = PromotionPricingEngine.resolveActiveOffersMap(
          [tieHighPrio, newer],
          now: now,
        );
        expect(mapNewer['p1']?.campaignId, 'c4');
      },
    );

    test(
      'evaluateCartLinePricing enforces minQty threshold and maxQty split pricing',
      () {
        final now = DateTime.now();
        final offerMin = ActiveProductOffer(
          campaignId: 'c1',
          campaignCode: 'PRM000000001',
          campaignName: 'عرض كمية',
          itemId: 'i1',
          productId: 'p1',
          promoPrice: 40.0,
          regularPrice: 50.0,
          costPrice: 35.0,
          minQty: 3.0,
          maxQty: 0.0,
          startDate: now.subtract(const Duration(days: 1)),
          endDate: now.add(const Duration(days: 5)),
          priority: 0,
          campaignUpdatedAt: now,
        );

        final evalBelowMin = PromotionPricingEngine.evaluateCartLinePricing(
          regularUnitPrice: 50.0,
          quantity: 2.0,
          offer: offerMin,
        );
        expect(evalBelowMin.isPromoApplied, isFalse);
        expect(evalBelowMin.effectiveLineTotal, 100.0);
        expect(evalBelowMin.missingQtyForPromo, 1.0);

        final evalMetMin = PromotionPricingEngine.evaluateCartLinePricing(
          regularUnitPrice: 50.0,
          quantity: 3.0,
          offer: offerMin,
        );
        expect(evalMetMin.isPromoApplied, isTrue);
        expect(evalMetMin.effectiveLineTotal, 120.0);
        expect(evalMetMin.totalSavings, 30.0);

        // Max qty split (maxQty = 2, qty = 3 -> 2*159 + 1*175 = 493)
        final offerMax = ActiveProductOffer(
          campaignId: 'c1',
          campaignCode: 'PRM000000001',
          campaignName: 'عرض سقف أقصى',
          itemId: 'i2',
          productId: 'p4',
          promoPrice: 159.0,
          regularPrice: 175.0,
          costPrice: 154.0,
          minQty: 0.0,
          maxQty: 2.0,
          startDate: now.subtract(const Duration(days: 1)),
          endDate: now.add(const Duration(days: 5)),
          priority: 0,
          campaignUpdatedAt: now,
        );

        final evalSplit = PromotionPricingEngine.evaluateCartLinePricing(
          regularUnitPrice: 175.0,
          quantity: 3.0,
          offer: offerMax,
        );
        expect(evalSplit.isPromoApplied, isTrue);
        expect(evalSplit.isSplitPricing, isTrue);
        expect(evalSplit.promoQtyApplied, 2.0);
        expect(evalSplit.regularQtyApplied, 1.0);
        expect(evalSplit.effectiveLineTotal, 493.0);
        expect(evalSplit.totalSavings, 32.0);
      },
    );

    test('detectOverlappingProducts flags overlapping enabled campaigns', () {
      final now = DateTime(2026, 6, 15);
      final current = PromotionCampaign(
        id: 'cur',
        code: 'PRM000000010',
        name: 'حالية',
        startDate: DateTime(2026, 6, 10),
        endDate: DateTime(2026, 6, 20),
        items: [_item(productId: 'prod_1')],
        createdAt: now,
        updatedAt: now,
        createdBy: 'u',
      );
      final overlap = current.copyWith(
        id: 'other',
        code: 'PRM000000011',
        name: 'متداخلة',
        startDate: DateTime(2026, 6, 18),
        endDate: DateTime(2026, 6, 25),
      );
      final pausedOverlap = overlap.copyWith(id: 'paused', isEnabled: false);
      final nonOverlap = overlap.copyWith(
        id: 'later',
        startDate: DateTime(2026, 7, 1),
        endDate: DateTime(2026, 7, 5),
      );

      final conflicts = PromotionPricingEngine.detectOverlappingProducts(
        current,
        [current, overlap, pausedOverlap, nonOverlap],
      );
      expect(conflicts['prod_1']?.length, 1);
      expect(conflicts['prod_1']?.first.conflictingCampaignId, 'other');
    });

    test('PromotionItem margin flags & JSON serialization round-trip', () {
      final lossLeader = _item(regular: 44.0, cost: 38.5, promo: 36.5);
      expect(lossLeader.isBelowCost, isTrue);
      expect(lossLeader.profitAmount, closeTo(-2.0, 0.001));

      final lowMargin = _item(regular: 375.0, cost: 346.0, promo: 355.0);
      expect(lowMargin.isBelowCost, isFalse);
      expect(lowMargin.isLowMargin, isTrue);

      final now = DateTime(2026, 6, 15, 10, 30);
      final camp = PromotionCampaign(
        id: 'c_json',
        code: 'PRM000000099',
        name: 'اختبار JSON',
        startDate: now,
        endDate: now.add(const Duration(days: 3)),
        items: [lossLeader],
        createdAt: now,
        updatedAt: now,
        createdBy: 'طارق',
      );
      final decoded = PromotionCampaign.fromJson(camp.toJson());
      expect(decoded.code, 'PRM000000099');
      expect(decoded.items.length, 1);
      expect(decoded.items.first.promoPrice, 36.5);
    });

    test(
      'PromotionsNotifier lifecycle actions record AuditLog events cleanly',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final notifier = container.read(promotionsProvider.notifier);
        final initialAuditCount = container.read(auditLogProvider).length;

        final now = DateTime.now();
        final draft = notifier.saveDraft(
          PromotionCampaign(
            id: '',
            code: '',
            name: 'مسودة اختبارية',
            startDate: now,
            endDate: now.add(const Duration(days: 5)),
            isDraft: true,
            items: [_item(productId: 'prod_1', promo: 12.0)],
            createdAt: now,
            updatedAt: now,
            createdBy: 'طارق',
          ),
        );
        expect(draft.isDraft, isTrue);
        expect(draft.code.startsWith('PRM'), isTrue);

        final published = notifier.publishCampaign(draft);
        expect(published.isDraft, isFalse);

        final toggled = notifier.toggleCampaignEnabled(published.id);
        expect(toggled?.isEnabled, isFalse);

        final dup = notifier.duplicateCampaign(published.id);
        expect(dup?.isDraft, isTrue);
        expect(notifier.deleteDraft(dup!.id), isTrue);

        final finalLogs = container.read(auditLogProvider);
        expect(finalLogs.length, initialAuditCount + 5);
        expect(
          finalLogs.take(5).every((e) => e.module == AuditModule.promotions),
          isTrue,
        );
      },
    );
  });

  group('POS & Products Live Promo Integration Tests', () {
    test('POS Sales Mode applies active magazine promo + minQty/maxQty dynamically and spares linked returns', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Open a shift cleanly
      container.read(posShiftsProvider.notifier).openShift(
            openingFloat: 500,
            warehouseId: 'wh_1',
            warehouseName: 'صالة العرض الرئيسية',
          );

      final products = container.read(productsProvider).products;
      final milk = products.firstWhere((p) => p.id == 'prod_2'); // minQty: 3, promo: 39.50, reg: 44.00
      final oil = products.firstWhere((p) => p.id == 'prod_4'); // maxQty: 2, promo: 159.00, reg: 175.00
      final pos = container.read(posSessionProvider.notifier);

      // Scan 2 milk -> minQty 3 not yet met -> regular 44.00
      pos.addOrIncrementProduct(product: milk, qty: 2);
      var milkLine = container.read(posSessionProvider).saleCart.lines.first;
      expect(milkLine.isPromoApplied, isFalse);
      expect(milkLine.grossLineTotal, 88.0);
      expect(milkLine.promoMinQtyMissing, 1.0);

      // Increment to 3 -> triggers promo 39.50 * 3 = 118.50
      pos.incrementSelectedQty(1);
      milkLine = container.read(posSessionProvider).saleCart.lines.first;
      expect(milkLine.isPromoApplied, isTrue);
      expect(milkLine.grossLineTotal, closeTo(118.50, 0.01));
      expect(milkLine.promoSavings, closeTo(13.50, 0.01));

      // Add 3 oil (maxQty 2) -> split 2*159 + 1*175 = 493.0
      pos.addOrIncrementProduct(product: oil, qty: 3);
      final oilLine = container.read(posSessionProvider).saleCart.lines[1];
      expect(oilLine.isPromoApplied, isTrue);
      expect(oilLine.isSplitPromoPricing, isTrue);
      expect(oilLine.promoQtyApplied, 2.0);
      expect(oilLine.regularQtyApplied, 1.0);
      expect(oilLine.grossLineTotal, closeTo(493.0, 0.01));

      // Verify receipt-linked return keeps original sold prices untouched
      final seedSale = container
          .read(posTransactionsProvider)
          .firstWhere((t) => t.mode == PosMode.sale);
      final err = pos.loadSaleReceiptForReturn(seedSale);
      expect(err, isNull);
      final retLines = container.read(posSessionProvider).returnCart.lines;
      expect(retLines.first.unitPrice, seedSale.lines.first.unitPrice);
    });
  });

  group('Promotions Widget & Layout Tests', () {
    testWidgets(
      'PromotionEditorScreen footer is flush bottom at 1280x720 and 1920x1080 with zero overflow',
      (tester) async {
        for (final size in const [Size(1280, 720), Size(1920, 1080)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer();
          addTearDown(container.dispose);

          await tester.pumpWidget(
            _wrapApp(
              container,
              const PromotionEditorScreen(tabId: 'tab_promo_test'),
            ),
          );
          await tester.pumpAndSettle();

          final footerFinder = find.byKey(
            const Key('promotion_editor_bottom_footer'),
          );
          expect(footerFinder, findsOneWidget);

          final rect = tester.getRect(footerFinder);
          expect((size.height - rect.bottom).abs(), lessThanOrEqualTo(2.0));
          expect((size.width - rect.width).abs(), lessThanOrEqualTo(2.0));
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'PromotionsScreen renders seeded campaigns cleanly at 1280x720 and 720x800 without overflow',
      (tester) async {
        for (final size in const [Size(1280, 720), Size(720, 800)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer();
          addTearDown(container.dispose);

          await tester.pumpWidget(_wrapApp(container, const PromotionsScreen()));
          await tester.pumpAndSettle();

          expect(find.text('PRM000000001'), findsOneWidget);
          expect(find.text('مجلة عروض الشهر — مهرجان التوفير'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'ProductsScreen displays active magazine offer badges and filters by عليها عروض فقط',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(_wrapApp(container, const ProductsScreen()));
        await tester.pumpAndSettle();

        expect(find.text('عليها عروض فقط'), findsOneWidget);
        expect(find.text('عرض'), findsWidgets);

        await tester.tap(find.text('عليها عروض فقط'));
        await tester.pumpAndSettle();

        // Non-promo delivery service prod_9 should be filtered out
        expect(find.text('خدمة توصيل للمنازل (المنطقة أ)'), findsNothing);
        // Active promo item prod_1 should remain visible
        expect(find.text('شيبسي عائلي 100 جم'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test('PromotionItem.isPriceNotDiscounted flags >= regularPrice and publishCampaign rejects invalid prices', () {
      expect(_item(regular: 100, promo: 100).isPriceNotDiscounted, isTrue);
      expect(_item(regular: 100, promo: 120).isPriceNotDiscounted, isTrue);
      expect(_item(regular: 100, promo: 99.5).isPriceNotDiscounted, isFalse);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(promotionsProvider.notifier);
      final now = DateTime.now();

      final invalidCampaign = PromotionCampaign(
        id: 'promo_invalid_1',
        code: 'PRM000000777',
        name: 'حملة غير صالحة',
        startDate: now,
        endDate: now.add(const Duration(days: 5)),
        items: [_item(productId: 'prod_1', regular: 50.0, cost: 30.0, promo: 55.0)],
        createdAt: now,
        updatedAt: now,
        createdBy: 'طارق',
      );
      expect(invalidCampaign.notDiscountedCount, 1);

      expect(
        () => notifier.publishCampaign(invalidCampaign),
        throwsArgumentError,
      );
    });

    testWidgets(
      'PromotionEditorScreen highlights promoPrice >= regularPrice and blocks publishing with toast',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);
        final initialCount = container.read(promotionsProvider).length;

        await tester.pumpWidget(
          _wrapApp(
            container,
            const PromotionEditorScreen(tabId: 'tab_promo_invalid'),
          ),
        );
        await tester.pumpAndSettle();

        // Enter campaign name
        final nameField = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('رمضان 2026') ?? false),
        );
        expect(nameField, findsOneWidget);
        await tester.tap(nameField);
        await tester.pump();
        await tester.enterText(nameField, 'حملة اختبار السعر');
        await tester.pump();

        // Add product 10001 via omnibox
        final omnibox = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('F2') ?? false),
        );
        expect(omnibox, findsOneWidget);
        await tester.tap(omnibox);
        await tester.pump();
        await tester.enterText(omnibox, '10001');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        // Find promoPrice input (initial 10% below regular) and enter invalid higher price 9999
        final numericFields = find.byWidgetPredicate(
          (w) => w is TextField && w.textAlign == TextAlign.center,
        );
        expect(numericFields, findsWidgets);
        await tester.tap(numericFields.first);
        await tester.pump();
        await tester.enterText(numericFields.first, '9999');
        await tester.pumpAndSettle();

        expect(find.text('أعلى من العادي'), findsOneWidget);
        expect(find.textContaining('تنبيه سعر غير مخفض'), findsOneWidget);

        // Attempt publish -> MUST block with warning banner + floating toast and NOT publish
        await tester.tap(find.text('اعتماد ونشر الحملة'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(container.read(promotionsProvider).length, initialCount);
        expect(
          find.textContaining('يجب أن يكون أقل من السعر العادي'),
          findsNWidgets(2),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
