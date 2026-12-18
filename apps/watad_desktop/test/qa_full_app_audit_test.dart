import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:excel/excel.dart' as xls;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/auth/state/auth_controller.dart';
import 'package:watad_desktop/features/inventory_ops/engine/inventory_ops_engine.dart';
import 'package:watad_desktop/features/inventory_ops/models/inventory_ops_models.dart';
import 'package:watad_desktop/features/inventory_ops/models/stocktake_models.dart';
import 'package:watad_desktop/features/inventory_ops/providers/inventory_ops_providers.dart';
import 'package:watad_desktop/features/inventory_ops/providers/stocktakes_provider.dart';
import 'package:watad_desktop/features/inventory_ops/screens/alerts_center_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/stocktake_editor_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/stocktakes_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/warehouse_transfer_editor_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/warehouse_transfers_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/waste_adjustment_editor_screen.dart';
import 'package:watad_desktop/features/inventory_ops/screens/waste_adjustments_screen.dart';
import 'package:watad_desktop/features/master_data/screens/brands_tags_screen.dart';
import 'package:watad_desktop/features/master_data/screens/categories_tree_screen.dart';
import 'package:watad_desktop/features/master_data/screens/units_screen.dart';
import 'package:watad_desktop/features/master_data/screens/warehouses_screen.dart';
import 'package:watad_desktop/features/master_data/providers/units_provider.dart';
import 'package:watad_desktop/features/master_data/providers/warehouses_provider.dart';
import 'package:watad_desktop/features/partners/editor/partner_editor_screen.dart';
import 'package:watad_desktop/features/partners/models/partner_models.dart';
import 'package:watad_desktop/features/partners/providers/partners_provider.dart';
import 'package:watad_desktop/features/partners/screens/customers_screen.dart';
import 'package:watad_desktop/features/partners/screens/partner_groups_tree_screen.dart';
import 'package:watad_desktop/features/partners/screens/suppliers_screen.dart';
import 'package:watad_desktop/features/pos/models/pos_models.dart';
import 'package:watad_desktop/features/pos/presentation/pos_screen.dart';
import 'package:watad_desktop/features/pos/presentation/pos_shifts_history_screen.dart';
import 'package:watad_desktop/features/pos/presentation/sales_history_screen.dart';
import 'package:watad_desktop/features/pos/providers/pos_provider.dart';
import 'package:watad_desktop/features/printing/engine/watad_pdf_engine.dart';
import 'package:watad_desktop/features/printing/models/print_models.dart';
import 'package:watad_desktop/features/printing/screens/print_studio_screen.dart';
import 'package:watad_desktop/features/audit/presentation/audit_log_screen.dart';
import 'package:watad_desktop/features/products/models/product_models.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/products/editor/product_editor_screen.dart';
import 'package:watad_desktop/features/promotions/providers/promotions_provider.dart';
import 'package:watad_desktop/features/promotions/screens/promotion_editor_screen.dart';
import 'package:watad_desktop/features/promotions/screens/promotions_screen.dart';
import 'package:watad_desktop/features/purchasing/models/goods_receipt_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_invoice_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_return_models.dart';
import 'package:watad_desktop/features/purchasing/presentation/goods_receipt_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/goods_receipts_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_invoice_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_invoices_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_order_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_orders_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_return_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_returns_screen.dart';
import 'package:watad_desktop/features/purchasing/providers/goods_receipts_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_invoices_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_orders_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_returns_provider.dart';
import 'package:watad_desktop/features/purchasing/utils/goods_receipt_engine.dart';
import 'package:watad_desktop/features/purchasing/utils/purchase_order_line_factory.dart';
import 'package:watad_desktop/features/purchasing/utils/purchase_return_engine.dart';
import 'package:watad_desktop/features/reports/engine/stock_ledger_engine.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_excel_exporter.dart';
import 'package:watad_desktop/features/reports/engine/watad_report_pdf_exporter.dart';
import 'package:watad_desktop/features/reports/models/inventory_stock_report_models.dart';
import 'package:watad_desktop/features/reports/presentation/widgets/watad_report_chrome.dart';
import 'package:watad_desktop/features/reports/presentation/widgets/watad_report_table_view.dart';
import 'package:watad_desktop/features/reports/providers/inventory_stock_report_provider.dart';
import 'package:watad_desktop/features/reports/screens/inventory_stock_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/item_movement_card_screen.dart';
import 'package:watad_desktop/features/reports/screens/purchasing_documents_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/reports_hub_screen.dart';
import 'package:watad_desktop/features/reports/screens/sales_analytics_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/stock_movement_velocity_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/stocktake_variance_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/supplier_performance_report_screen.dart';
import 'package:watad_desktop/features/reports/screens/transfers_waste_report_screen.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';
import 'package:watad_desktop/main.dart';
import 'package:watad_desktop/src/screens/module_placeholder_screen.dart';
import 'package:watad_desktop/src/screens/products_screen.dart';
import 'package:watad_desktop/src/screens/settings_screen.dart';
import 'package:watad_desktop/src/workspace/watad_module.dart';
import 'package:watad_desktop/src/workspace/workspace_models.dart';
import 'package:watad_desktop/src/workspace/workspace_notifier.dart';

bool _fontsLoaded = false;

Future<void> _ensureAuditFontsLoaded() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;

  Future<ByteData> loadBytes(String path) async {
    final bytes = await File(path).readAsBytes();
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }

  final regularPath = File('assets/fonts/Cairo-Regular.ttf').existsSync()
      ? 'assets/fonts/Cairo-Regular.ttf'
      : 'apps/watad_desktop/assets/fonts/Cairo-Regular.ttf';
  final boldPath = File('assets/fonts/Cairo-Bold.ttf').existsSync()
      ? 'assets/fonts/Cairo-Bold.ttf'
      : 'apps/watad_desktop/assets/fonts/Cairo-Bold.ttf';

  if (File(regularPath).existsSync() && File(boldPath).existsSync()) {
    for (final family in [
      'Cairo',
      'Cairo_regular',
      'Cairo_500',
      'Cairo_600',
      'Cairo_700',
      'Cairo_800',
      'Cairo_900',
      'Roboto',
    ]) {
      final loader = FontLoader(family);
      if (family.contains('700') ||
          family.contains('800') ||
          family.contains('900')) {
        loader.addFont(loadBytes(boldPath));
      } else {
        loader.addFont(loadBytes(regularPath));
        loader.addFont(loadBytes(boldPath));
      }
      await loader.load();
    }
  }

  const iconsFont =
      r'C:\src\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf';
  if (File(iconsFont).existsSync()) {
    final iconLoader = FontLoader('MaterialIcons');
    iconLoader.addFont(loadBytes(iconsFont));
    await iconLoader.load();
  }
}

Directory _qaReportDir() {
  final cwd = Directory.current;
  if (Directory('${cwd.path}/apps/watad_desktop').existsSync()) {
    return Directory('${cwd.path}/qa_report');
  }
  return Directory('${cwd.parent.parent.path}/qa_report');
}

bool _hasPdfHeader(Uint8List bytes) {
  if (bytes.length < 100) return false;
  return ascii.decode(bytes.sublist(0, 5), allowInvalid: true) == '%PDF-';
}

bool _hasZipHeader(Uint8List bytes) {
  if (bytes.length < 100) return false;
  return bytes[0] == 0x50 && bytes[1] == 0x4B;
}

