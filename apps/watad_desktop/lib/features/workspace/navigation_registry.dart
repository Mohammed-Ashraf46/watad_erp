import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../../src/workspace/watad_module.dart';

enum NavSemanticTone {
  emerald,
  blue,
  indigo,
  teal,
  amber,
  rose;

  WatadSemanticPalette resolve(WatadColors colors) {
    return switch (this) {
      NavSemanticTone.emerald => colors.emerald,
      NavSemanticTone.blue => colors.blue,
      NavSemanticTone.indigo => colors.indigo,
      NavSemanticTone.teal => colors.teal,
      NavSemanticTone.amber => colors.amber,
      NavSemanticTone.rose => colors.rose,
    };
  }
}

@immutable
class NavScreenItem {
  const NavScreenItem({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.icon,
    required this.domainId,
    required this.domainTitleAr,
    required this.tone,
    required this.keywords,
    this.moduleType,
    this.entersZenMode = false,
    this.isComingSoon = false,
  });

  final String id;
  final String titleAr;
  final String titleEn;
  final IconData icon;
  final String domainId;
  final String domainTitleAr;
  final NavSemanticTone tone;
  final List<String> keywords;
  final WatadModuleType? moduleType;
  final bool entersZenMode;
  final bool isComingSoon;
}

@immutable
class NavGroup {
  const NavGroup({
    required this.id,
    required this.titleAr,
    required this.items,
  });

  final String id;
  final String titleAr;
  final List<NavScreenItem> items;
}

@immutable
class NavDomain {
  const NavDomain({
    required this.id,
    required this.titleAr,
    required this.shortTitleAr,
    required this.icon,
    required this.tone,
    required this.groups,
  });

  final String id;
  final String titleAr;
  final String shortTitleAr;
  final IconData icon;
  final NavSemanticTone tone;
  final List<NavGroup> groups;
}

/// Declarative catalog of all Watad ERP domains, groups, and screens.
abstract final class WatadNavigationRegistry {
  static const NavScreenItem printStudioItem = NavScreenItem(
    id: 'print_studio',
    titleAr: 'مركز الطباعة والتيكت',
    titleEn: 'Print & Signage Studio',
    icon: Icons.print_outlined,
    domainId: 'inventory',
    domainTitleAr: 'المخزون والأصناف',
    tone: NavSemanticTone.indigo,
    keywords: [
      'print',
      'labels',
      'barcode',
      'shelf',
      'signage',
      'طباعة',
      'تيكت',
      'باركود',
      'ملصقات',
      'ساينات',
    ],
    moduleType: WatadModuleType.inventory,
  );

  static const NavScreenItem reportsHubItem = NavScreenItem(
    id: 'reports_hub',
    titleAr: 'مركز التقارير',
    titleEn: 'Reports Hub',
    icon: Icons.analytics_outlined,
    domainId: 'reports',
    domainTitleAr: 'التقارير والرقابة',
    tone: NavSemanticTone.amber,
    keywords: ['reports', 'hub', 'analytics', 'التقارير', 'مركز التقارير'],
  );

  static const NavScreenItem inventoryStockReportItem = NavScreenItem(
    id: 'inventory_stock_report',
    titleAr: 'تقرير أرصدة وتقييم المخازن',
    titleEn: 'Warehouse Stock & Valuation Report',
    icon: Icons.inventory_2_outlined,
    domainId: 'reports',
    domainTitleAr: 'التقارير والرقابة',
    tone: NavSemanticTone.amber,
    keywords: [
      'inventory report',
      'stock valuation',
      'warehouse',
      'تقرير أرصدة',
      'تقييم المخازن',
      'المخزون',
    ],
    moduleType: WatadModuleType.inventory,
  );

