import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';
import 'package:watad_desktop/features/auth/models/auth_models.dart';
import 'package:watad_desktop/features/auth/screens/login_screen.dart';
import 'package:watad_desktop/features/auth/state/auth_controller.dart';
import 'package:watad_desktop/features/master_data/models/master_data_models.dart';
import 'package:watad_desktop/features/master_data/providers/brands_tags_provider.dart';
import 'package:watad_desktop/features/master_data/providers/categories_provider.dart';
import 'package:watad_desktop/features/master_data/providers/units_provider.dart';
import 'package:watad_desktop/features/master_data/providers/warehouses_provider.dart';
import 'package:watad_desktop/features/products/editor/widgets/product_image_card.dart';
import 'package:watad_desktop/features/products/models/product_models.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';
import 'package:watad_desktop/main.dart';
import 'package:watad_desktop/src/shell/top_tab_bar.dart';
import 'package:watad_desktop/src/workspace/watad_module.dart';
import 'package:watad_desktop/src/workspace/workspace_models.dart';
import 'package:watad_desktop/src/workspace/workspace_notifier.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  Future<ProviderContainer> pumpAuthenticatedApp(WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: WatadDesktopApp(),
      ),
    );
    await tester.pump();
    final element = tester.element(find.byType(WatadDesktopApp));
    final container = ProviderScope.containerOf(element);
    container
        .read(authControllerProvider.notifier)
        .loginWithCredentials('admin', '1234');
    await tester.pump();
    return container;
  }

  testWidgets(
    'Phase 1B: MDI float/dock preserves state, multi-instance, and Zen Mode',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = await pumpAuthenticatedApp(tester);
      final notifier = container.read(workspaceProvider.notifier);

      notifier.openModule(WatadModuleType.products);
      await tester.pump();
      expect(find.text('دليل الأصناف والمنتجات'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '10002');
      await tester.pump();
      expect(find.text('1 صنف'), findsOneWidget);

      final productsTabId = container.read(workspaceProvider).activeTabId!;

      notifier.floatTab(productsTabId);
      await tester.pump();
      expect(container.read(workspaceProvider).floatingTabs.length, 1);
      expect(find.text('1 صنف'), findsOneWidget);

      // Drag floating window title bar in RTL and verify 1:1 physical Rect commit
      final beforeRect =
          container.read(workspaceProvider).floatingTabs.first.floatingRect!;
      final titleFinder = find.descendant(
        of: find.byKey(ValueKey('floating_$productsTabId')),
        matching: find.text('الأصناف'),
      );
      await tester.drag(titleFinder, const Offset(100, 60));
      await tester.pump(const Duration(milliseconds: 50));
      final afterRect =
          container.read(workspaceProvider).floatingTabs.first.floatingRect!;
      expect(afterRect.left, greaterThan(beforeRect.left + 70));
      expect(afterRect.top, greaterThan(beforeRect.top + 30));
      expect(find.text('1 صنف'), findsOneWidget);

      // Verify bringToFront on already-focused top window does not emit redundant state
      final stateBeforeBring = container.read(workspaceProvider);
      notifier.bringToFront(productsTabId);
      expect(identical(container.read(workspaceProvider), stateBeforeBring), isTrue);

      // Maximize -> fills workspace; Restore -> shrinks back to exact preMaximizeRect (2 cycles)
      for (var cycle = 0; cycle < 2; cycle++) {
        final preMax =
            container.read(workspaceProvider).floatingTabs.first.floatingRect!;
        await tester.tap(find.byTooltip('تكبير'));
        await tester.pump();
        final maxTab = container.read(workspaceProvider).floatingTabs.first;
        expect(maxTab.isMaximized, isTrue);
        expect(maxTab.preMaximizeRect, preMax);
        final maxBox = tester.getSize(find.byKey(ValueKey('floating_$productsTabId')));
        expect(maxBox.width, closeTo(1280, 2));

        await tester.tap(find.byTooltip('استعادة الحجم'));
        await tester.pump();
        final restoredTab = container.read(workspaceProvider).floatingTabs.first;
        expect(restoredTab.isMaximized, isFalse);
        expect(restoredTab.floatingRect, preMax);
        final restoredBox =
            tester.getSize(find.byKey(ValueKey('floating_$productsTabId')));
        expect(restoredBox.width, closeTo(preMax.width, 1));
        expect(restoredBox.height, closeTo(preMax.height, 1));
      }

      // Dock via title bar button on single tap, then float via tab bar button on single tap
      await tester.tap(find.byTooltip('إعادة إلى شريط التبويبات'));
      await tester.pump();
      expect(container.read(workspaceProvider).floatingTabs, isEmpty);
      expect(find.text('1 صنف'), findsOneWidget);

      await tester.tap(find.byTooltip('فصل كنافذة عائمة'));
      await tester.pump();
      expect(container.read(workspaceProvider).floatingTabs.length, 1);
      expect(find.text('1 صنف'), findsOneWidget);

      notifier.dockTab(productsTabId);
      await tester.pump();
      expect(container.read(workspaceProvider).floatingTabs, isEmpty);
      expect(find.text('1 صنف'), findsOneWidget);

      notifier.openModule(
        WatadModuleType.products,
        forceNewInstance: true,
        openFloating: true,
      );
      await tester.pump();
      expect(container.read(workspaceProvider).tabs.length, 3);
      expect(find.text('الأصناف (2)'), findsOneWidget);

      // Verify MaterialApp themeAnimationDuration == Duration.zero
      final appWidget = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(appWidget.themeAnimationDuration, Duration.zero);

      final secondId = container.read(workspaceProvider).activeTabId!;
      notifier.toggleMinimize(secondId);
      await tester.pump();
      expect(container.read(workspaceProvider).minimizedTabs.length, 1);
      // Verify visible restore chip in top bar restores the window on click
      expect(find.text('استعادة: الأصناف (2)'), findsOneWidget);
      await tester.tap(find.text('استعادة: الأصناف (2)'));
      await tester.pump();
      expect(container.read(workspaceProvider).minimizedTabs, isEmpty);

      notifier.dockAllWindows();
      await tester.pump();
      expect(container.read(workspaceProvider).hasFloatingWindows, isFalse);

      // Verify TopTabBar renders 'إدارة الوحدات' cleanly
      final unitsNav = WatadNavigationRegistry.domains
          .expand((d) => d.groups)
          .expand((g) => g.items)
          .firstWhere((i) => i.id == 'units');
      notifier.openNavScreen(unitsNav);
      await tester.pump();
      expect(find.text('إدارة الوحدات'), findsWidgets);

      // Verify unified PosScreen ALWAYS opens directly in full-viewport chrome-free mode
      final posNav = WatadNavigationRegistry.domains
          .expand((d) => d.groups)
          .expand((g) => g.items)
          .firstWhere((i) => i.id == 'pos_cashier');
      notifier.openNavScreen(posNav);
      await tester.pump();
      expect(container.read(posFullViewportModeProvider), isTrue);
      expect(find.text('لا توجد وردية مفتوحة'), findsOneWidget);
      expect(find.text('العودة للنظام'), findsWidgets);
      expect(find.byType(TopTabBar), findsNothing);

      // Exit POS full-viewport mode via العودة للنظام -> restores ERP shell
      await tester.tap(find.text('العودة للنظام').first);
      await tester.pump();
      expect(container.read(posFullViewportModeProvider), isFalse);
      expect(find.byType(TopTabBar), findsOneWidget);
    },
  );

  testWidgets(
    'Phase 1C: Dashboard range, alerts/charts toggles, QuickPeekDrawer & responsive widths',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await pumpAuthenticatedApp(tester);

      expect(find.text('صافي المبيعات'), findsOneWidget);
      expect(find.text('المشتريات والذمم الدائنة'), findsOneWidget);

      await tester.tap(find.text('هذا الشهر'));
      await tester.pump();

      await tester.tap(find.text('المبيعات مقابل المشتريات'));
      await tester.pump();
      await tester.tap(find.text('الأقسام الرئيسية'));
      await tester.pump();

      await tester.tap(find.text('قرب الصلاحية'));
      await tester.pump();

      await tester.tap(find.text('تجاوزات الكاشير'));
      await tester.pump();

      final txFinder = find.text('POS000000006');
      await tester.ensureVisible(txFinder);
      await tester.tap(txFinder);
      await tester.pump();
      expect(find.text('تفاصيل البنود'), findsOneWidget);
      expect(find.text('طباعة نسخة'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('تفاصيل البنود'), findsNothing);

      await tester.binding.setSurfaceSize(const Size(460, 600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Phase 1D: Dual Top Navigation (Dropdown & Ribbon), TopTabBar cleanup & deduplicated Ctrl+K',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = await pumpAuthenticatedApp(tester);
      final notifier = container.read(workspaceProvider.notifier);

      expect(
        find.descendant(
          of: find.byType(TopTabBar),
          matching: find.byIcon(Icons.add),
        ),
        findsNothing,
      );

      await tester.tap(find.text('المخزون'));
      await tester.pump();
      expect(find.text('إدارة الوحدات'), findsOneWidget);

      await tester.tap(find.text('إدارة الوحدات'));
      await tester.pump();
      expect(container.read(workspaceProvider).activeTab?.screenId, 'units');

      await tester.tap(find.text('قوائم'));
      await tester.pump();
      expect(
        container.read(workspaceProvider).navigationStyle,
        WatadNavigationStyle.ribbon,
      );

      final purchDomainFinder = find.text('المشتريات');
      await tester.ensureVisible(purchDomainFinder);
      await tester.tap(purchDomainFinder);
      await tester.pump();
      expect(container.read(workspaceProvider).isRibbonExpanded, isTrue);
      expect(find.text('سجل أوامر الشراء'), findsOneWidget);

      await tester.tap(
        find.text('سجل أوامر الشراء'),
        buttons: kSecondaryButton,
      );
      await tester.pump();
      expect(container.read(workspaceProvider).floatingTabs.length, 1);
      expect(
        container.read(workspaceProvider).floatingTabs.first.screenId,
        'purchase_orders',
      );

      notifier.openCommandPalette();
      await tester.pump();
      expect(find.text('الأخيرة / الوصول السريع'), findsOneWidget);

      final ids = WatadNavigationRegistry.allScreens.map((s) => s.id).toList();
      expect(ids.length, ids.toSet().length);

      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText == 'ابحث عن شاشة أو أمر... (Ctrl+K)',
        ),
        'كارت الأصناف',
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('كارت الأصناف'),
        ),
        findsOneWidget,
      );

      notifier.closeCommandPalette();
      await tester.pump();

      // Verify 1280x720 and 800x600 sizes have zero overflow
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      await tester.pump();
      expect(find.text('الإدارة'), findsOneWidget);

      await tester.binding.setSurfaceSize(const Size(800, 600));
      await tester.pump();
    },
  );

  testWidgets(
    'Phase 1E: LoginScreen, invalid credentials, PIN Zen Mode, Session Lock & Logout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(
          child: WatadDesktopApp(),
        ),
      );
      await tester.pump();

      // 1. Launches on LoginScreen cleanly in wide and narrow viewports
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('وتد — Watad ERP'), findsOneWidget);

      await tester.binding.setSurfaceSize(const Size(720, 640));
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      await tester.pump();

      final element = tester.element(find.byType(WatadDesktopApp));
      final container = ProviderScope.containerOf(element);
      final authNotifier = container.read(authControllerProvider.notifier);

      // 2. Invalid credentials show inline error banner
      await tester.enterText(find.byType(TextField).at(0), 'admin');
      await tester.enterText(find.byType(TextField).at(1), '9999');
      await tester.tap(find.text('دخول للنظام'));
      await tester.pump();
      expect(
        find.text('اسم المستخدم أو كلمة المرور غير صحيحة.'),
        findsOneWidget,
      );

      // 3. Valid credentials sign in and show user profile badge in TopNavigationBar
      await tester.enterText(find.byType(TextField).at(1), '1234');
      await tester.tap(find.text('دخول للنظام'));
      await tester.pump();
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.text('طارق إبراهيم'), findsWidgets);

      // 4. Logout returns to LoginScreen, then fast PIN login enters POS Zen Mode
      authNotifier.logout();
      await tester.pump();
      expect(find.byType(LoginScreen), findsOneWidget);

      await tester.tap(find.text('دخول سريع للكاشير'));
      await tester.pump();
      // Tap 3-3-3-3 on the numeric keypad
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('3'));
      }
      await tester.pump();
      expect(
        container.read(authControllerProvider).status,
        AuthStatus.authenticated,
      );
      expect(container.read(workspaceProvider).isZenMode, isTrue);
      expect(find.text('العودة للنظام'), findsWidgets);

      // 5. Lock session -> SessionLockOverlay -> unlock restores workspace intact
      authNotifier.lockSession();
      await tester.pump();
      expect(find.text('الجلسة مقفلة'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, '3333');
      await tester.tap(find.text('فتح الجلسة'));
      await tester.pump();
      expect(find.text('الجلسة مقفلة'), findsNothing);
      expect(container.read(workspaceProvider).isZenMode, isTrue);

      // 6. Logout resets to LoginScreen
      authNotifier.logout();
      await tester.pump();
      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );

  test('Phase 2A: Master data providers enforce defaults, safe delete, and live updates', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // 1. Warehouses: single isDefaultPos enforcement
    final whNotifier = container.read(warehousesProvider.notifier);
    final err = whNotifier.saveWarehouse(
      const WatadWarehouse(
        id: '',
        code: 'WH-09',
        name: 'صالة فرعية',
        type: WatadWarehouseType.salesFloor,
        managerName: 'خالد',
        isDefaultPos: true,
      ),
      isNew: true,
    );
    expect(err, isNull);
    final whList = container.read(warehousesProvider);
    final posDefaults = whList.where((w) => w.isDefaultPos).toList();
    expect(posDefaults.length, 1);
    expect(posDefaults.first.code, 'WH-09');

    // 2. Categories: safe delete blocks parent with children & new IDs never collide
    final catNotifier = container.read(categoriesProvider.notifier);
    final deleteErr = catNotifier.deleteNode('cat_02');
    expect(deleteErr, isNotNull);
    for (var i = 0; i < 5; i++) {
      final res = catNotifier.saveNode(
        WatadCategoryNode(
          id: '',
          code: '990$i',
          nameAr: 'تصنيف جديد $i',
          level: WatadCategoryLevel.division,
          sectorNature: WatadSectorNature.food,
          semanticColorKey: MasterSemanticColor.emerald,
        ),
        isNew: true,
      );
      expect(res.error, isNull);
    }
    final allCatIds = container.read(categoriesProvider).map((c) => c.id).toList();
    expect(allCatIds.length, allCatIds.toSet().length);

    // 3. Units: create unit with allowFractions
    final unitNotifier = container.read(unitsProvider.notifier);
    final unitErr = unitNotifier.saveUnit(
      const WatadUnit(
        id: '',
        code: 'TON',
        nameAr: 'طن',
        shortSymbol: 'طن',
        unitKind: WatadUnitKind.weight,
        allowFractions: true,
      ),
      isNew: true,
    );
    expect(unitErr, isNull);
    expect(
      container.read(unitsProvider).any((u) => u.code == 'TON' && u.allowFractions),
      isTrue,
    );

    // 4. Brands & Tags: immediate Riverpod state update
    final btNotifier = container.read(brandsTagsProvider.notifier);
    expect(
      btNotifier.addOrUpdateBrand(
        const WatadBrand(id: '', code: 'BRD-99', nameAr: 'نسله'),
        isNew: true,
      ),
      isNull,
    );
    expect(
      btNotifier.addOrUpdateTag(
        const WatadTag(
          id: '',
          name: 'موسمي',
          semanticColorKey: MasterSemanticColor.amber,
        ),
        isNew: true,
      ),
      isNull,
    );
    expect(
      container.read(brandsTagsProvider).brands.any((b) => b.nameAr == 'نسله'),
      isTrue,
    );
    expect(
      container.read(brandsTagsProvider).tags.any((t) => t.name == 'موسمي'),
      isTrue,
    );
  });

  testWidgets(
    'Phase 2A: All 4 Master Data screens render cleanly at 1440x900 and 440x620',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = await pumpAuthenticatedApp(tester);
      final notifier = container.read(workspaceProvider.notifier);

      for (final screenId in ['warehouses', 'categories', 'units', 'brandsTags']) {
        final screen = WatadNavigationRegistry.findById(screenId)!;
        notifier.openNavScreen(screen);
        await tester.pump();
      }

      // Test CategoriesTreeScreen search for '366'
      notifier.openNavScreen(WatadNavigationRegistry.findById('categories')!);
      await tester.pump();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText ==
                  'بحث بالكود الرقمي (مثال: 366) أو اسم التصنيف...',
        ),
        '366',
      );
      await tester.pump();
      expect(find.text('تكييفات'), findsWidgets);

      // Verify narrow floating MDI width (440x620) across all 4 screens
      await tester.binding.setSurfaceSize(const Size(440, 620));
      for (final screenId in ['warehouses', 'categories', 'units', 'brandsTags']) {
        notifier.openNavScreen(WatadNavigationRegistry.findById(screenId)!);
        await tester.pump();
      }
    },
  );

  test('Phase 2B-1: Numeric code generator and cross-unit barcode conflict detection', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(productsProvider.notifier);

    // 1. pureSequential never emits letters
    final seqCode = notifier.generateNextItemCode();
    expect(RegExp(r'^[0-9]+$').hasMatch(seqCode), isTrue);

    // 2. groupPrefixed never emits letters
    notifier.setCodeMode(ItemCodeGenerationMode.groupPrefixed);
    final grpCode = notifier.generateNextItemCode(categoryCode: '366');
    expect(RegExp(r'^[0-9]+$').hasMatch(grpCode), isTrue);
    expect(grpCode.startsWith('366'), isTrue);

    // 3. findBarcodeConflict catches base unit & carton unit barcodes
    final pieceConflict = notifier.findBarcodeConflict('6221001003');
    expect(pieceConflict, isNotNull);
    expect(pieceConflict!.productName, 'شيبسي عائلي 100 جم');

    final cartonConflict = notifier.findBarcodeConflict('6221001024');
    expect(cartonConflict, isNotNull);
    expect(cartonConflict!.unitId, 'uom_4');

    // Excluding self should return null
    expect(
      notifier.findBarcodeConflict('6221001024', excludeProductId: 'prod_1'),
      isNull,
    );
  });

  testWidgets(
    'Phase 2B-1: ProductsScreen flavor/carton search, QuickPeek, productEditor tab & 460x620',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = await pumpAuthenticatedApp(tester);
      final workspace = container.read(workspaceProvider.notifier);

      workspace.openModule(WatadModuleType.products);
      await tester.pump();
      expect(find.text('دليل الأصناف والمنتجات'), findsOneWidget);

      // Verify supplier column & thousands-comma formatting
      expect(find.text('العربي جروب (تورنيدو)'), findsOneWidget);
      expect(find.text('21,500.00 ج.م'), findsOneWidget);

      // Search by flavor label 'شطة'
      final searchField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText ==
                'بحث بالكود، الاسم، المورد، الباركود، أو النكهة...',
      );
      await tester.enterText(searchField, 'شطة');
      await tester.pump();
      expect(find.text('شيبسي عائلي 100 جم'), findsOneWidget);

      // Search by supplier name 'العربي'
      await tester.enterText(searchField, 'العربي');
      await tester.pump();
      expect(find.text('تكييف تورنيدو 1.5 حصان بارد'), findsOneWidget);

      // Search by carton barcode '6221001024'
      await tester.enterText(searchField, '6221001024');
      await tester.pump();
      expect(find.text('شيبسي عائلي 100 جم'), findsOneWidget);

      // Clear search and filter by supplier 'أرما للصناعات الغذائية (كريستال)'
      await tester.enterText(searchField, '');
      await tester.pump();
      container
          .read(productsProvider.notifier)
          .setSupplierFilter('أرما للصناعات الغذائية (كريستال)');
      await tester.pump();
      expect(find.text('زيت كريستال ذرة 1.6 لتر'), findsOneWidget);
      expect(find.text('عرض'), findsOneWidget);
      final promoOldPrice = tester.widget<Text>(find.text('175.00'));
      expect(promoOldPrice.style?.decoration, TextDecoration.lineThrough);

      // Reset supplier filter and test sortable header click
      container.read(productsProvider.notifier).setSupplierFilter(null);
      await tester.pump();
      await tester.tap(find.text('سعر البيع والهامش'));
      await tester.pump();

      // Click row -> opens ProductQuickPeekDrawer showing 4 costs & multi-flavor barcodes
      await tester.tap(find.text('شيبسي عائلي 100 جم'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('متوسط التكلفة'), findsOneWidget);
      expect(find.text('آخر تكلفة صافية'), findsOneWidget);
      expect(find.text('آخر طلبية'), findsOneWidget);
      expect(find.text('التكلفة القياسية'), findsOneWidget);
      expect(find.text('6221001001 • جبنة متبلة'), findsOneWidget);

      // Click 'تعديل في تبويب كامل' -> opens productEditor tab
      await tester.tap(find.text('تعديل في تبويب كامل'));
      await tester.pump();
      expect(
        container.read(workspaceProvider).activeTab?.screenId,
        'product_editor',
      );
      expect(
        container.read(workspaceProvider).activeTab?.entityId,
        'prod_1',
      );

      // Return to Products & test standard (1280x720) and narrow floating MDI width (480x620)
      workspace.openModule(WatadModuleType.products);
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(480, 620));
      await tester.pump();
    },
  );

  testWidgets(
    'Phase 2B-2: ProductEditorScreen Quick/Full sync, flavor barcodes, margin/rounding, non-raster image & 480x620',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = await pumpAuthenticatedApp(tester);
      final workspace = container.read(workspaceProvider.notifier);

      // 1. Open new ProductEditorScreen
      workspace.openProductEditorTab(titleOverride: 'صنف جديد');
      await tester.pump();
      expect(find.text('الأساسيات والهوية'), findsOneWidget);

      // Type Arabic name in Full Mode
      final nameField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'مثال: شيبسي عائلي 100 جم',
      );
      await tester.enterText(nameField, 'بسكويت أولكر شوكولاتة');
      await tester.pump();

      // Switch to Quick Mode -> name must persist
      await tester.tap(find.text('إدخال سريع'));
      await tester.pump();
      expect(find.text('بسكويت أولكر شوكولاتة'), findsWidgets);

      // Switch back to Full Mode -> name must still persist
      await tester.tap(find.text('الوضع الكامل'));
      await tester.pump();
      expect(find.text('بسكويت أولكر شوكولاتة'), findsWidgets);

      // 2. Tab 2: Units & Barcodes -> add flavor barcode & test duplicate conflict
      await tester.tap(find.text('الوحدات والباركود'));
      await tester.pump();

      final barcodeInput = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'امسح أو اكتب الباركود...',
      );
      final flavorInput = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'مثال: جبنة متبلة، شطة وليمون...',
      );

      // Duplicate barcode from prod_1 -> shows inline conflict error
      await tester.enterText(barcodeInput, '6221001001');
      await tester.tap(find.text('إضافة').last);
      await tester.pump();
      expect(find.textContaining('مستخدم مسبقاً في صنف'), findsOneWidget);

      // Valid flavor barcode -> added cleanly
      await tester.enterText(barcodeInput, '6229990001');
      await tester.enterText(flavorInput, 'شوكولاتة داكنة');
      await tester.tap(find.text('إضافة').last);
      await tester.pump();
      expect(find.text('6229990001'), findsWidgets);
      expect(find.text('شوكولاتة داكنة'), findsOneWidget);

      // 3. Tab 3: Pricing & Costs -> bidirectional margin & smart rounding
      await tester.tap(find.text('التكاليف والتسعير'));
      await tester.pump();

      // Enter opening cost 10.00 and margin 20.0 -> sale price = 12.50
      final costField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == '0.00',
      ).first;
      await tester.enterText(costField, '10');
      await tester.pump();

      final marginField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == '0.0',
      );
      await tester.enterText(marginField, '20');
      await tester.pump();
      expect(find.text('12.50'), findsWidgets);

      // Round to 1 ج.م -> 13.00
      await tester.tap(find.text('تقريب 1 ج.م'));
      await tester.pump();
      expect(find.text('13.00'), findsWidgets);

      // 4. Visit Tabs 4 & 5 and save -> appears in ProductsNotifier
      await tester.tap(find.text('المخزون والموردين'));
      await tester.pump();
      await tester.tap(find.text('ضوابط الكاشير'));
      await tester.pump();

      await tester.tap(find.text('حفظ الصنف (Ctrl+S)'));
      await tester.pump();
      expect(
        container
            .read(productsProvider)
            .products
            .any((p) => p.nameAr == 'بسكويت أولكر شوكولاتة'),
        isTrue,
      );

      // 5. Verify narrow floating MDI width (480x620) across all 5 tabs
      await tester.binding.setSurfaceSize(const Size(480, 620));
      for (final label in [
        'الأساسيات والهوية',
        'الوحدات والباركود',
        'التكاليف والتسعير',
        'المخزون والموردين',
        'ضوابط الكاشير',
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.pump();
        await tester.tap(find.text(label));
        await tester.pump();
      }
    },
  );

  testWidgets(
    'Phase 2B-2: ProductImageCard safely renders non-raster extensions without crashing',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: WatadThemeBuilder.build(const ThemeSettings()),
          home: Scaffold(
            body: ProductImageCard(
              imagePath: r'C:\temp\sample_logo.avif',
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('AVIF'), findsWidgets);
    },
  );
}
