import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/audit/models/audit_models.dart';
import 'package:watad_desktop/features/audit/providers/audit_log_provider.dart';
import 'package:watad_desktop/features/pos/models/pos_models.dart';
import 'package:watad_desktop/features/pos/presentation/pos_screen.dart';
import 'package:watad_desktop/features/pos/presentation/pos_shifts_history_screen.dart';
import 'package:watad_desktop/features/pos/presentation/sales_history_screen.dart';
import 'package:watad_desktop/features/pos/presentation/widgets/pos_thermal_receipt_dialog.dart';
import 'package:watad_desktop/features/pos/providers/pos_provider.dart';
import 'package:watad_desktop/features/pos/theme/pos_theme_presets.dart';
import 'package:watad_desktop/features/pos/utils/pos_barcode_parser.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';
import 'package:watad_desktop/features/workspace/top_navigation_bar.dart';
import 'package:watad_desktop/src/screens/dashboard_screen.dart';
import 'package:watad_desktop/src/shell/mdi_window_frame.dart';
import 'package:watad_desktop/src/shell/top_tab_bar.dart';
import 'package:watad_desktop/src/shell/workspace_shell.dart';
import 'package:watad_desktop/src/workspace/workspace_notifier.dart';

Widget _wrapPos(
  ProviderContainer container, {
  WatadThemeMode appThemeMode = WatadThemeMode.enterpriseLight,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: WatadThemeBuilder.build(
        ThemeSettings(
          mode: appThemeMode,
          density: WatadDensity.compact,
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: PosScreen()),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('PosBarcodeParser & PosPalette', () {
    test('parses multiplier prefixes and EAN-13 scale barcodes', () {
      final mult1 = PosBarcodeParser.parse('5*10001');
      expect(mult1.explicitQty, 5.0);
      expect(mult1.lookupCode, '10001');

      final mult2 = PosBarcodeParser.parse('2.5*622111');
      expect(mult2.explicitQty, 2.5);
      expect(mult2.lookupCode, '622111');

      final scaleWeight = PosBarcodeParser.parse('2000105007504');
      expect(scaleWeight.lookupCode, '00105');
      expect(scaleWeight.scaleWeightKg, closeTo(0.750, 0.0001));

      final scalePrice = PosBarcodeParser.parse('2200105045502');
      expect(scalePrice.lookupCode, '00105');
      expect(scalePrice.scalePriceEgp, closeTo(45.50, 0.001));
    });

    test('PosPalette.resolve forces locked Red theme in Return Mode', () {
      final seenPrimaryColors = <Color>{};
      for (final preset in PosThemePreset.values) {
        final salePalette = PosPalette.resolve(
          mode: PosMode.sale,
          salesPreset: preset,
        );
        expect(salePalette.isReturnLocked, isFalse);
        seenPrimaryColors.add(salePalette.primary);

        final retPalette = PosPalette.resolve(
          mode: PosMode.returnMode,
          salesPreset: preset,
        );
        expect(retPalette, same(PosPalette.returnLockedRed));
        expect(retPalette.isReturnLocked, isTrue);
      }
      expect(seenPrimaryColors.length, PosThemePreset.values.length);
    });
  });

  group('PosShiftsNotifier & PosSessionNotifier E2E', () {
    test(
      'shift open -> sale deducts stock & logs -> F9 preserves cart & return restores stock -> close variance',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        expect(container.read(activeShiftProvider), isNull);

        final shift = container.read(posShiftsProvider.notifier).openShift(
              openingFloat: 500.0,
              warehouseId: 'wh_1',
              warehouseName: 'صالة العرض الرئيسية',
            );
        expect(shift.status, PosShiftStatus.open);
        expect(shift.code, 'SH-0002');
        expect(
          container.read(auditLogProvider).any(
                (a) =>
                    a.module == AuditModule.pos &&
                    a.entityType == 'pos_shift' &&
                    a.action == AuditAction.created,
              ),
          isTrue,
        );

        final products = container.read(productsProvider).products;
        final p1 = products[0];
        final p2 = products[1];
        final p1StockBefore = p1.warehouseStocks
            .where((w) => w.warehouseId == 'wh_1')
            .fold(0.0, (s, w) => s + w.currentQty);
        final p2StockBefore = p2.warehouseStocks
            .where((w) => w.warehouseId == 'wh_1')
            .fold(0.0, (s, w) => s + w.currentQty);

        final sessionNotifier = container.read(posSessionProvider.notifier);
        sessionNotifier.addOrIncrementProduct(product: p1, qty: 2);
        expect(container.read(posSessionProvider).saleCart.lines.length, 1);

        // Toggle to Return Mode -> Sales cart preserved separately!
        sessionNotifier.toggleMode();
        expect(container.read(posSessionProvider).mode, PosMode.returnMode);
        expect(container.read(posSessionProvider).saleCart.lines.length, 1);
        expect(container.read(posSessionProvider).returnCart.lines, isEmpty);

        // Add item to Return cart and complete Return
        sessionNotifier.addOrIncrementProduct(product: p2, qty: 1);
        final retRes = sessionNotifier.completeCurrentTransaction();
        expect(retRes.error, isNull);
        final retTx = retRes.transaction!;
        expect(retTx.mode, PosMode.returnMode);
        expect(retTx.code.startsWith('PRN'), isTrue);

        // Sales cart is STILL untouched!
        expect(container.read(posSessionProvider).saleCart.lines.length, 1);

        final p2StockAfter = container
            .read(productsProvider)
            .products
            .firstWhere((p) => p.id == p2.id)
            .warehouseStocks
            .where((w) => w.warehouseId == 'wh_1')
            .fold(0.0, (s, w) => s + w.currentQty);
        expect(
          p2StockAfter,
          closeTo(p2StockBefore + p2.baseUnit.conversionFactor, 0.001),
        );

        // Warning audit event logged for return
        expect(
          container.read(auditLogProvider).any(
                (a) =>
                    a.module == AuditModule.pos &&
                    a.entityId == retTx.id &&
                    a.severity == AuditSeverity.warning,
              ),
          isTrue,
        );

        // Toggle back to Sale Mode: cash sale rejected when amountTendered == 0
        sessionNotifier.toggleMode();
        expect(container.read(posSessionProvider).mode, PosMode.sale);
        final blockedRes = sessionNotifier.completeCurrentTransaction();
        expect(blockedRes.error, isNotNull);
        expect(container.read(posSessionProvider).saleCart.lines.length, 1);

        // Set exact cash tendered and complete Sale
        final saleTotal = container.read(posSessionProvider).saleCart.netTotal;
        sessionNotifier.setAmountTendered(saleTotal);
        final saleRes = sessionNotifier.completeCurrentTransaction();
        expect(saleRes.error, isNull);
        final saleTx = saleRes.transaction!;
        expect(saleTx.code.startsWith('POS'), isTrue);

        final p1StockAfter = container
            .read(productsProvider)
            .products
            .firstWhere((p) => p.id == p1.id)
            .warehouseStocks
            .where((w) => w.warehouseId == 'wh_1')
            .fold(0.0, (s, w) => s + w.currentQty);
        expect(
          p1StockAfter,
          closeTo(p1StockBefore - (2 * p1.baseUnit.conversionFactor), 0.001),
        );

        // Verify shift totals & close variance
        final updatedShift = container.read(activeShiftProvider)!;
        expect(updatedShift.salesCount, 1);
        expect(updatedShift.returnsCount, 1);
        expect(updatedShift.totalCashSales, closeTo(saleTx.netTotal, 0.01));
        expect(updatedShift.totalCashReturns, closeTo(retTx.netTotal, 0.01));

        final expectedCash = 500.0 + saleTx.netTotal - retTx.netTotal;
        expect(updatedShift.expectedDrawerCash, closeTo(expectedCash, 0.01));

        final closed = container.read(posShiftsProvider.notifier).closeShift(
              shiftId: updatedShift.id,
              actualClosingCash: expectedCash - 15.0,
              closingNotes: 'عجز تجريبي',
            );
        expect(closed, isNotNull);
        expect(closed!.status, PosShiftStatus.closed);
        expect(closed.cashVariance, closeTo(-15.0, 0.01));
        expect(container.read(activeShiftProvider), isNull);
      },
    );
  });

  group('PosScreen UI & Keyboard Ergonomics', () {
    testWidgets(
      'Shift guard unlocks POS at 1280x720 and 1920x1080, F9 locks red theme, F10 auto-focuses Quick Qty',
      (tester) async {
        for (final size in [const Size(1280, 720), const Size(1920, 1080)]) {
          await tester.binding.setSurfaceSize(size);
          final container = ProviderContainer();
          addTearDown(container.dispose);

          await tester.pumpWidget(_wrapPos(container));
          await tester.pumpAndSettle();

          // 1. Shift Guard shown when no shift open
          expect(find.text('لا توجد وردية مفتوحة'), findsOneWidget);

          // Open shift via dialog
          await tester.tap(find.text('+ فتح وردية جديدة وبدء البيع'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('فتح الوردية وبدء البيع'));
          await tester.pumpAndSettle();

          // 2. POS cockpit & shortcuts panel visible without overflow
          expect(find.text('دليل الاختصارات السريع'), findsOneWidget);
          expect(find.text('إتمام البيع وتحصيل المبلغ (F12)'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // 3. Switch theme preset cleanly
          container
              .read(posThemePresetProvider.notifier)
              .setPreset(PosThemePreset.darkSlate);
          await tester.pumpAndSettle();
          expect(
            container.read(posThemePresetProvider),
            PosThemePreset.darkSlate,
          );

          // 4. Press F9 -> Return Mode with locked red badge & hidden swatches
          await tester.sendKeyEvent(LogicalKeyboardKey.f9);
          await tester.pumpAndSettle();
          expect(find.text('ثيم الإرجاع أحمر ثابت'), findsOneWidget);
          expect(
            find.text('وضع الإرجاع نشط — امسح الأصناف المرتجعة من العميل'),
            findsOneWidget,
          );

          // Switch back to Sale Mode via F9
          await tester.sendKeyEvent(LogicalKeyboardKey.f9);
          await tester.pumpAndSettle();

          // 5. Enable Auto-Qty-After-Scan (F10), scan a product -> focuses Quick Qty, Enter snaps back to Scanner
          await tester.sendKeyEvent(LogicalKeyboardKey.f10);
          await tester.pumpAndSettle();

          final prod = container.read(productsProvider).products.first;
          final scannerFinder = find.widgetWithText(
            TextField,
            'امسح الباركود أو اكتب الكود أو 5*باركود...',
          );
          await tester.enterText(scannerFinder, prod.itemCode);
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();

          // Quick Qty box should now have focus!
          final quickQtyTf = tester.widget<TextField>(
            find.widgetWithText(TextField, 'الكمية'),
          );
          expect(quickQtyTf.focusNode?.hasFocus, isTrue);

          // Enter new qty `3` and submit -> returns focus to Scanner & updates qty to 3
          await tester.enterText(find.widgetWithText(TextField, 'الكمية'), '3');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();

          expect(
            container.read(posSessionProvider).saleCart.lines.first.qty,
            3.0,
          );
          final scannerTfAfter = tester.widget<TextField>(scannerFinder);
          expect(scannerTfAfter.focusNode?.hasFocus, isTrue);
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test('WatadNavigationRegistry exposes strictly one POS screen entry', () {
      final salesDomain = WatadNavigationRegistry.domains.firstWhere(
        (d) => d.id == 'sales',
      );
      final allSalesItems =
          salesDomain.groups.expand((g) => g.items).toList();
      final posItems = allSalesItems
          .where((item) => item.titleAr.contains('نقطة البيع'))
          .toList();

      expect(posItems.length, 1);
      expect(posItems.single.id, 'pos_cashier');
      expect(posItems.single.titleAr, 'نقطة البيع (الكاشير)');
      expect(allSalesItems.where((i) => i.id == 'pos_zen'), isEmpty);
    });

    testWidgets(
      'Global dark mode never leaks into light POS presets and F12 renders last receipt strip',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapPos(container, appThemeMode: WatadThemeMode.enterpriseDark),
        );
        await tester.pumpAndSettle();

        // Open shift
        await tester.tap(find.text('+ فتح وردية جديدة وبدء البيع'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('فتح الوردية وبدء البيع'));
        await tester.pumpAndSettle();

        expect(find.text('العودة للنظام'), findsOneWidget);

        // Verify local theme isolation while ancestor MaterialApp uses enterpriseDark
        final scannerFinder = find.widgetWithText(
          TextField,
          'امسح الباركود أو اكتب الكود أو 5*باركود...',
        );
        final scannerCtx = tester.element(scannerFinder);
        final resolvedPalette = PosPalette.resolve(
          mode: PosMode.sale,
          salesPreset: PosThemePreset.watadBlue,
        );
        final scopedTheme = Theme.of(scannerCtx);
        expect(scopedTheme.brightness, Brightness.light);
        expect(
          scopedTheme.inputDecorationTheme.hoverColor,
          resolvedPalette.inputHoverFill,
        );
        expect(
          scopedTheme.inputDecorationTheme.fillColor,
          resolvedPalette.inputFill,
        );

        // Scan an item -> pressing F12 with 0 tendered MUST NOT complete sale;
        // clicking مطابق + F12 completes sale & shows last receipt strip
        final prod = container.read(productsProvider).products.first;
        await tester.enterText(scannerFinder, prod.itemCode);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.f12);
        await tester.pumpAndSettle();
        expect(
          container.read(posSessionProvider).saleCart.lines.length,
          1,
        );

        await tester.tap(find.text('مطابق'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.f12);
        await tester.pumpAndSettle();

        expect(find.text('آخر عملية: POS000000007'), findsOneWidget);
        expect(find.textContaining('الباقي للعميل:'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Opening POS from desktop shell enters 100% full-viewport mode, hides ERP chrome, and العودة للنظام preserves shift & cart',
      (tester) async {
        for (final size in [const Size(1280, 720), const Size(1920, 1080)]) {
          await tester.binding.setSurfaceSize(size);
          final container = ProviderContainer();
          addTearDown(container.dispose);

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
                home: const Directionality(
                  textDirection: TextDirection.rtl,
                  child: WorkspaceShell(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // ERP top bar & MDI tab bar start visible
          expect(find.byType(TopNavigationBar), findsOneWidget);
          expect(find.byType(TopTabBar), findsOneWidget);

          // Trigger نقطة البيع (الكاشير) even with openFloating=true -> MUST NOT open MDI window!
          final posNav = WatadNavigationRegistry.findById('pos_cashier')!;
          container
              .read(workspaceProvider.notifier)
              .openNavScreen(posNav, openFloating: true);
          await tester.pumpAndSettle();

          expect(container.read(posFullViewportModeProvider), isTrue);
          expect(
            container
                .read(workspaceProvider)
                .tabs
                .where((t) => t.screenId == 'pos_cashier'),
            isEmpty,
          );
          expect(find.byType(MdiWindowLayer), findsNothing);
          expect(find.byType(TopNavigationBar), findsNothing);
          expect(find.byType(TopTabBar), findsNothing);

          // Shift Guard shows العودة للنظام
          expect(find.text('لا توجد وردية مفتوحة'), findsOneWidget);
          expect(find.text('العودة للنظام'), findsWidgets);

          // Open shift and scan 1 item into active cart
          await tester.tap(find.text('+ فتح وردية جديدة وبدء البيع'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('فتح الوردية وبدء البيع'));
          await tester.pumpAndSettle();

          final prod = container.read(productsProvider).products.first;
          final scannerFinder = find.widgetWithText(
            TextField,
            'امسح الباركود أو اكتب الكود أو 5*باركود...',
          );
          await tester.enterText(scannerFinder, prod.itemCode);
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();

          expect(find.text('العودة للنظام'), findsOneWidget);
          expect(
            container.read(posSessionProvider).saleCart.lines.length,
            1,
          );

          // Exit back to main ERP shell -> ERP chrome returns while shift & cart stay intact!
          await tester.tap(find.text('العودة للنظام'));
          await tester.pumpAndSettle();

          expect(container.read(posFullViewportModeProvider), isFalse);
          expect(find.byType(TopNavigationBar), findsOneWidget);
          expect(find.byType(TopTabBar), findsOneWidget);
          expect(container.read(activeShiftProvider), isNotNull);
          expect(
            container.read(posSessionProvider).saleCart.lines.length,
            1,
          );
          expect(tester.takeException(), isNull);
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test('Phase 5B: Mixed payment 500 EGP splits shift cash/card & receipt-linked return enforces anti-over-return', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final shift = container.read(posShiftsProvider.notifier).openShift(
            openingFloat: 500.0,
            warehouseId: 'wh_1',
            warehouseName: 'صالة العرض الرئيسية',
          );
      final prod = container.read(productsProvider).products.first;
      final session = container.read(posSessionProvider.notifier);

      // Build exact 500.00 sale line (2 * 250.00)
      session.addOrIncrementProduct(
        product: prod,
        qty: 2,
        overrideUnitPrice: 250.0,
      );
      expect(container.read(posSessionProvider).saleCart.netTotal, 500.0);

      // Mixed payment: 200 cash + 300 card
      session.setPaymentMethod(PosPaymentMethod.mixed);
      session.setMixedAmounts(cashAmount: 200.0, cardAmount: 300.0);
      final mixedRes = session.completeCurrentTransaction();
      expect(mixedRes.error, isNull);
      final saleTx = mixedRes.transaction!;
      expect(saleTx.cashAmount, closeTo(200.0, 0.01));
      expect(saleTx.cardAmount, closeTo(300.0, 0.01));

      final afterMixedShift =
          container.read(posShiftsProvider).firstWhere((s) => s.id == shift.id);
      expect(afterMixedShift.totalCashSales, closeTo(200.0, 0.01));
      expect(afterMixedShift.totalCardSales, closeTo(300.0, 0.01));

      // Load completed receipt for Return -> enforces max 2 units & blocks 3
      final loadErr = session.loadSaleReceiptForReturn(saleTx);
      expect(loadErr, isNull);
      expect(container.read(posSessionProvider).mode, PosMode.returnMode);
      final retLine =
          container.read(posSessionProvider).returnCart.lines.single;
      expect(retLine.maxReturnableQtySnapshot, 2.0);

      final overErr = session.updateLineQty(retLine.lineId, 3.0);
      expect(overErr, isNotNull);
      expect(
        container.read(posSessionProvider).returnCart.lines.single.qty,
        2.0,
      );

      // Return 1 unit -> updates original sale receipt remaining returnable qty to 1
      session.updateLineQty(retLine.lineId, 1.0);
      final retRes = session.completeCurrentTransaction();
      expect(retRes.error, isNull);
      final updatedOriginal = container
          .read(posTransactionsProvider)
          .firstWhere((t) => t.id == saleTx.id);
      expect(
        updatedOriginal.remainingReturnableQtyForLine(saleTx.lines.single),
        closeTo(1.0, 0.001),
      );
    });

    testWidgets(
      'Phase 5B: Return mode hides cash tendered chips, Thermal Receipt + Registers + Live Dashboard render without overflow',
      (tester) async {
        for (final size in [const Size(1280, 720), const Size(1920, 1080)]) {
          await tester.binding.setSurfaceSize(size);
          final container = ProviderContainer();
          addTearDown(container.dispose);

          // Test PosScreen Return Mode isolation (no المدفوع من العميل or banknote chips)
          container.read(posShiftsProvider.notifier).openShift(
                openingFloat: 500,
                warehouseId: 'wh_1',
                warehouseName: 'صالة العرض الرئيسية',
              );
          container.read(posSessionProvider.notifier).setMode(PosMode.returnMode);
          await tester.pumpWidget(_wrapPos(container));
          await tester.pumpAndSettle();

          expect(find.text('تفاصيل الاسترداد للعميل'), findsOneWidget);
          expect(find.text('المبلغ المسترد من الدرج:'), findsOneWidget);
          expect(find.text('استدعاء فاتورة (F5)'), findsOneWidget);
          expect(find.text('المدفوع من العميل (ج.م)'), findsNothing);
          expect(find.text('مطابق'), findsNothing);
          expect(tester.takeException(), isNull);

          // Test 80mm Thermal Receipt Dialog on seeded receipt
          final seedTx = container.read(posTransactionsProvider).first;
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
                home: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(
                    body: PosThermalReceiptDialog(
                      transaction: seedTx,
                      shiftCode: 'SH-0001',
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('مول البركة — قويسنا'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Test SalesHistoryScreen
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
                home: const Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(body: SalesHistoryScreen()),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('سجل فواتير المبيعات والمرتجعات'), findsOneWidget);
          expect(find.text('POS000000006'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Test PosShiftsHistoryScreen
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
                home: const Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(body: PosShiftsHistoryScreen()),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('سجل الورديات وتقارير Z-Report'), findsOneWidget);
          expect(find.text('SH-0001'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Test Live-Wired DashboardScreen updates live when a new POS sale finishes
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
                home: const Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(body: DashboardScreen()),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('صافي المبيعات'), findsOneWidget);
          expect(find.text('6 عملية'), findsOneWidget);

          final prod = container.read(productsProvider).products.first;
          final sess = container.read(posSessionProvider.notifier);
          sess.setMode(PosMode.sale);
          sess.addOrIncrementProduct(product: prod, qty: 1);
          sess.setAmountTendered(
            container.read(posSessionProvider).saleCart.netTotal,
          );
          sess.completeCurrentTransaction();
          await tester.pumpAndSettle();

          expect(find.text('7 عملية'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        await tester.binding.setSurfaceSize(null);
      },
    );
  });
}
