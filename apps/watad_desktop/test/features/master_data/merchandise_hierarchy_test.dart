import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';
import 'package:watad_desktop/features/auth/state/auth_controller.dart';
import 'package:watad_desktop/features/master_data/models/master_data_models.dart';
import 'package:watad_desktop/features/master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import 'package:watad_desktop/features/master_data/presentation/widgets/watad_merchandise_picker.dart';
import 'package:watad_desktop/features/master_data/providers/categories_provider.dart';
import 'package:watad_desktop/features/master_data/utils/merchandise_hierarchy_resolver.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/purchasing/presentation/widgets/product_advanced_search_dialog.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';
import 'package:watad_desktop/main.dart';
import 'package:watad_desktop/src/workspace/workspace_notifier.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  test(
    'MerchandiseHierarchyResolver: resolvePath, findGroupByCode, Subtree Roll-Up & inheritance',
    () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final resolver = container.read(merchandiseHierarchyProvider);

      // 1. resolvePath for Level 3 Group cat_366
      final path = resolver.resolvePath('cat_366');
      expect(path.isCompleteLeaf, isTrue);
      expect(path.sector?.id, 'cat_02');
      expect(path.department?.id, 'cat_0201');
      expect(path.group?.id, 'cat_366');
      expect(path.fullBreadcrumb, 'أجهزة كهربائية ومنزلية › أجهزة تكييف وتبريد › تكييفات');

      // 2. findGroupByCode('366') reverse auto-fill
      final byCode = resolver.findGroupByCode('366');
      expect(byCode, isNotNull);
      expect(byCode!.id, 'cat_366');
      final byCodePath = resolver.resolvePath(byCode.id);
      expect(byCodePath.sector?.code, '02');
      expect(byCodePath.department?.code, '0201');

      // 3. Subtree Roll-Up matching
      // Sector 01 covers both cat_101 (dept 0101) and cat_215 (dept 0102)
      expect(
        resolver.matchesFilter(
          productCategoryId: 'cat_101',
          sectorId: 'cat_01',
        ),
        isTrue,
      );
      expect(
        resolver.matchesFilter(
          productCategoryId: 'cat_215',
          sectorId: 'cat_01',
        ),
        isTrue,
      );
      expect(
        resolver.matchesFilter(
          productCategoryId: 'cat_366',
          sectorId: 'cat_01',
        ),
        isFalse,
      );

      // Department 0101 matches cat_101, excludes cat_215 (dept 0102)
      expect(
        resolver.matchesFilter(
          productCategoryId: 'cat_101',
          sectorId: 'cat_01',
          departmentId: 'cat_0101',
        ),
        isTrue,
      );
      expect(
        resolver.matchesFilter(
          productCategoryId: 'cat_215',
          sectorId: 'cat_01',
          departmentId: 'cat_0101',
        ),
        isFalse,
      );

      // Group cat_104 matches strictly cat_104
      expect(
        resolver.matchesFilter(
          productCategoryId: 'cat_104',
          groupId: 'cat_104',
        ),
        isTrue,
      );
      expect(
        resolver.matchesFilter(
          productCategoryId: 'cat_101',
          groupId: 'cat_104',
        ),
        isFalse,
      );

      // 4. Inheritance cascade
      final inherited = resolver.resolveInheritedDefaults('cat_104');
      expect(inherited.sectorNature, WatadSectorNature.food);
      expect(inherited.defaultVatPercent, 0.0);
      expect(inherited.targetMarginPercent, 18.0);
    },
  );

  testWidgets(
    'WatadMerchandisePicker: cascading dropdowns, code 366 reverse auto-fill & inline + quick add',
    (tester) async {
      String? selectedGroupId;
      ResolvedMerchandisePath? selectedPath;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: WatadThemeBuilder.build(const ThemeSettings()),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: WatadMerchandisePicker(
                    selectedCategoryId: null,
                    onGroupSelected: (gid, path) {
                      selectedGroupId = gid;
                      selectedPath = path;
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // Type 366 in Quick Group Code field & press Enter
      final codeField = find.widgetWithText(
        TextField,
        'اكتب كود المجموعة مثل 101 أو 366 واضغط Enter',
      );
      await tester.enterText(codeField, '366');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(selectedGroupId, 'cat_366');
      expect(selectedPath?.sector?.id, 'cat_02');
      expect(selectedPath?.department?.id, 'cat_0201');
      expect(
        find.text('أجهزة كهربائية ومنزلية › أجهزة تكييف وتبريد › تكييفات'),
        findsOneWidget,
      );

      // Inline + quick add under chosen department (0201)
      await tester.tap(find.byTooltip('إضافة مجموعة جديدة تحت القسم'));
      await tester.pump();

      await tester.enterText(
        find.widgetWithText(TextField, 'مثال: 118'),
        '367',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'مثال: بسكويت وكيك'),
        'مراوح ومبردات',
      );
      await tester.tap(find.text('حفظ وإضافة'));
      await tester.pump();

      expect(selectedPath?.group?.code, '367');
      expect(selectedPath?.group?.nameAr, 'مراوح ومبردات');
      expect(selectedPath?.department?.id, 'cat_0201');
    },
  );

  testWidgets(
    'ProductEditorScreen validates Level 3 Group, and ProductsScreen + ProductAdvancedSearchDialog render at 1280x720',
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

      // 1. ProductsScreen renders WatadMerchandiseFilterBar with zero overflow
      final productsNav = WatadNavigationRegistry.findById('products_card')!;
      container.read(workspaceProvider.notifier).openNavScreen(productsNav);
      await tester.pump();

      expect(find.byType(WatadMerchandiseFilterBar), findsOneWidget);

      // 2. ProductEditorScreen blocks saving when only Sector is picked without Group
      container.read(workspaceProvider.notifier).openProductEditorTab();
      await tester.pump();

      await tester.enterText(
        find.widgetWithText(TextField, 'مثال: شيبسي عائلي 100 جم'),
        'صنف اختبار هرمي',
      );
      // Select Sector '02' without picking a Group
      await tester.tap(find.text('01 — هايبر ماركت'));
      await tester.pump();
      await tester.tap(find.text('02 — أجهزة كهربائية ومنزلية').last);
      await tester.pump();

      final beforeCount = container.read(productsProvider).products.length;
      await tester.tap(find.text('حفظ الصنف (Ctrl+S)'));
      await tester.pump();
      expect(container.read(productsProvider).products.length, beforeCount);
      expect(
        find.text('يرجى تحديد المجموعة (المستوى الثالث) لإتمام تصنيف الصنف.'),
        findsWidgets,
      );

      // Now pick Group 366 via Quick Group Code -> save succeeds
      final quickCode = find.widgetWithText(
        TextField,
        'اكتب كود المجموعة مثل 101 أو 366 واضغط Enter',
      );
      await tester.enterText(quickCode, '366');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      await tester.tap(find.text('حفظ الصنف (Ctrl+S)'));
      await tester.pump();
      expect(container.read(productsProvider).products.length, beforeCount + 1);

      // 3. ProductAdvancedSearchDialog renders with WatadMerchandiseFilterBar at 1280x720
      final ctx = tester.element(find.byType(Scaffold).first);
      showDialog<void>(
        context: ctx,
        builder: (_) => const ProductAdvancedSearchDialog(warehouseId: 'wh_2'),
      );
      await tester.pump();
      expect(find.byType(ProductAdvancedSearchDialog), findsOneWidget);
      expect(find.byType(WatadMerchandiseFilterBar), findsWidgets);
    },
  );
}