  static const NavScreenItem itemMovementReportItem = NavScreenItem(
    id: 'item_movement',
    titleAr: 'حركة الصنف (كارت الصنف)',
    titleEn: 'Item Movement Card',
    icon: Icons.timeline_outlined,
    domainId: 'reports',
    domainTitleAr: 'التقارير والرقابة',
    tone: NavSemanticTone.amber,
    keywords: [
      'movement',
      'card',
      'ledger',
      'حركة',
      'كارت الصنف',
      'الصنف',
      'كشف الحركة',
    ],
    moduleType: WatadModuleType.inventory,
  );

  static const NavScreenItem purchasingDocumentsReportItem = NavScreenItem(
    id: 'purchasing_documents_report',
    titleAr: 'تقرير مستندات وحركة المشتريات',
    titleEn: 'Purchasing Documents Report',
    icon: Icons.receipt_long_outlined,
    domainId: 'reports',
    domainTitleAr: 'التقارير والرقابة',
    tone: NavSemanticTone.amber,
    keywords: [
      'purchasing report',
      'po grn pi pr',
      'تقرير المشتريات',
      'مستندات المشتريات',
      'فواتير ومردودات',
    ],
  );

  static const NavScreenItem supplierPerformanceReportItem = NavScreenItem(
    id: 'supplier_performance_report',
    titleAr: 'تقرير مسحوبات وتارجت الموردين',
    titleEn: 'Supplier Performance & Targets Report',
    icon: Icons.handshake_outlined,
    domainId: 'reports',
    domainTitleAr: 'التقارير والرقابة',
    tone: NavSemanticTone.amber,
    keywords: [
      'supplier report',
      'targets rebate',
      'مسحوبات الموردين',
      'تارجت الموردين',
      'جودة التوريد',
    ],
  );

  static const NavScreenItem salesAnalyticsReportItem = NavScreenItem(
    id: 'sales_analytics_report',
    titleAr: 'تقرير المبيعات والأرباح والورديات',
    titleEn: 'Sales, Profit & Shifts Report',
    icon: Icons.trending_up_outlined,
    domainId: 'reports',
    domainTitleAr: 'التقارير والرقابة',
    tone: NavSemanticTone.amber,
    keywords: [
      'sales report',
      'profitability',
      'shifts zreport',
      'تقرير المبيعات',
      'الأرباح',
      'الورديات',
    ],
  );

  static const NavScreenItem stockVelocityReportItem = NavScreenItem(
    id: 'stock_movement_velocity_report',
    titleAr: 'تحليل الأصناف سريعة الحركة والراكدة',
    titleEn: 'Fast-Moving & Dead Stock Analysis',
    icon: Icons.speed_outlined,
    domainId: 'reports',
    domainTitleAr: 'التقارير والرقابة',
    tone: NavSemanticTone.amber,
    keywords: [
      'velocity',
      'dead stock',
      'fast slow moving',
      'سريعة الحركة',
      'الأصناف الراكدة',
      'دوران المخزون',
    ],
  );

  static const NavScreenItem stocktakeVarianceReportItem = NavScreenItem(
    id: 'stocktake_variance_report',
    titleAr: 'تقرير الفروق الجردية',
    titleEn: 'Stocktake Variance Report',
    icon: Icons.fact_check_outlined,
    domainId: 'reports',
    domainTitleAr: 'التقارير والرقابة',
    tone: NavSemanticTone.indigo,
    keywords: [
      'stocktake',
      'variance',
      'shortage',
      'surplus',
      'الفروق الجردية',
      'عجز وزيادة',
      'تقرير الجرد',
    ],
  );

  static const NavScreenItem stocktakeItem = NavScreenItem(
    id: 'stock_count',
    titleAr: 'الجرد الفعلي بالباركود',
    titleEn: 'Barcode Stocktaking',
    icon: Icons.fact_check_outlined,
    domainId: 'inventory',
    domainTitleAr: 'المخزون والأصناف',
    tone: NavSemanticTone.blue,
    keywords: [
      'stock',
      'count',
      'stocktake',
      'audit',
      'stk',
      'الجرد',
      'الجرد الدوري',
      'الجرد الفعلي',
      'المخزون',
    ],
    moduleType: WatadModuleType.inventory,
  );

