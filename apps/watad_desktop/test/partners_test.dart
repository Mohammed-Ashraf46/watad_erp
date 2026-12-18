import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_desktop/features/auth/state/auth_controller.dart';
import 'package:watad_desktop/features/partners/models/partner_models.dart';
import 'package:watad_desktop/features/partners/providers/partner_groups_provider.dart';
import 'package:watad_desktop/features/partners/providers/partners_provider.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';
import 'package:watad_desktop/main.dart';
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

  test('Phase 3A: Partner target %, bonus & credit limit calculations', () {
    final partner = WatadPartner(
      id: 'test_p',
      code: '20999',
      role: PartnerRole.both,
      nameAr: 'شريك اختباري',
      rebateAgreement: const SupplierRebateAgreement(
        monthlyTarget: 100000,
        yearlyTarget: 1200000,
        targetBonusPercent: 3.0,
      ),
      allowCredit: true,
      creditLimit: 50000,
      receivableBalance: 60000,
      performance: const PartnerPerformanceStats(
        monthlyPurchases: 110000,
        yearlyPurchases: 1200000,
        monthlySales: 40000,
        yearlySales: 480000,
        monthlyTargetSales: 50000,
        yearlyTargetSales: 600000,
      ),
      updatedAt: DateTime(2026, 11, 29),
    );

    expect(partner.isSupplier, isTrue);
    expect(partner.isCustomer, isTrue);
    expect(partner.isDualRole, isTrue);
    expect(partner.monthlyPurchaseTargetPercent, closeTo(110.0, 0.01));
    expect(partner.yearlyPurchaseTargetPercent, closeTo(100.0, 0.01));
    expect(partner.estimatedYearlyBonusAmount, closeTo(36000.0, 0.01));
    expect(partner.monthlySalesTargetPercent, closeTo(80.0, 0.01));
    expect(partner.yearlySalesTargetPercent, closeTo(80.0, 0.01));
    expect(partner.creditUsagePercent, closeTo(120.0, 0.01));
    expect(partner.isOverCreditLimit, isTrue);
  });

  test('Phase 3A: PartnerGroupsNotifier CRUD, numeric search & safe delete', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final groupsNotifier = container.read(partnerGroupsProvider.notifier);
    final partnersNotifier = container.read(partnersProvider.notifier);

    // Search by numeric code
    final searchRes = groupsNotifier.search(
      PartnerGroupKind.supplierGroup,
      '101',
    );
    expect(searchRes.any((g) => g.id == 'sg_101'), isTrue);

    // Safe delete blocks parent with children
    expect(
      groupsNotifier.deleteGroup('sg_10', assignedPartnerCount: 0),
      isNotNull,
    );

    // Safe delete blocks group with assigned partners
    final assigned = partnersNotifier.countPartnersInGroup(
      'sg_101',
      PartnerGroupKind.supplierGroup,
    );
    expect(assigned, greaterThan(0));
    expect(
      groupsNotifier.deleteGroup('sg_101', assignedPartnerCount: assigned),
      isNotNull,
    );

    // Create & edit custom customer group, then delete safely
    expect(
      groupsNotifier.upsertGroup(
        const WatadPartnerGroup(
          id: '',
          code: '90',
          nameAr: 'عملاء تجريبي',
          kind: PartnerGroupKind.customerGroup,
        ),
      ),
      isNull,
    );
    final created = container
        .read(partnerGroupsProvider)
        .firstWhere(
          (g) => g.kind == PartnerGroupKind.customerGroup && g.code == '90',
        );
    expect(
      groupsNotifier.upsertGroup(created.copyWith(nameAr: 'عملاء تجريبي محدث')),
      isNull,
    );
    expect(
      groupsNotifier.byId(created.id)?.nameAr,
      'عملاء تجريبي محدث',
    );
    expect(
      groupsNotifier.deleteGroup(created.id, assignedPartnerCount: 0),
      isNull,
    );
  });

  testWidgets(
    'Phase 3A: Suppliers, Customers, Dual Role, QuickPeek, Tab Handoff & Responsive Widths',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = await pumpAuthenticatedApp(tester);
      final workspace = container.read(workspaceProvider.notifier);

      NavScreenItem findNav(String id) {
        for (final d in WatadNavigationRegistry.domains) {
          for (final g in d.groups) {
            for (final item in g.items) {
              if (item.id == id) return item;
            }
          }
        }
        throw StateError('Nav item $id not found');
      }

      // 1. Open Suppliers Directory -> dual partner appears with 'مورد وعميل'
      workspace.openNavScreen(findNav('suppliers'));
      await tester.pump();
      expect(find.text('دليل الموردين'), findsWidgets);
      expect(find.text('الفتح لتجارة الألبان والأجبان'), findsOneWidget);
      expect(find.text('مورد وعميل'), findsWidgets);

      // Tap supplier row -> PartnerQuickPeekDrawer shows extraDescription & targets
      await tester.tap(find.text('شيبسي مصر للصناعات الغذائية'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.text('سناكس ومقرمشات — توريد أسبوعي مباشر'),
        findsWidgets,
      );
      expect(find.text('التارجت الشهري'), findsOneWidget);
      expect(find.text('التارجت السنوي'), findsOneWidget);
      expect(find.text('الخصومات والتعاقد'), findsOneWidget);

      // Close QuickPeekDrawer, then click '+ إضافة مورد جديد' -> opens partnerEditor tab
      await tester.tap(find.byTooltip('إغلاق (Esc)'));
      await tester.pump();
      await tester.tap(find.text('+ إضافة مورد جديد'));
      await tester.pump();
      expect(
        container.read(workspaceProvider).activeTab?.screenId,
        'partner_editor',
      );
      expect(
        container.read(workspaceProvider).activeTab?.initialPartnerRole,
        PartnerRole.supplier,
      );

      // 2. Open Customers Directory -> dual partner & over-limit customer appear
      workspace.openNavScreen(findNav('customers'));
      await tester.pump();
      expect(find.text('دليل العملاء'), findsWidgets);
      expect(find.text('الفتح لتجارة الألبان والأجبان'), findsOneWidget);
      expect(find.text('مطاعم ومشويات الأصيل'), findsOneWidget);
      expect(find.text('تجاوز الحد'), findsWidgets);

      // Tap customer row -> PartnerQuickPeekDrawer shows extraDescription & performance
      await tester.tap(find.text('د. سارة عبد الله المنياوي'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('عميل VIP — طلبات منزلية أسبوعية'), findsWidgets);
      expect(find.text('أداء المبيعات والطلبات'), findsOneWidget);

      // Close QuickPeekDrawer, then click '+ إضافة عميل جديد' -> opens partnerEditor tab
      await tester.tap(find.byTooltip('إغلاق (Esc)'));
      await tester.pump();
      await tester.tap(find.text('+ إضافة عميل جديد'));
      await tester.pump();
      expect(
        container.read(workspaceProvider).activeTab?.screenId,
        'partner_editor',
      );
      expect(
        container.read(workspaceProvider).activeTab?.initialPartnerRole,
        PartnerRole.customer,
      );

      // 3. Test PartnerGroupsTreeScreen (Supplier & Customer) + responsive widths
      for (final navId in ['supplierGroups', 'customerGroups', 'suppliers', 'customers']) {
        workspace.openNavScreen(findNav(navId));
        await tester.pump();
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        await tester.pump();
        await tester.binding.setSurfaceSize(const Size(480, 620));
        await tester.pump();
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        await tester.pump();
      }
    },
  );

  testWidgets(
    'Phase 3B: PartnerEditorScreen dynamic role switch, Quick/Full sync, contacts/addresses, save & responsive widths',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = await pumpAuthenticatedApp(tester);
      final workspace = container.read(workspaceProvider.notifier);

      // 1. Open new partner as supplier -> supplier tab visible, customer & performance tabs hidden
      workspace.openPartnerEditorTab(initialRole: PartnerRole.supplier);
      await tester.pump();
      expect(find.text('التوريد والمناديب والخصومات'), findsOneWidget);
      expect(find.text('التسعير والائتمان والتوصيل'), findsNothing);
      expect(find.text('ملخص الأداء والتارجت'), findsNothing);

      // Type Name & Extra Description
      final nameField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'شركة النيل للتوريدات الغذائية',
      );
      await tester.enterText(nameField, 'شركة الوفاء للتجارة');
      await tester.pump();

      final descField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('موزع رسمي لمنطقة الدلتا') ?? false),
      );
      await tester.enterText(descField, 'توريد ألبان ومجمدات وتوزيع جملة');
      await tester.pump();

      // Switch role to 'مورد وعميل' -> reveals BOTH supplier & customer tabs while preserving fields
      await tester.tap(find.widgetWithText(ChoiceChip, 'مورد وعميل'));
      await tester.pump();
      expect(find.text('التوريد والمناديب والخصومات'), findsOneWidget);
      expect(find.text('التسعير والائتمان والتوصيل'), findsOneWidget);
      expect(find.text('شركة الوفاء للتجارة'), findsWidgets);

      // Switch to Quick Mode & back to Full Mode -> zero data loss
      await tester.tap(find.text('إدخال سريع'));
      await tester.pump();
      expect(find.text('شركة الوفاء للتجارة'), findsWidgets);
      await tester.tap(find.text('الوضع الكامل'));
      await tester.pump();
      expect(find.text('شركة الوفاء للتجارة'), findsWidgets);

      // Open Supplier tab and add a contact
      await tester.tap(find.text('التوريد والمناديب والخصومات'));
      await tester.pump();
      final contactNameField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'أحمد محمود',
      );
      await tester.ensureVisible(contactNameField);
      await tester.enterText(contactNameField, 'محمود صبري');
      await tester.pump();
      await tester.ensureVisible(find.text('+ إضافة'));
      await tester.tap(find.text('+ إضافة'));
      await tester.pump();
      expect(find.text('محمود صبري'), findsOneWidget);

      // Open Customer tab and add a delivery address
      await tester.tap(find.text('التسعير والائتمان والتوصيل'));
      await tester.pump();
      final areaField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'مدينة نصر',
      );
      await tester.ensureVisible(areaField);
      await tester.enterText(areaField, 'المعادي');
      await tester.pump();
      await tester.ensureVisible(find.text('+ إضافة عنوان'));
      await tester.tap(find.text('+ إضافة عنوان'));
      await tester.pump();
      expect(find.text('العنوان — المعادي'), findsOneWidget);

      // Save -> persists in PartnersNotifier & updates tab title
      await tester.tap(find.text('حفظ البيانات (Ctrl+S)'));
      await tester.pump();
      expect(
        container.read(partnersProvider).any((p) => p.nameAr == 'شركة الوفاء للتجارة'),
        isTrue,
      );
      expect(
        container.read(workspaceProvider).activeTab?.title,
        'تعديل: شركة الوفاء للتجارة',
      );

      // 2. Edit existing seeded supplier -> shows 'ملخص الأداء والتارجت'
      workspace.openPartnerEditorTab(
        partnerId: 'prt_sup_1',
        initialRole: PartnerRole.supplier,
        titleOverride: 'تعديل: شيبسي مصر للصناعات الغذائية',
      );
      await tester.pump();
      expect(find.text('ملخص الأداء والتارجت'), findsOneWidget);
      await tester.ensureVisible(find.text('ملخص الأداء والتارجت'));
      await tester.tap(find.text('ملخص الأداء والتارجت'), warnIfMissed: false);
      await tester.pump();
      expect(find.text('التارجت الشهري'), findsOneWidget);
      expect(find.text('التارجت السنوي'), findsOneWidget);

      // 3. Test responsive widths (1280x720 and 480x620) across tabs
      for (final tabName in [
        'الهوية والتصنيف والوصف',
        'التوريد والمناديب والخصومات',
        'المالية والضرائب والبنوك',
        'ملخص الأداء والتارجت',
      ]) {
        await tester.ensureVisible(find.text(tabName));
        await tester.tap(find.text(tabName), warnIfMissed: false);
        await tester.pump();
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        await tester.pump();
        await tester.binding.setSurfaceSize(const Size(480, 620));
        await tester.pump();
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        await tester.pump();
      }
    },
  );
}