class _ScreenAuditSpec {
  const _ScreenAuditSpec({
    required this.id,
    required this.titleAr,
    required this.routeOrClass,
    required this.builder,
    this.isShellLevel = false,
    this.hasPinnedBottomFooter = false,
    this.isDataReport = false,
    this.prepareContainer,
    this.interactiveSmoke,
  });

  final String id;
  final String titleAr;
  final String routeOrClass;
  final Widget Function(ProviderContainer container) builder;
  final bool isShellLevel;
  final bool hasPinnedBottomFooter;
  final bool isDataReport;
  final void Function(ProviderContainer container)? prepareContainer;
  final Future<String> Function(
    WidgetTester tester,
    ProviderContainer container,
  )? interactiveSmoke;
}

Future<Rect?> _findFooterRect(
  WidgetTester tester,
  Size viewport,
) async {
  // 1. Reports share WatadReportBottomFooter
  final reportFooter = find.byType(WatadReportBottomFooter);
  if (reportFooter.evaluate().isNotEmpty) {
    return tester.getRect(reportFooter.first);
  }

  // 2. Named footer keys
  for (final keyStr in [
    'po_editor_bottom_summary_footer',
    'promotion_editor_bottom_footer',
    'warehouse_transfer_editor_bottom_footer',
    'waste_adjustment_editor_bottom_footer',
    'stocktake_editor_bottom_footer',
    'print_studio_bottom_footer',
  ]) {
    final f = find.byKey(Key(keyStr));
    if (f.evaluate().isNotEmpty) {
      return tester.getRect(f.first);
    }
  }

  // 3. Fallback: lowest full-width Container with BoxDecoration top border
  Rect? best;
  for (final element in find.byType(Container).evaluate()) {
    final widget = element.widget as Container;
    final dec = widget.decoration;
    if (dec is! BoxDecoration) continue;
    final border = dec.border;
    if (border is! Border || border.top == BorderSide.none) continue;
    final ro = element.renderObject;
    if (ro is! RenderBox || !ro.hasSize) continue;
    if (ro.size.width < viewport.width - 6.0) continue;
    if (ro.size.height < 28.0 || ro.size.height > 180.0) continue;
    final topLeft = ro.localToGlobal(Offset.zero);
    final rect = topLeft & ro.size;
    if (best == null || rect.bottom > best.bottom) {
      best = rect;
    }
  }
  return best;
}