  static const NavScreenItem alertsCenterItem = NavScreenItem(
    id: 'stock_expiry_alerts',
    titleAr: 'مركز تنبيهات الصلاحية والنواقص',
    titleEn: 'Expiry & Low-Stock Alerts Center',
    icon: Icons.notification_important_outlined,
    domainId: 'inventory',
    domainTitleAr: 'المخزون والأصناف',
    tone: NavSemanticTone.rose,
    keywords: [
      'alerts',
      'expiry',
      'low stock',
      'shortage',
      'out of stock',
      'النواقص',
      'الصلاحية',
      'تنبيهات',
      'قارب على النفاد',
    ],
    moduleType: WatadModuleType.inventory,
  );

  static const NavScreenItem warehouseTransfersItem = NavScreenItem(
    id: 'warehouse_transfers',
    titleAr: 'التحويل بين المخازن',
    titleEn: 'Inter-Warehouse Transfers',
    icon: Icons.swap_horiz_rounded,
    domainId: 'inventory',
    domainTitleAr: 'المخزون والأصناف',
    tone: NavSemanticTone.blue,
    keywords: [
      'transfer',
      'warehouse',
      'trn',
      'التحويل بين المخازن',
      'تحويل مخزني',
      'صرف واستلام',
    ],
    moduleType: WatadModuleType.inventory,
  );

  static const NavScreenItem wasteAdjustmentsItem = NavScreenItem(
    id: 'waste_adjustments',
    titleAr: 'تسويات الهالك والتالف',
    titleEn: 'Waste & Damage Adjustments',
    icon: Icons.delete_sweep_outlined,
    domainId: 'inventory',
    domainTitleAr: 'المخزون والأصناف',
    tone: NavSemanticTone.blue,
    keywords: [
      'waste',
      'damage',
      'shrinkage',
      'wst',
      'الهالك',
      'التالف',
      'تسوية',
    ],
    moduleType: WatadModuleType.inventory,
  );

  static const NavScreenItem transfersWasteReportItem = NavScreenItem(
    id: 'transfers_waste_report',
    titleAr: 'تقرير الهالك والتحويلات',
    titleEn: 'Transfers & Waste Report',
    icon: Icons.swap_horiz_outlined,
    domainId: 'reports',
    domainTitleAr: 'التقارير والرقابة',
    tone: NavSemanticTone.amber,
    keywords: [
      'waste report',
      'transfers report',
      'تقرير الهالك',
      'التحويلات',
      'الخسائر',
    ],
    moduleType: WatadModuleType.inventory,
  );

  static const NavScreenItem dashboardItem = NavScreenItem(
    id: 'dashboard',
    titleAr: 'لوحة التحكم',
    titleEn: 'Dashboard',
    icon: Icons.dashboard_outlined,
    domainId: 'core',
    domainTitleAr: 'الرئيسية',
    tone: NavSemanticTone.emerald,
    keywords: ['dashboard', 'kpi', 'home', 'لوحة', 'التحكم', 'الرئيسية'],
    moduleType: WatadModuleType.dashboard,
  );