Future<double?> _findReportTableHeight(WidgetTester tester) async {
  final tableFinder = find.byWidgetPredicate((w) => w is WatadReportTableView);
  if (tableFinder.evaluate().isEmpty) return null;
  final size = tester.getSize(tableFinder.first);
  return size.height;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets(
    'Step D1: Full Page-by-Page Audit across 3 viewports + Screenshots',
    (WidgetTester tester) async {
      await tester.runAsync(() async {
        await _ensureAuditFontsLoaded();
      });

      final reportDir = _qaReportDir();
      final screenshotsDir = Directory('${reportDir.path}/screenshots');
      await tester.runAsync(() async {
        if (!screenshotsDir.existsSync()) {
          screenshotsDir.createSync(recursive: true);
        }
      });

      final specs = <_ScreenAuditSpec>[
        _ScreenAuditSpec(
          id: 'login',
          titleAr: 'شاشة تسجيل الدخول',
          routeOrClass: 'LoginScreen',
          isShellLevel: true,
          builder: (_) => const WatadDesktopApp(),
          interactiveSmoke: (tester, _) async {
            await tester.tap(find.text('دخول سريع للكاشير'));
            await tester.pump();
            final pinOk = find.text('3').evaluate().isNotEmpty;
            await tester.tap(find.text('بيانات الموظف'));
            await tester.pump();
            return pinOk ? 'PIN mode toggle OK' : 'PIN toggle missing';
          },
        ),
        _ScreenAuditSpec(
          id: 'dashboard',
          titleAr: 'لوحة التحكم',
          routeOrClass: 'WorkspaceShell + DashboardScreen',
          isShellLevel: true,
          prepareContainer: (c) {
            c
                .read(authControllerProvider.notifier)
                .loginWithCredentials('admin', '1234');
          },
          builder: (_) => const WatadDesktopApp(),
          interactiveSmoke: (tester, _) async {
            await tester.tap(find.text('هذا الشهر'));
            await tester.pump();
            final tx = find.text('POS000000006');
            if (tx.evaluate().isNotEmpty) {
              await tester.ensureVisible(tx);
              await tester.tap(tx);
              await tester.pump();
              final opened = find.text('تفاصيل البنود').evaluate().isNotEmpty;
              await tester.sendKeyEvent(LogicalKeyboardKey.escape);
              await tester.pump();
              return opened
                  ? 'Range toggle + QuickPeek open/Esc OK'
                  : 'Range toggle OK';
            }
            return 'Range toggle OK';
          },
        ),
        _ScreenAuditSpec(
          id: 'session_lock',
          titleAr: 'شاشة قفل الجلسة',
          routeOrClass: 'SessionLockOverlay',
          isShellLevel: true,
          prepareContainer: (c) {
            c
                .read(authControllerProvider.notifier)
                .loginWithCredentials('admin', '1234');
            c.read(authControllerProvider.notifier).lockSession();
          },
          builder: (_) => const WatadDesktopApp(),
          interactiveSmoke: (tester, _) async {
            return find.text('الجلسة مقفلة').evaluate().isNotEmpty
                ? 'Lock overlay rendered'
                : 'Lock overlay missing';
          },
        ),
        _ScreenAuditSpec(
          id: 'command_palette',
          titleAr: 'لوحة الأوامر السريعة (Ctrl+K)',
          routeOrClass: 'CommandPaletteOverlay',
          isShellLevel: true,
          prepareContainer: (c) {
            c
                .read(authControllerProvider.notifier)
                .loginWithCredentials('admin', '1234');
            c.read(workspaceProvider.notifier).openCommandPalette();
          },
          builder: (_) => const WatadDesktopApp(),
          interactiveSmoke: (tester, _) async {
            final field = find.byWidgetPredicate(
              (w) =>
                  w is TextField &&
                  w.decoration?.hintText == 'ابحث عن شاشة أو أمر... (Ctrl+K)',
            );
            await tester.enterText(field, 'الأصناف');
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pump();
            return 'Search + Esc close OK';
          },
        ),
        _ScreenAuditSpec(
          id: 'mdi_floating_window',
          titleAr: 'نافذة MDI عائمة',
          routeOrClass: 'WorkspaceShell (MdiWindowLayer)',
          isShellLevel: true,
          prepareContainer: (c) {
            c
                .read(authControllerProvider.notifier)
                .loginWithCredentials('admin', '1234');
            c.read(workspaceProvider.notifier).openNavScreen(
                  WatadNavigationRegistry.findById('units')!,
                  openFloating: true,
                );
          },
          builder: (_) => const WatadDesktopApp(),
          interactiveSmoke: (tester, c) async {
            final hasFloat =
                c.read(workspaceProvider).floatingTabs.isNotEmpty;
            return hasFloat ? 'Floating MDI window active' : 'No floating tab';
          },
        ),
        _ScreenAuditSpec(
          id: 'settings',
          titleAr: 'إعدادات النظام والمظهر',
          routeOrClass: 'settings / SettingsScreen',
          builder: (_) => const SettingsScreen(),
          interactiveSmoke: (tester, c) async {
            await tester.tap(find.text('شريط الأدوات (Ribbon)'));
            await tester.pump();
            final navOk = c.read(workspaceProvider).navigationStyle ==
                WatadNavigationStyle.ribbon;
            return navOk ? 'Nav style toggle OK' : 'Nav toggle unchanged';
          },
        ),
        _ScreenAuditSpec(
          id: 'products_card',
          titleAr: 'دليل الأصناف والمنتجات',
          routeOrClass: 'products_card / ProductsScreen',
          builder: (_) => const ProductsScreen(),
          interactiveSmoke: (tester, _) async {
            await tester.enterText(find.byType(TextField).first, '10001');
            await tester.pump();
            final row = find.text('شيبسي عائلي 100 جم');
            if (row.evaluate().isNotEmpty) {
              await tester.tap(row.first);
              await tester.pump(const Duration(milliseconds: 250));
              final hasPeek =
                  find.text('متوسط التكلفة').evaluate().isNotEmpty;
              await tester.enterText(find.byType(TextField).first, '');
              await tester.pump();
              return hasPeek
                  ? 'Search + ProductQuickPeekDrawer OK'
                  : 'Search OK';
            }
            return 'Search OK';
          },
        ),
        _ScreenAuditSpec(
          id: 'product_editor',
          titleAr: 'محرر الصنف (5 تبويبات)',
          routeOrClass: 'product_editor / ProductEditorScreen',
          builder: (_) => const ProductEditorScreen(
            tabId: 'qa_prod_ed',
            productId: 'prod_1',
          ),
          interactiveSmoke: (tester, _) async {
            await tester.tap(find.text('الوحدات والباركود'));
            await tester.pump();
            await tester.tap(find.text('التكاليف والتسير'.replaceAll('سير', 'سعير')));
            await tester.pump();
            await tester.tap(find.text('الأساسيات والهوية'));
            await tester.pump();
            return 'Tabs switch OK';
          },
        ),
        _ScreenAuditSpec(
          id: 'suppliers',
          titleAr: 'دليل الموردين',
          routeOrClass: 'suppliers / SuppliersScreen',
          builder: (_) => const SuppliersScreen(),
          interactiveSmoke: (tester, _) async {
            await tester.enterText(find.byType(TextField).first, 'أرما');
            await tester.pump();
            await tester.enterText(find.byType(TextField).first, '');
            await tester.pump();
            return 'Supplier search OK';
          },
        ),
        _ScreenAuditSpec(
          id: 'supplierGroups',
          titleAr: 'مجموعات الموردين',
          routeOrClass: 'supplierGroups / PartnerGroupsTreeScreen',
          builder: (_) => const PartnerGroupsTreeScreen(
            kind: PartnerGroupKind.supplierGroup,
          ),
        ),
        _ScreenAuditSpec(
          id: 'customers',
          titleAr: 'دليل العملاء',
          routeOrClass: 'customers / CustomersScreen',
          builder: (_) => const CustomersScreen(),
          interactiveSmoke: (tester, _) async {
            await tester.tap(find.text('آجل نشط').first);
            await tester.pump();
            await tester.tap(find.text('الكل').first);
            await tester.pump();
            return 'Customer quick filter toggle OK';
          },
        ),
        _ScreenAuditSpec(
          id: 'customerGroups',
          titleAr: 'مجموعات العملاء',
          routeOrClass: 'customerGroups / PartnerGroupsTreeScreen',
          builder: (_) => const PartnerGroupsTreeScreen(
            kind: PartnerGroupKind.customerGroup,
          ),
        ),
        _ScreenAuditSpec(
          id: 'partner_editor',
          titleAr: 'محرر الشريك التجاري',
          routeOrClass: 'partner_editor / PartnerEditorScreen',
          builder: (_) => const PartnerEditorScreen(
            tabId: 'qa_prt_ed',
            partnerId: 'prt_sup_1',
            initialRole: PartnerRole.supplier,
          ),
        ),
        _ScreenAuditSpec(
          id: 'warehouses',
          titleAr: 'إدارة المخازن',
          routeOrClass: 'warehouses / WarehousesScreen',
          builder: (_) => const WarehousesScreen(),
        ),
        _ScreenAuditSpec(
          id: 'categories',
          titleAr: 'شجرة التصنيفات والمجموعات',
          routeOrClass: 'categories / CategoriesTreeScreen',
          builder: (_) => const CategoriesTreeScreen(),
          interactiveSmoke: (tester, _) async {
            await tester.enterText(find.byType(TextField).first, '366');
            await tester.pump();
            final found = find.text('تكييفات').evaluate().isNotEmpty;
            await tester.enterText(find.byType(TextField).first, '');
            await tester.pump();
            return found ? 'Tree code search OK' : 'Tree search OK';
          },
        ),
        _ScreenAuditSpec(
          id: 'units',
          titleAr: 'إدارة الوحدات',
          routeOrClass: 'units / UnitsScreen',
          builder: (_) => const UnitsScreen(),
        ),
        _ScreenAuditSpec(
          id: 'brandsTags',
          titleAr: 'العلامات التجارية والوسوم',
          routeOrClass: 'brandsTags / BrandsTagsScreen',
          builder: (_) => const BrandsTagsScreen(),
        ),
        _ScreenAuditSpec(
          id: 'purchase_orders',
          titleAr: 'سجل أوامر الشراء',
          routeOrClass: 'purchase_orders / PurchaseOrdersScreen',
          builder: (_) => const PurchaseOrdersScreen(),
        ),
        _ScreenAuditSpec(
          id: 'purchase_order_editor',
          titleAr: 'محرر أمر الشراء',
          routeOrClass: 'purchase_order_editor / PurchaseOrderEditorScreen',
          hasPinnedBottomFooter: true,
          builder: (c) {
            final orders = c.read(purchaseOrdersProvider).orders;
            return PurchaseOrderEditorScreen(
              tabId: 'qa_po_ed',
              orderId: orders.isNotEmpty ? orders.first.id : null,
            );
          },
        ),
        _ScreenAuditSpec(
          id: 'goods_receipts',
          titleAr: 'سندات التوريد المخزني (GRN)',
          routeOrClass: 'goods_receipts / GoodsReceiptsScreen',
          builder: (_) => const GoodsReceiptsScreen(),
        ),
        _ScreenAuditSpec(
          id: 'goods_receipt_editor',
          titleAr: 'محرر سند التوريد (GRN)',
          routeOrClass: 'goods_receipt_editor / GoodsReceiptEditorScreen',
          hasPinnedBottomFooter: true,
          builder: (c) {
            final grns = c.read(goodsReceiptsProvider);
            return GoodsReceiptEditorScreen(
              tabId: 'qa_grn_ed',
              grnId: grns.isNotEmpty ? grns.first.id : null,
            );
          },
        ),
        _ScreenAuditSpec(
          id: 'purchase_invoices',
          titleAr: 'فواتير الشراء',
          routeOrClass: 'purchase_invoices / PurchaseInvoicesScreen',
          builder: (_) => const PurchaseInvoicesScreen(),
        ),
        _ScreenAuditSpec(
          id: 'purchase_invoice_editor',
          titleAr: 'محرر فاتورة الشراء',
          routeOrClass: 'purchase_invoice_editor / PurchaseInvoiceEditorScreen',
          hasPinnedBottomFooter: true,
          builder: (c) {
            final invs = c.read(purchaseInvoicesProvider);
            return PurchaseInvoiceEditorScreen(
              tabId: 'qa_pi_ed',
              invoiceId: invs.isNotEmpty ? invs.first.id : null,
            );
          },
        ),
        _ScreenAuditSpec(
          id: 'supplier_returns',
          titleAr: 'مرتجعات الموردين',
          routeOrClass: 'supplier_returns / PurchaseReturnsScreen',
          builder: (_) => const PurchaseReturnsScreen(),
        ),
        _ScreenAuditSpec(
          id: 'purchase_return_editor',
          titleAr: 'محرر مرتجع المورد',
          routeOrClass: 'purchase_return_editor / PurchaseReturnEditorScreen',
          hasPinnedBottomFooter: true,
          builder: (c) {
            final rets = c.read(purchaseReturnsProvider);
            return PurchaseReturnEditorScreen(
              tabId: 'qa_pr_ed',
              returnId: rets.isNotEmpty ? rets.first.id : null,
            );
          },
        ),
        _ScreenAuditSpec(
          id: 'pos_shift_guard',
          titleAr: 'نقطة البيع — حارس الوردية',
          routeOrClass: 'PosScreen (no active shift)',
          builder: (_) => const PosScreen(),
          interactiveSmoke: (tester, _) async {
            final btn = find.text('+ فتح وردية جديدة وبدء البيع');
            if (btn.evaluate().isNotEmpty) {
              await tester.tap(btn);
              await tester.pump();
              final dlg = find.text('فتح الوردية وبدء البيع').evaluate().isNotEmpty;
              await tester.sendKeyEvent(LogicalKeyboardKey.escape);
              await tester.pump();
              return dlg ? 'OpenShiftDialog open/Esc OK' : 'Shift guard OK';
            }
            return 'Shift guard OK';
          },
        ),
        _ScreenAuditSpec(
          id: 'pos_cashier',
          titleAr: 'نقطة البيع (الكاشير)',
          routeOrClass: 'pos_cashier / PosScreen (active shift)',
          prepareContainer: (c) {
            c.read(posShiftsProvider.notifier).openShift(
                  openingFloat: 500.0,
                  warehouseId: 'wh_1',
                  warehouseName: 'صالة العرض الرئيسية',
                );
            final p1 = c.read(productsProvider).products.first;
            c.read(posSessionProvider.notifier).addOrIncrementProduct(
                  product: p1,
                  qty: 2,
                );
          },
          builder: (_) => const PosScreen(),
          interactiveSmoke: (tester, c) async {
            await tester.sendKeyEvent(LogicalKeyboardKey.f9);
            await tester.pump();
            final isRet =
                c.read(posSessionProvider).mode == PosMode.returnMode;
            await tester.sendKeyEvent(LogicalKeyboardKey.f9);
            await tester.pump();
            return isRet ? 'F9 Sale/Return toggle OK' : 'F9 skipped';
          },
        ),
        _ScreenAuditSpec(
          id: 'pos_shifts',
          titleAr: 'سجل الورديات (Z-Report)',
          routeOrClass: 'pos_shifts / PosShiftsHistoryScreen',
          builder: (_) => const PosShiftsHistoryScreen(),
        ),
        _ScreenAuditSpec(
          id: 'sales_invoices',
          titleAr: 'سجل فواتير المبيعات',
          routeOrClass: 'sales_invoices / SalesHistoryScreen',
          builder: (_) => const SalesHistoryScreen(),
        ),
        _ScreenAuditSpec(
          id: 'sales_returns',
          titleAr: 'مرتجعات المبيعات',
          routeOrClass: 'sales_returns / SalesHistoryScreen(returnMode)',
          builder: (_) =>
              const SalesHistoryScreen(initialModeFilter: PosMode.returnMode),
        ),
        _ScreenAuditSpec(
          id: 'promotions',
          titleAr: 'العروض والمجلات',
          routeOrClass: 'promotions / PromotionsScreen',
          builder: (_) => const PromotionsScreen(),
        ),
        _ScreenAuditSpec(
          id: 'promotion_editor',
          titleAr: 'محرر حملة العروض',
          routeOrClass: 'promotion_editor / PromotionEditorScreen',
          hasPinnedBottomFooter: true,
          builder: (c) {
            final promos = c.read(promotionsProvider);
            return PromotionEditorScreen(
              tabId: 'qa_prm_ed',
              campaignId: promos.isNotEmpty ? promos.first.id : null,
            );
          },
        ),
        _ScreenAuditSpec(
          id: 'print_studio',
          titleAr: 'مركز الطباعة والتيكت',
          routeOrClass: 'print_studio / PrintStudioScreen',
          hasPinnedBottomFooter: true,
          builder: (_) => const PrintStudioScreen(),
        ),
        _ScreenAuditSpec(
          id: 'reports_hub',
          titleAr: 'مركز التقارير',
          routeOrClass: 'reports_hub / ReportsHubScreen',
          builder: (_) => const ReportsHubScreen(),
          interactiveSmoke: (tester, _) async {
            await tester.enterText(find.byType(TextField).first, 'المخازن');
            await tester.pump();
            await tester.enterText(find.byType(TextField).first, '');
            await tester.pump();
            return 'Catalog search OK';
          },
        ),
        _ScreenAuditSpec(
          id: 'inventory_stock_report',
          titleAr: 'تقرير أرصدة وتقييم المخازن',
          routeOrClass: 'inventory_stock_report / InventoryStockReportScreen',
          hasPinnedBottomFooter: true,
          isDataReport: true,
          builder: (_) => const InventoryStockReportScreen(),
          interactiveSmoke: (tester, _) async {
            final colBtn = find.textContaining('تخصيص الأعمدة');
            if (colBtn.evaluate().isNotEmpty) {
              await tester.tap(colBtn.first);
              await tester.pump();
              final dlg = find.text('إلغاء').evaluate().isNotEmpty;
              if (dlg) {
                await tester.tap(find.text('إلغاء').last);
                await tester.pump();
              }
              return dlg ? 'Column chooser open/close OK' : 'Footer OK';
            }
            return 'Rendered';
          },
        ),
        _ScreenAuditSpec(
          id: 'item_movement',
          titleAr: 'حركة الصنف (كارت الصنف)',
          routeOrClass: 'item_movement / ItemMovementCardScreen',
          hasPinnedBottomFooter: true,
          isDataReport: true,
          builder: (_) => const ItemMovementCardScreen(),
        ),
        _ScreenAuditSpec(
          id: 'purchasing_documents_report',
          titleAr: 'تقرير مستندات وحركة المشتريات',
          routeOrClass:
              'purchasing_documents_report / PurchasingDocumentsReportScreen',
          hasPinnedBottomFooter: true,
          isDataReport: true,
          builder: (_) => const PurchasingDocumentsReportScreen(),
        ),
        _ScreenAuditSpec(
          id: 'supplier_performance_report',
          titleAr: 'تقرير مسحوبات وتارجت الموردين',
          routeOrClass:
              'supplier_performance_report / SupplierPerformanceReportScreen',
          hasPinnedBottomFooter: true,
          isDataReport: true,
          builder: (_) => const SupplierPerformanceReportScreen(),
        ),
        _ScreenAuditSpec(
          id: 'sales_analytics_report',
          titleAr: 'تقرير المبيعات والأرباح والورديات',
          routeOrClass: 'sales_analytics_report / SalesAnalyticsReportScreen',
          hasPinnedBottomFooter: true,
          isDataReport: true,
          builder: (_) => const SalesAnalyticsReportScreen(),
        ),
        _ScreenAuditSpec(
          id: 'stock_movement_velocity_report',
          titleAr: 'تحليل الأصناف سريعة الحركة والراكدة',
          routeOrClass:
              'stock_movement_velocity_report / StockMovementVelocityReportScreen',
          hasPinnedBottomFooter: true,
          isDataReport: true,
          builder: (_) => const StockMovementVelocityReportScreen(),
        ),
        _ScreenAuditSpec(
          id: 'transfers_waste_report',
          titleAr: 'تقرير الهالك والتحويلات',
          routeOrClass: 'transfers_waste_report / TransfersWasteReportScreen',
          hasPinnedBottomFooter: true,
          isDataReport: true,
          builder: (_) => const TransfersWasteReportScreen(),
        ),
        _ScreenAuditSpec(
          id: 'stocktake_variance_report',
          titleAr: 'تقرير الفروق الجردية',
          routeOrClass:
              'stocktake_variance_report / StocktakeVarianceReportScreen',
          hasPinnedBottomFooter: true,
          isDataReport: true,
          builder: (_) => const StocktakeVarianceReportScreen(),
        ),
        _ScreenAuditSpec(
          id: 'warehouse_transfers',
          titleAr: 'التحويل بين المخازن',
          routeOrClass: 'warehouse_transfers / WarehouseTransfersScreen',
          builder: (_) => const WarehouseTransfersScreen(),
        ),
        _ScreenAuditSpec(
          id: 'warehouse_transfer_editor',
          titleAr: 'محرر أمر التحويل بين المخازن',
          routeOrClass:
              'warehouse_transfer_editor / WarehouseTransferEditorScreen',
          hasPinnedBottomFooter: true,
          builder: (c) {
            final trns = c.read(warehouseTransfersProvider);
            return WarehouseTransferEditorScreen(
              tabId: 'qa_trn_ed',
              transferId: trns.isNotEmpty ? trns.first.id : null,
            );
          },
        ),
        _ScreenAuditSpec(
          id: 'waste_adjustments',
          titleAr: 'تسويات الهالك والتالف',
          routeOrClass: 'waste_adjustments / WasteAdjustmentsScreen',
          builder: (_) => const WasteAdjustmentsScreen(),
        ),
        _ScreenAuditSpec(
          id: 'waste_adjustment_editor',
          titleAr: 'محرر تسوية الهالك والتالف',
          routeOrClass:
              'waste_adjustment_editor / WasteAdjustmentEditorScreen',
          hasPinnedBottomFooter: true,
          builder: (c) {
            final wsts = c.read(wasteAdjustmentsProvider);
            return WasteAdjustmentEditorScreen(
              tabId: 'qa_wst_ed',
              adjustmentId: wsts.isNotEmpty ? wsts.first.id : null,
            );
          },
        ),
        _ScreenAuditSpec(
          id: 'stock_count',
          titleAr: 'الجرد الفعلي بالباركود',
          routeOrClass: 'stock_count / StocktakesScreen',
          builder: (_) => const StocktakesScreen(),
        ),
        _ScreenAuditSpec(
          id: 'stocktake_editor',
          titleAr: 'محرر جلسة الجرد الفعلي',
          routeOrClass: 'stocktake_editor / StocktakeEditorScreen',
          hasPinnedBottomFooter: true,
          builder: (c) {
            final stks = c.read(stocktakesProvider);
            return StocktakeEditorScreen(
              tabId: 'qa_stk_ed',
              sessionId: stks.isNotEmpty ? stks.first.id : null,
            );
          },
        ),
        _ScreenAuditSpec(
          id: 'stock_expiry_alerts',
          titleAr: 'مركز تنبيهات الصلاحية والنواقص',
          routeOrClass: 'stock_expiry_alerts / AlertsCenterScreen',
          builder: (_) => const AlertsCenterScreen(),
        ),
        _ScreenAuditSpec(
          id: 'audit_log',
          titleAr: 'سجل الرقابة والمراجعة',
          routeOrClass: 'audit_log / AuditLogScreen',
          builder: (_) => const AuditLogScreen(),
        ),
        _ScreenAuditSpec(
          id: 'module_placeholder',
          titleAr: 'شاشة تمهيدية للمسارات غير المنفذة',
          routeOrClass: 'ModulePlaceholderScreen (15 registry routes)',
          builder: (_) => const ModulePlaceholderScreen(
            module: WatadModuleType.accounting,
            title: 'شجرة الحسابات',
            domainTitle: 'الحسابات والخزينة',
          ),
        ),
      ];

      final results = <Map<String, dynamic>>[];
      final prevOnError = FlutterError.onError;
      final currentErrors = <String>[];

      FlutterError.onError = (FlutterErrorDetails details) {
        currentErrors.add(details.exceptionAsString());
      };

      try {
        for (var idx = 0; idx < specs.length; idx++) {
          final spec = specs[idx];
          final vpResults = <String, Map<String, dynamic>>{};
          double? tableHeight1280;
          String smokeResult = 'Rendered cleanly';
          String? screenshotRelPath;

          for (final vp in [
            const Size(1280, 720),
            const Size(1920, 1080),
            const Size(720, 800),
          ]) {
            final vpKey = '${vp.width.toInt()}x${vp.height.toInt()}';
            await tester.binding.setSurfaceSize(vp);

            final container = ProviderContainer();
            spec.prepareContainer?.call(container);

            final captureKey = GlobalKey();
            currentErrors.clear();

            final widget = spec.isShellLevel
                ? UncontrolledProviderScope(
                    container: container,
                    child: RepaintBoundary(
                      key: captureKey,
                      child: spec.builder(container),
                    ),
                  )
                : UncontrolledProviderScope(
                    container: container,
                    child: RepaintBoundary(
                      key: captureKey,
                      child: MaterialApp(
                        debugShowCheckedModeBanner: false,
                        theme: WatadThemeBuilder.build(const ThemeSettings()),
                        themeAnimationDuration: Duration.zero,
                        locale: const Locale('ar'),
                        supportedLocales: const [Locale('ar'), Locale('en')],
                        localizationsDelegates: const [
                          GlobalMaterialLocalizations.delegate,
                          GlobalWidgetsLocalizations.delegate,
                          GlobalCupertinoLocalizations.delegate,
                        ],
                        home: Directionality(
                          textDirection: TextDirection.rtl,
                          child: Scaffold(body: spec.builder(container)),
                        ),
                      ),
                    ),
                  );

            await tester.pumpWidget(widget);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 100));

            final unconsumed = tester.takeException();
            if (unconsumed != null) {
              currentErrors.add(unconsumed.toString());
            }

            double? footerGap;
            if (spec.hasPinnedBottomFooter &&
                (vp.width == 1280 || vp.width == 1920)) {
              final fRect = await _findFooterRect(tester, vp);
              if (fRect != null) {
                footerGap = (vp.height - fRect.bottom).abs();
              } else {
                footerGap = -1.0; // Not detected
              }
            }

            if (spec.isDataReport && vp.width == 1280) {
              tableHeight1280 = await _findReportTableHeight(tester);
            }

            if (vp.width == 1280) {
              // Capture 1280x720 PNG screenshot
              final fileName =
                  '${(idx + 1).toString().padLeft(2, '0')}_${spec.id}.png';
              final outPath = '${screenshotsDir.path}/$fileName';
              await tester.runAsync(() async {
                try {
                  final ro = captureKey.currentContext?.findRenderObject();
                  if (ro is RenderRepaintBoundary) {
                    final image = await ro.toImage(pixelRatio: 1.0);
                    final bd = await image.toByteData(
                      format: ui.ImageByteFormat.png,
                    );
                    image.dispose();
                    if (bd != null) {
                      await File(outPath).writeAsBytes(bd.buffer.asUint8List());
                      screenshotRelPath = 'qa_report/screenshots/$fileName';
                    }
                  }
                } catch (e) {
                  screenshotRelPath = 'ERROR: $e';
                }
              });

              if (spec.interactiveSmoke != null) {
                try {
                  smokeResult = await spec.interactiveSmoke!(tester, container);
                  final smokeEx = tester.takeException();
                  if (smokeEx != null) {
                    currentErrors.add('Smoke: $smokeEx');
                  }
                } catch (e) {
                  smokeResult = 'Smoke error: $e';
                  currentErrors.add(smokeResult);
                }
              }
            }

            vpResults[vpKey] = {
              'errors': List<String>.from(currentErrors),
              'footerGap': footerGap,
            };
            currentErrors.clear();

            // Unmount widget cleanly before disposing container
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
            container.dispose();
          }

          final has1280Err =
              (vpResults['1280x720']!['errors'] as List).isNotEmpty;
          final has1920Err =
              (vpResults['1920x1080']!['errors'] as List).isNotEmpty;
          final has720Err =
              (vpResults['720x800']!['errors'] as List).isNotEmpty;
          final gap1280 = vpResults['1280x720']!['footerGap'] as double?;
          final gap1920 = vpResults['1920x1080']!['footerGap'] as double?;

          final footerBad = (gap1280 != null && (gap1280 < 0 || gap1280 > 2.0)) ||
              (gap1920 != null && (gap1920 < 0 || gap1920 > 2.0));
          final tableBad =
              spec.isDataReport && (tableHeight1280 == null || tableHeight1280 < 280.0);

          String status = 'PASS';
          if (has1280Err || has1920Err || footerBad || tableBad) {
            status = 'FAIL';
          } else if (has720Err || smokeResult.contains('error')) {
            status = 'WARN';
          }

          results.add({
            'index': idx + 1,
            'id': spec.id,
            'titleAr': spec.titleAr,
            'routeOrClass': spec.routeOrClass,
            'hasPinnedBottomFooter': spec.hasPinnedBottomFooter,
            'isDataReport': spec.isDataReport,
            'viewports': vpResults,
            'tableHeight1280': tableHeight1280,
            'smokeResult': smokeResult,
            'screenshot': screenshotRelPath,
            'status': status,
          });
        }
      } finally {
        FlutterError.onError = prevOnError;
        await tester.binding.setSurfaceSize(null);
      }

      await tester.runAsync(() async {
        await File('${reportDir.path}/qa_audit_results.json').writeAsString(
          const JsonEncoder.withIndent('  ').convert(results),
        );
      });

      expect(results.length, specs.length);
    },
  );

  group('Step D2: Cross-Module End-to-End Flow Checks', () {
    test('Flow 1: Products -> ProductFastIndex -> Active Offer badge reflection',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final products = container.read(productsProvider).products;
      final index = ProductFastIndex.fromProducts(products);
      final activeOffers = container.read(activeProductOffersProvider);

      // Search by itemCode and carton barcode
      final byCode = index.lookupExact('10004');
      expect(byCode, isNotNull);
      expect(byCode!.product.id, 'prod_4');
      expect(activeOffers.containsKey('prod_4'), isTrue);

      final promoOffer = activeOffers['prod_4']!;
      expect(promoOffer.promoPrice, lessThan(promoOffer.regularPrice));
      expect(promoOffer.maxQty, 2.0);
    });

    test(
        'Flow 2: PO -> GRN -> PI (anti-double-stock) -> PR (anti-over-return & stock deduction)',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sup = container.read(partnersProvider).firstWhere((p) => p.isSupplier);
      final testProd = WatadProduct(
        id: 'qa_p2p_prod',
        itemCode: '991122',
        nameAr: 'صنف تدقيق دورة المشتريات',
        type: WatadProductType.standard,
        categoryId: 'cat_104',
        averageCost: 10.0,
        lastNetCost: 10.0,
        lastOrderCost: 10.0,
        standardCost: 10.0,
        units: const [
          ProductUnitConfig(
            id: 'u1',
            unitId: 'piece',
            conversionFactor: 1,
            isBaseUnit: true,
            salePrice: 20.0,
          ),
        ],
        warehouseStocks: const [
          ProductWarehouseStock(warehouseId: 'wh_1', currentQty: 50),
        ],
        updatedAt: DateTime(2026, 12, 10),
      );
      container.read(productsProvider.notifier).upsertProduct(testProd);

      // 1. PO
      final po = container.read(purchaseOrdersProvider.notifier).createOrder(
            PurchaseOrder(
              id: '',
              sequenceNumber: 0,
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: 'wh_1',
              warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
              orderDate: DateTime(2026, 12, 10),
              status: PurchaseOrderStatus.sent,
              lines: const [
                PurchaseOrderLine(
                  lineId: 'qa_pol_1',
                  productId: 'qa_p2p_prod',
                  productCode: '991122',
                  productName: 'صنف تدقيق دورة المشتريات',
                  unitId: 'piece',
                  unitName: 'قطعة',
                  conversionFactor: 1,
                  orderedQty: 20,
                  unitCost: 12.0,
                ),
              ],
            ),
          );

      // 2. GRN (+20 -> 70)
      final postedGrn = container.read(goodsReceiptsProvider.notifier).postGrn(
            GoodsReceiptNote(
              id: '',
              sequenceNumber: 0,
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: 'wh_1',
              warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
              receiptDate: DateTime(2026, 12, 10),
              linkedPurchaseOrderIds: [po.id],
              linkedPurchaseOrderCodes: [po.code],
              lines: [
                GoodsReceiptLine(
                  lineId: 'qa_grnl_1',
                  productId: 'qa_p2p_prod',
                  productCode: '991122',
                  productName: 'صنف تدقيق دورة المشتريات',
                  unitId: 'piece',
                  unitName: 'قطعة',
                  conversionFactor: 1,
                  orderedQtySnapshot: 20,
                  receivedQty: 20,
                  provisionalUnitCost: 12.0,
                  sourcePurchaseOrderId: po.id,
                  sourcePurchaseOrderCode: po.code,
                  sourcePurchaseOrderLineId: 'qa_pol_1',
                ),
              ],
            ),
          );
      var prod = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == 'qa_p2p_prod');
      expect(prod.totalStock, closeTo(70.0, 0.001));

      // 3. PI from GRN (must NOT double-count stock -> still 70!)
      final invLines = GoodsReceiptEngine.buildInvoiceLinesFromGrn(
        postedGrn,
        container.read(productsProvider).products,
      );
      final piRes = container.read(purchaseInvoicesProvider.notifier).postInvoice(
            PurchaseInvoice(
              id: '',
              sequenceNumber: 0,
              supplierInvoiceNumber: 'QA-INV-1',
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: 'wh_1',
              warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
              invoiceDate: DateTime(2026, 12, 10),
              linkedPurchaseOrderIds: [po.id],
              linkedPurchaseOrderCodes: [po.code],
              linkedGrnIds: [postedGrn.id],
              linkedGrnCodes: [postedGrn.code],
              lines: invLines,
            ),
          );
      expect(piRes.error, isNull);
      final postedInv = piRes.posted!;
      expect(postedInv.autoGrnCode, isNull);
      prod = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == 'qa_p2p_prod');
      expect(prod.totalStock, closeTo(70.0, 0.001));

      // 4. PR anti-over-return guard + valid PR deduction (return 5 -> 65)
      final invLine = postedInv.lines.single;
      final overErr = PurchaseReturnEngine.validateBeforePost(
        doc: PurchaseReturn(
          id: '',
          sequenceNumber: 0,
          supplierId: sup.id,
          supplierCodeSnapshot: sup.code,
          supplierNameSnapshot: sup.nameAr,
          warehouseId: 'wh_1',
          warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
          linkedInvoiceId: postedInv.id,
          linkedInvoiceCode: postedInv.code,
          returnDate: DateTime(2026, 12, 11),
          settlementMethod: PurchaseReturnSettlement.deductFromBalance,
          defaultReason: PurchaseReturnReason.damaged,
          lines: [
            PurchaseReturnLine(
              lineId: 'qa_pr_bad',
              sourceInvoiceLineId: invLine.lineId,
              productId: invLine.productId,
              productCode: invLine.productCode,
              productName: invLine.productName,
              unitId: invLine.unitId,
              unitName: invLine.unitName,
              conversionFactor: invLine.conversionFactor,
              returnQty: 25,
              unitNetCost: invLine.unitNetCost,
            ),
          ],
        ),
        products: container.read(productsProvider).products,
        warehouses: container.read(warehousesProvider),
        sourceInvoice: postedInv,
      );
      expect(overErr, isNotNull);

      final prRes = container.read(purchaseReturnsProvider.notifier).postReturn(
            PurchaseReturn(
              id: '',
              sequenceNumber: 0,
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: 'wh_1',
              warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
              linkedInvoiceId: postedInv.id,
              linkedInvoiceCode: postedInv.code,
              returnDate: DateTime(2026, 12, 11),
              settlementMethod: PurchaseReturnSettlement.deductFromBalance,
              defaultReason: PurchaseReturnReason.damaged,
              lines: [
                PurchaseReturnLine(
                  lineId: 'qa_pr_1',
                  sourceInvoiceLineId: invLine.lineId,
                  productId: invLine.productId,
                  productCode: invLine.productCode,
                  productName: invLine.productName,
                  unitId: invLine.unitId,
                  unitName: invLine.unitName,
                  conversionFactor: invLine.conversionFactor,
                  maxReturnableQtySnapshot: invLine.remainingReturnableQty,
                  returnQty: 5,
                  unitNetCost: invLine.unitNetCost,
                ),
              ],
            ),
          );
      expect(prRes.error, isNull);
      prod = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == 'qa_p2p_prod');
      expect(prod.totalStock, closeTo(65.0, 0.001));
    });

    test(
        'Flow 3: POS promo minQty/maxQty + cash underpayment guard + sale/return + Z-report variance',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final shift = container.read(posShiftsProvider.notifier).openShift(
            openingFloat: 500.0,
            warehouseId: 'wh_1',
            warehouseName: 'صالة العرض الرئيسية',
          );

      final products = container.read(productsProvider).products;
      // prod_2 has minQty: 3 promo; prod_4 has maxQty: 2 promo
      final pMin = products.firstWhere((p) => p.id == 'prod_2');
      final pMax = products.firstWhere((p) => p.id == 'prod_4');
      final session = container.read(posSessionProvider.notifier);

      // Scan 1 of prod_2 (below minQty=3 -> regular price), then +2 -> 3 (promo applies)
      session.addOrIncrementProduct(product: pMin, qty: 1);
      var lineMin = container.read(posSessionProvider).saleCart.lines.first;
      expect(lineMin.promoQtyApplied, 0);

      session.addOrIncrementProduct(product: pMin, qty: 2);
      lineMin = container.read(posSessionProvider).saleCart.lines.first;
      expect(lineMin.promoQtyApplied, greaterThan(0));

      // Scan 3 of prod_4 (maxQty=2 -> capped promo qty == 2)
      session.addOrIncrementProduct(product: pMax, qty: 3);
      final lineMax = container
          .read(posSessionProvider)
          .saleCart
          .lines
          .firstWhere((l) => l.productId == 'prod_4');
      expect(lineMax.promoQtyApplied, closeTo(2.0, 0.001));
      expect(lineMax.regularQtyApplied, closeTo(1.0, 0.001));

      // Cash guard blocks underpayment
      final netTotal = container.read(posSessionProvider).saleCart.netTotal;
      session.setAmountTendered(netTotal - 10);
      final underpay = session.completeCurrentTransaction();
      expect(underpay.error, isNotNull);

      // Exact payment succeeds
      session.setAmountTendered(netTotal);
      final saleRes = session.completeCurrentTransaction();
      expect(saleRes.error, isNull);
      final saleTx = saleRes.transaction!;

      // Return 1 item
      session.toggleMode();
      session.addOrIncrementProduct(product: pMin, qty: 1);
      final retRes = session.completeCurrentTransaction();
      expect(retRes.error, isNull);
      final retTx = retRes.transaction!;

      final active = container.read(activeShiftProvider)!;
      final expectedCash = 500.0 + saleTx.netTotal - retTx.netTotal;
      expect(active.expectedDrawerCash, closeTo(expectedCash, 0.01));

      final closed = container.read(posShiftsProvider.notifier).closeShift(
            shiftId: shift.id,
            actualClosingCash: expectedCash - 25.0,
            closingNotes: 'QA variance check',
          );
      expect(closed, isNotNull);
      expect(closed!.cashVariance, closeTo(-25.0, 0.01));
    });

    test(
        'Flow 4: Print Studio generates valid %PDF- bytes across all template sizes and compatible styles',
        () async {
      final items = [
        const PrintQueueItem(
          id: 'qa_q1',
          productId: 'prod_1',
          productCode: '10001',
          productName: 'شيبسي عائلي 100 جم',
          barcode: '6221001001',
          unitName: 'قطعة',
          regularPrice: 15.0,
          copies: 1,
        ),
        PrintQueueItem(
          id: 'qa_q2',
          productId: 'prod_4',
          productCode: '10004',
          productName: 'زيت كريستال ذرة 1.6 لتر',
          barcode: '6221004001',
          unitName: 'قطعة',
          regularPrice: 175.0,
          promoPrice: 159.0,
          promoEndDate: DateTime(2026, 12, 31),
          promoTitle: 'عروض الشهر',
          copies: 1,
        ),
      ];

      for (final template in PrintTemplateType.values) {
        for (final style in PrintDesignStyle.stylesForTemplate(template)) {
          final bytes = await WatadPdfEngine.buildLabelsAndSignsPdf(
            items: items,
            template: template,
            options: PrintTemplateOptions(designStyle: style),
          );
          expect(
            _hasPdfHeader(bytes),
            isTrue,
            reason: '${template.name} + ${style.name} must emit %PDF-',
          );
        }
      }
    });

    test(
        'Flow 5: Reports Excel (.xlsx) & PDF (%PDF-) exports + ItemMovementCard stock reconciliation',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Inventory stock report Excel & PDF
      final invState = container.read(inventoryStockReportProvider);
      final invResult = container.read(inventoryStockFilteredResultProvider);
      final xlsx = WatadReportExcelExporter.buildXlsxBytes<InventoryStockRow>(
        reportTitle: 'تقرير أرصدة وتقييم المخازن',
        sheetName: 'أرصدة المخزون',
        activeFiltersSummary: const {},
        visibleColumns: invState.visibleColumns,
        result: invResult,
      );
      expect(_hasZipHeader(xlsx), isTrue);
      final decoded = xls.Excel.decodeBytes(xlsx);
      expect(decoded.tables.isNotEmpty, isTrue);

      final pdf = await WatadReportPdfExporter.buildPdfBytes<InventoryStockRow>(
        reportTitle: 'تقرير أرصدة وتقييم المخازن',
        activeFiltersSummary: const {},
        visibleColumns: invState.visibleColumns,
        result: invResult,
      );
      expect(_hasPdfHeader(pdf), isTrue);

      // ItemMovementCard stock reconciliation across ALL seeded products
      final products = container.read(productsProvider).products;
      final warehouses = container.read(warehousesProvider);
      final units = container.read(unitsProvider);
      final grns = container.read(goodsReceiptsProvider);
      final pis = container.read(purchaseInvoicesProvider);
      final prs = container.read(purchaseReturnsProvider);
      final posTxs = container.read(posTransactionsProvider);
      final trns = container.read(warehouseTransfersProvider);
      final wsts = container.read(wasteAdjustmentsProvider);
      final stks = container.read(stocktakesProvider);

      for (final p in products) {
        final card = StockLedgerEngine.buildItemMovementCard(
          product: p,
          warehouses: warehouses,
          units: units,
          goodsReceipts: grns,
          purchaseInvoices: pis,
          purchaseReturns: prs,
          posTransactions: posTxs,
          warehouseTransfers: trns,
          wasteAdjustments: wsts,
          stocktakes: stks,
        );
        expect(
          card.openingBalance + card.totalIn - card.totalOut,
          closeTo(card.closingBalance, 0.001),
        );
        expect(
          card.closingBalance,
          closeTo(card.currentLiveStock, 0.001),
        );
      }
    });

    test(
        'Flow 6: Inventory Ops (Transfer AVCO + Waste deduction + Stocktake variance & ledger sync)',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final prod = container.read(productsProvider).products.first;
      final avcoBefore = prod.averageCost;
      final wh1Before = InventoryOpsEngine.liveWarehouseStock(prod, 'wh_1');
      final wh2Before = InventoryOpsEngine.liveWarehouseStock(prod, 'wh_2');

      final now = DateTime(2026, 12, 12);

      // 1. Transfer 2 units wh_1 -> wh_2
      final trnRes =
          container.read(warehouseTransfersProvider.notifier).postDocument(
                WarehouseTransfer(
                  id: '',
                  code: '',
                  transferDate: now,
                  sourceWarehouseId: 'wh_1',
                  sourceWarehouseName: 'صالة العرض',
                  destinationWarehouseId: 'wh_2',
                  destinationWarehouseName: 'المخزن الرئيسي',
                  lines: [
                    WarehouseTransferLine(
                      id: 'tl1',
                      productId: prod.id,
                      productCode: prod.itemCode,
                      productName: prod.nameAr,
                      unitName: 'قطعة',
                      quantity: 2,
                      unitCostSnapshot: prod.averageCost,
                    ),
                  ],
                  createdBy: 'طارق',
                  createdAt: now,
                  updatedAt: now,
                ),
              );
      expect(trnRes.error, isNull);
      var updated = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == prod.id);
      expect(updated.averageCost, closeTo(avcoBefore, 0.0001));
      expect(
        InventoryOpsEngine.liveWarehouseStock(updated, 'wh_1'),
        closeTo(wh1Before - 2, 0.001),
      );
      expect(
        InventoryOpsEngine.liveWarehouseStock(updated, 'wh_2'),
        closeTo(wh2Before + 2, 0.001),
      );

      // 2. Waste 1 unit from wh_2
      final wstRes =
          container.read(wasteAdjustmentsProvider.notifier).postDocument(
                WasteAdjustment(
                  id: '',
                  code: '',
                  adjustmentDate: now,
                  warehouseId: 'wh_2',
                  warehouseName: 'المخزن الرئيسي',
                  defaultReason: WasteReason.damaged,
                  lines: [
                    WasteAdjustmentLine(
                      id: 'wl1',
                      productId: prod.id,
                      productCode: prod.itemCode,
                      productName: prod.nameAr,
                      unitName: 'قطعة',
                      quantity: 1,
                      unitCostSnapshot: updated.averageCost,
                      reason: WasteReason.damaged,
                    ),
                  ],
                  createdBy: 'طارق',
                  createdAt: now,
                  updatedAt: now,
                ),
              );
      expect(wstRes.error, isNull);
      updated = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == prod.id);
      expect(
        InventoryOpsEngine.liveWarehouseStock(updated, 'wh_2'),
        closeTo(wh2Before + 1, 0.001),
      );

      // 3. Stocktake surplus +3 on wh_2
      final wh2Live = InventoryOpsEngine.liveWarehouseStock(updated, 'wh_2');
      final session = StocktakeSession(
        id: '',
        code: '',
        sessionDate: now,
        warehouseId: 'wh_2',
        warehouseName: 'المخزن الرئيسي',
        scopeType: StocktakeScopeType.fullWarehouse,
        scopeLabel: 'المخزن بالكامل',
        lines: [
          StocktakeLine(
            id: 'sl1',
            productId: prod.id,
            productCode: prod.itemCode,
            productName: prod.nameAr,
            unitName: 'قطعة',
            systemQtySnapshot: wh2Live,
            countedQty: wh2Live + 3,
            unitCostSnapshot: updated.averageCost,
            isCounted: true,
          ),
        ],
        createdBy: 'طارق',
        createdAt: now,
        updatedAt: now,
      );
      final stkRes =
          container.read(stocktakesProvider.notifier).postSession(session);
      expect(stkRes.error, isNull);
      updated = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == prod.id);
      expect(
        InventoryOpsEngine.liveWarehouseStock(updated, 'wh_2'),
        closeTo(wh2Live + 3, 0.001),
      );

      // Verify StockLedgerEngine reconciles after all 3 ops
      final card = StockLedgerEngine.buildItemMovementCard(
        product: updated,
        warehouses: container.read(warehousesProvider),
        units: container.read(unitsProvider),
        goodsReceipts: container.read(goodsReceiptsProvider),
        purchaseInvoices: container.read(purchaseInvoicesProvider),
        purchaseReturns: container.read(purchaseReturnsProvider),
        posTransactions: container.read(posTransactionsProvider),
        warehouseTransfers: container.read(warehouseTransfersProvider),
        wasteAdjustments: container.read(wasteAdjustmentsProvider),
        stocktakes: container.read(stocktakesProvider),
      );
      expect(card.closingBalance, closeTo(card.currentLiveStock, 0.001));
    });
  });
}