  static const List<NavDomain> domains = [
    NavDomain(
      id: 'sales',
      titleAr: 'المبيعات والكاشير',
      shortTitleAr: 'المبيعات',
      icon: Icons.point_of_sale_outlined,
      tone: NavSemanticTone.emerald,
      groups: [
        NavGroup(
          id: 'sales_ops',
          titleAr: 'التشغيل',
          items: [
            NavScreenItem(
              id: 'pos_cashier',
              titleAr: 'نقطة البيع (الكاشير)',
              titleEn: 'Point of Sale (Cashier)',
              icon: Icons.point_of_sale_rounded,
              domainId: 'sales',
              domainTitleAr: 'المبيعات والكاشير',
              tone: NavSemanticTone.emerald,
              keywords: [
                'pos',
                'cashier',
                'كاشير',
                'نقطة البيع',
                'شاشة الكاشير',
                'f11',
              ],
              moduleType: WatadModuleType.pos,
              entersZenMode: true,
            ),
            NavScreenItem(
              id: 'sales_invoices',
              titleAr: 'سجل فواتير المبيعات',
              titleEn: 'Sales Invoices Register',
              icon: Icons.receipt_long_outlined,
              domainId: 'sales',
              domainTitleAr: 'المبيعات والكاشير',
              tone: NavSemanticTone.emerald,
              keywords: ['sales', 'invoice', 'فواتير', 'المبيعات', 'سجل فواتير المبيعات'],
            ),
            NavScreenItem(
              id: 'sales_returns',
              titleAr: 'مرتجعات المبيعات',
              titleEn: 'Sales Returns',
              icon: Icons.assignment_return_outlined,
              domainId: 'sales',
              domainTitleAr: 'المبيعات والكاشير',
              tone: NavSemanticTone.emerald,
              keywords: ['returns', 'refund', 'مرتجعات', 'استرجاع'],
            ),
            NavScreenItem(
              id: 'pos_shifts',
              titleAr: 'سجل الورديات (Z-Report)',
              titleEn: 'Shifts & Z-Report Register',
              icon: Icons.lock_clock_outlined,
              domainId: 'sales',
              domainTitleAr: 'المبيعات والكاشير',
              tone: NavSemanticTone.emerald,
              keywords: [
                'shifts',
                'drawer',
                'z-report',
                'الورديات',
                'سجل الورديات',
                'تقفيل الدرج',
              ],
            ),
          ],
        ),
        NavGroup(
          id: 'sales_crm',
          titleAr: 'العملاء والعروض',
          items: [
            NavScreenItem(
              id: 'customers',
              titleAr: 'دليل العملاء',
              titleEn: 'Customers Directory',
              icon: Icons.groups_outlined,
              domainId: 'sales',
              domainTitleAr: 'المبيعات والكاشير',
              tone: NavSemanticTone.emerald,
              keywords: ['customers', 'credit', 'دليل العملاء', 'العملاء', 'الآجل'],
            ),
            NavScreenItem(
              id: 'customerGroups',
              titleAr: 'مجموعات العملاء',
              titleEn: 'Customer Groups',
              icon: Icons.account_tree_outlined,
              domainId: 'sales',
              domainTitleAr: 'المبيعات والكاشير',
              tone: NavSemanticTone.emerald,
              keywords: ['customer groups', 'tree', 'مجموعات العملاء', 'شجرة'],
            ),
            NavScreenItem(
              id: 'promotions',
              titleAr: 'العروض والمجلات',
              titleEn: 'Promotions & Flyers',
              icon: Icons.local_offer_outlined,
              domainId: 'sales',
              domainTitleAr: 'المبيعات والكاشير',
              tone: NavSemanticTone.emerald,
              keywords: ['offers', 'promotions', 'discounts', 'العروض', 'المجلات'],
            ),
          ],
        ),
      ],
    ),
    NavDomain(
      id: 'inventory',
      titleAr: 'المخزون والأصناف',
      shortTitleAr: 'المخزون',
      icon: Icons.inventory_2_outlined,
      tone: NavSemanticTone.blue,
      groups: [
        NavGroup(
          id: 'inv_defs',
          titleAr: 'التعريفات',
          items: [
            NavScreenItem(
              id: 'products_card',
              titleAr: 'كارت الأصناف',
              titleEn: 'Products Catalog',
              icon: Icons.inventory_2_outlined,
              domainId: 'inventory',
              domainTitleAr: 'المخزون والأصناف',
              tone: NavSemanticTone.blue,
              keywords: ['products', 'items', 'sku', 'barcode', 'الأصناف', 'كارت'],
              moduleType: WatadModuleType.products,
            ),
            NavScreenItem(
              id: 'warehouses',
              titleAr: 'إدارة المخازن',
              titleEn: 'Warehouses Management',
              icon: Icons.warehouse_outlined,
              domainId: 'inventory',
              domainTitleAr: 'المخزون والأصناف',
              tone: NavSemanticTone.blue,
              keywords: ['warehouses', 'storage', 'zones', 'المخازن', 'المستودعات'],
              moduleType: WatadModuleType.inventory,
            ),
            NavScreenItem(
              id: 'categories',
              titleAr: 'شجرة التصنيفات والمجموعات',
              titleEn: 'Categories Tree',
              icon: Icons.account_tree_outlined,
              domainId: 'inventory',
              domainTitleAr: 'المخزون والأصناف',
              tone: NavSemanticTone.blue,
              keywords: ['categories', 'tree', 'hierarchy', 'التصنيفات', 'المجموعات'],
              moduleType: WatadModuleType.inventory,
            ),
            NavScreenItem(
              id: 'units',
              titleAr: 'إدارة الوحدات',
              titleEn: 'Units Management',
              icon: Icons.straighten_outlined,
              domainId: 'inventory',
              domainTitleAr: 'المخزون والأصناف',
              tone: NavSemanticTone.blue,
              keywords: ['units', 'uom', 'الوحدات', 'العبوات'],
              moduleType: WatadModuleType.inventory,
            ),
            NavScreenItem(
              id: 'brandsTags',
              titleAr: 'العلامات التجارية والوسوم',
              titleEn: 'Brands & Smart Tags',
              icon: Icons.sell_outlined,
              domainId: 'inventory',
              domainTitleAr: 'المخزون والأصناف',
              tone: NavSemanticTone.blue,
              keywords: ['brands', 'tags', 'العلامات التجارية', 'الوسوم'],
              moduleType: WatadModuleType.inventory,
            ),
            NavScreenItem(
              id: 'scale_settings',
              titleAr: 'إعدادات الموازين',
              titleEn: 'Scale Barcode Setup',
              icon: Icons.scale_outlined,
              domainId: 'inventory',
              domainTitleAr: 'المخزون والأصناف',
              tone: NavSemanticTone.blue,
              keywords: ['scale', 'weight', 'barcode', 'الموازين', 'باركود'],
              isComingSoon: true,
            ),
          ],
        ),
        NavGroup(
          id: 'inv_ops',
          titleAr: 'العمليات',
          items: [
            NavScreenItem(
              id: 'goods_receipts',
              titleAr: 'سندات التوريد المخزني',
              titleEn: 'Goods Receipts (GRN)',
              icon: Icons.inventory_2_outlined,
              domainId: 'inventory',
              domainTitleAr: 'المخزون والأصناف',
              tone: NavSemanticTone.blue,
              keywords: [
                'grn',
                'goods receipt',
                'receiving',
                'سند توريد',
                'الاستلام',
                'المشتريات',
              ],
              moduleType: WatadModuleType.inventory,
            ),
            warehouseTransfersItem,
            wasteAdjustmentsItem,
            stocktakeItem,
            NavScreenItem(
              id: 'stock_vouchers',
              titleAr: 'أذونات الإضافة والصرف',
              titleEn: 'Stock In/Out Vouchers',
              icon: Icons.swap_horiz_outlined,
              domainId: 'inventory',
              domainTitleAr: 'المخزون والأصناف',
              tone: NavSemanticTone.blue,
              keywords: ['vouchers', 'transfer', 'أذونات', 'إضافة', 'صرف'],
              isComingSoon: true,
            ),
            alertsCenterItem,
            printStudioItem,
          ],
        ),
      ],
    ),
    NavDomain(
      id: 'purchases',
      titleAr: 'المشتريات والموردين',
      shortTitleAr: 'المشتريات',
      icon: Icons.shopping_cart_outlined,
      tone: NavSemanticTone.indigo,
      groups: [
        NavGroup(
          id: 'purch_ops',
          titleAr: 'الشراء',
          items: [
            NavScreenItem(
              id: 'purchase_invoices',
              titleAr: 'فواتير الشراء',
              titleEn: 'Purchase Invoices',
              icon: Icons.shopping_cart_outlined,
              domainId: 'purchases',
              domainTitleAr: 'المشتريات والموردين',
              tone: NavSemanticTone.indigo,
              keywords: ['purchase', 'invoice', 'فواتير', 'الشراء', 'المشتريات'],
              moduleType: WatadModuleType.purchases,
            ),
            NavScreenItem(
              id: 'purchase_orders',
              titleAr: 'سجل أوامر الشراء',
              titleEn: 'Purchase Orders Register',
              icon: Icons.playlist_add_check_outlined,
              domainId: 'purchases',
              domainTitleAr: 'المشتريات والموردين',
              tone: NavSemanticTone.indigo,
              keywords: ['po', 'orders', 'أوامر الشراء', 'الطلبيات', 'سجل'],
              moduleType: WatadModuleType.purchases,
            ),
            NavScreenItem(
              id: 'supplier_returns',
              titleAr: 'مرتجعات الموردين',
              titleEn: 'Supplier Returns',
              icon: Icons.keyboard_return_outlined,
              domainId: 'purchases',
              domainTitleAr: 'المشتريات والموردين',
              tone: NavSemanticTone.indigo,
              keywords: ['returns', 'supplier', 'مرتجعات', 'الموردين'],
              moduleType: WatadModuleType.purchases,
            ),
          ],
        ),
        NavGroup(
          id: 'purch_vendors',
          titleAr: 'الموردون',
          items: [
            NavScreenItem(
              id: 'suppliers',
              titleAr: 'دليل الموردين',
              titleEn: 'Suppliers Directory',
              icon: Icons.local_shipping_outlined,
              domainId: 'purchases',
              domainTitleAr: 'المشتريات والموردين',
              tone: NavSemanticTone.indigo,
              keywords: ['suppliers', 'vendors', 'دليل', 'الموردين'],
              moduleType: WatadModuleType.purchases,
            ),
            NavScreenItem(
              id: 'supplierGroups',
              titleAr: 'مجموعات الموردين',
              titleEn: 'Supplier Groups',
              icon: Icons.account_tree_outlined,
              domainId: 'purchases',
              domainTitleAr: 'المشتريات والموردين',
              tone: NavSemanticTone.indigo,
              keywords: ['supplier groups', 'tree', 'مجموعات الموردين', 'شجرة'],
              moduleType: WatadModuleType.purchases,
            ),
            NavScreenItem(
              id: 'suppliers_statements',
              titleAr: 'كشوف حسابات الموردين',
              titleEn: 'Supplier Statements',
              icon: Icons.account_box_outlined,
              domainId: 'purchases',
              domainTitleAr: 'المشتريات والموردين',
              tone: NavSemanticTone.indigo,
              keywords: ['statements', 'ledger', 'كشوف', 'حسابات الموردين'],
              isComingSoon: true,
            ),
          ],
        ),
      ],
    ),
    NavDomain(
      id: 'accounting',
      titleAr: 'الحسابات والخزينة',
      shortTitleAr: 'الحسابات',
      icon: Icons.account_balance_outlined,
      tone: NavSemanticTone.teal,
      groups: [
        NavGroup(
          id: 'acc_core',
          titleAr: 'المحاسبة',
          items: [
            NavScreenItem(
              id: 'chart_of_accounts',
              titleAr: 'شجرة الحسابات',
              titleEn: 'Chart of Accounts',
              icon: Icons.account_tree_outlined,
              domainId: 'accounting',
              domainTitleAr: 'الحسابات والخزينة',
              tone: NavSemanticTone.teal,
              keywords: ['coa', 'accounts', 'شجرة', 'الحسابات'],
              moduleType: WatadModuleType.accounting,
              isComingSoon: true,
            ),
            NavScreenItem(
              id: 'journal_entries',
              titleAr: 'القيود اليومية',
              titleEn: 'Journal Entries',
              icon: Icons.menu_book_outlined,
              domainId: 'accounting',
              domainTitleAr: 'الحسابات والخزينة',
              tone: NavSemanticTone.teal,
              keywords: ['journal', 'entries', 'القيود', 'اليومية'],
              isComingSoon: true,
            ),
            NavScreenItem(
              id: 'treasuries_banks',
              titleAr: 'الخزائن والبنوك',
              titleEn: 'Treasuries & Banks',
              icon: Icons.account_balance_wallet_outlined,
              domainId: 'accounting',
              domainTitleAr: 'الحسابات والخزينة',
              tone: NavSemanticTone.teal,
              keywords: ['treasury', 'bank', 'cash', 'الخزائن', 'البنوك'],
              isComingSoon: true,
            ),
          ],
        ),
        NavGroup(
          id: 'acc_vouchers',
          titleAr: 'السندات',
          items: [
            NavScreenItem(
              id: 'payment_vouchers',
              titleAr: 'سندات القبض والصرف',
              titleEn: 'Receipt & Payment Vouchers',
              icon: Icons.request_quote_outlined,
              domainId: 'accounting',
              domainTitleAr: 'الحسابات والخزينة',
              tone: NavSemanticTone.teal,
              keywords: ['receipt', 'payment', 'سندات', 'القبض', 'الصرف'],
              isComingSoon: true,
            ),
            NavScreenItem(
              id: 'operating_expenses',
              titleAr: 'المصروفات التشغيلية',
              titleEn: 'Operating Expenses',
              icon: Icons.money_off_csred_outlined,
              domainId: 'accounting',
              domainTitleAr: 'الحسابات والخزينة',
              tone: NavSemanticTone.teal,
              keywords: ['expenses', 'cost', 'المصروفات', 'التشغيلية'],
              isComingSoon: true,
            ),
          ],
        ),
      ],
    ),
    NavDomain(
      id: 'reports',
      titleAr: 'التقارير والرقابة',
      shortTitleAr: 'التقارير',
      icon: Icons.analytics_outlined,
      tone: NavSemanticTone.amber,
      groups: [
        NavGroup(
          id: 'rep_hub',
          titleAr: 'التقارير النشطة',
          items: [
            reportsHubItem,
            inventoryStockReportItem,
            itemMovementReportItem,
            purchasingDocumentsReportItem,
            supplierPerformanceReportItem,
            salesAnalyticsReportItem,
            stockVelocityReportItem,
            transfersWasteReportItem,
            stocktakeVarianceReportItem,
          ],
        ),
        NavGroup(
          id: 'rep_financial',
          titleAr: 'مالية',
          items: [
            NavScreenItem(
              id: 'pnl_report',
              titleAr: 'الأرباح والخسائر',
              titleEn: 'Profit & Loss',
              icon: Icons.trending_up_outlined,
              domainId: 'reports',
              domainTitleAr: 'التقارير والرقابة',
              tone: NavSemanticTone.amber,
              keywords: ['pnl', 'profit', 'loss', 'الأرباح', 'الخسائر'],
              isComingSoon: true,
            ),
            NavScreenItem(
              id: 'trial_balance',
              titleAr: 'ميزان المراجعة',
              titleEn: 'Trial Balance',
              icon: Icons.balance_outlined,
              domainId: 'reports',
              domainTitleAr: 'التقارير والرقابة',
              tone: NavSemanticTone.amber,
              keywords: ['trial', 'balance', 'ميزان', 'المراجعة'],
              isComingSoon: true,
            ),
          ],
        ),
        NavGroup(
          id: 'rep_audit',
          titleAr: 'الرقابة',
          items: [
            NavScreenItem(
              id: 'cashier_overrides',
              titleAr: 'تجاوزات الكاشير',
              titleEn: 'Cashier Overrides',
              icon: Icons.gpp_maybe_outlined,
              domainId: 'reports',
              domainTitleAr: 'التقارير والرقابة',
              tone: NavSemanticTone.amber,
              keywords: ['overrides', 'cashier', 'تجاوزات', 'الكاشير'],
              isComingSoon: true,
            ),
            NavScreenItem(
              id: 'below_cost_sales',
              titleAr: 'مبيعات أقل من التكلفة',
              titleEn: 'Below-Cost Sales',
              icon: Icons.warning_amber_outlined,
              domainId: 'reports',
              domainTitleAr: 'التقارير والرقابة',
              tone: NavSemanticTone.amber,
              keywords: ['below cost', 'margin', 'أقل من التكلفة'],
              isComingSoon: true,
            ),
          ],
        ),
      ],
    ),
    NavDomain(
      id: 'admin',
      titleAr: 'الإدارة والإعدادات',
      shortTitleAr: 'الإدارة',
      icon: Icons.admin_panel_settings_outlined,
      tone: NavSemanticTone.rose,
      groups: [
        NavGroup(
          id: 'admin_system',
          titleAr: 'النظام',
          items: [
            NavScreenItem(
              id: 'audit_log',
              titleAr: 'سجل الرقابة والمراجعة',
              titleEn: 'Audit Log',
              icon: Icons.verified_user_outlined,
              domainId: 'admin',
              domainTitleAr: 'الإدارة والإعدادات',
              tone: NavSemanticTone.rose,
              keywords: ['audit', 'log', 'security', 'سجل', 'الرقابة', 'المراجعة'],
            ),
            NavScreenItem(
              id: 'users_roles',
              titleAr: 'المستخدمين والصلاحيات',
              titleEn: 'Users & Permissions',
              icon: Icons.manage_accounts_outlined,
              domainId: 'admin',
              domainTitleAr: 'الإدارة والإعدادات',
              tone: NavSemanticTone.rose,
              keywords: ['users', 'roles', 'permissions', 'المستخدمين', 'الصلاحيات'],
              isComingSoon: true,
            ),
            NavScreenItem(
              id: 'supervisor_pins',
              titleAr: 'كروت المشرفين (PIN)',
              titleEn: 'Supervisor PIN Cards',
              icon: Icons.badge_outlined,
              domainId: 'admin',
              domainTitleAr: 'الإدارة والإعدادات',
              tone: NavSemanticTone.rose,
              keywords: ['pin', 'supervisor', 'cards', 'المشرفين', 'كروت'],
              isComingSoon: true,
            ),
            NavScreenItem(
              id: 'settings',
              titleAr: 'إعدادات النظام والمظهر',
              titleEn: 'System & Theme Settings',
              icon: Icons.settings_outlined,
              domainId: 'admin',
              domainTitleAr: 'الإدارة والإعدادات',
              tone: NavSemanticTone.rose,
              keywords: ['settings', 'theme', 'density', 'الإعدادات', 'المظهر'],
              moduleType: WatadModuleType.settings,
            ),
            NavScreenItem(
              id: 'backup_sync',
              titleAr: 'النسخ الاحتياطي والمزامنة',
              titleEn: 'Backup & Sync',
              icon: Icons.cloud_sync_outlined,
              domainId: 'admin',
              domainTitleAr: 'الإدارة والإعدادات',
              tone: NavSemanticTone.rose,
              keywords: ['backup', 'sync', 'database', 'النسخ الاحتياطي', 'المزامنة'],
              isComingSoon: true,
            ),
          ],
        ),
      ],
    ),
  ];

  /// Flat deduplicated list of all ERP screens (Dashboard + all domain screens).
  static final List<NavScreenItem> allScreens = List<NavScreenItem>.unmodifiable(
    [
      dashboardItem,
      for (final domain in domains)
        for (final group in domain.groups) ...group.items,
    ],
  );

  static NavScreenItem? findById(String id) {
    for (final item in allScreens) {
      if (item.id == id) return item;
    }
    return null;
  }

  static NavDomain? findDomainById(String id) {
    for (final domain in domains) {
      if (domain.id == id) return domain;
    }
    return null;
  }
}
