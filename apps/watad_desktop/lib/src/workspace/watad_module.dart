import 'package:flutter/material.dart';

/// Core ERP & POS modules available in Watad Desktop.
enum WatadModuleType {
  dashboard(
    labelAr: 'لوحة التحكم',
    labelEn: 'Dashboard',
    icon: Icons.dashboard_outlined,
    keywords: ['dashboard', 'home', 'kpi', 'لوحة', 'التحكم', 'الرئيسية'],
  ),
  pos(
    labelAr: 'نقطة البيع',
    labelEn: 'POS',
    icon: Icons.point_of_sale_outlined,
    keywords: ['pos', 'cashier', 'sale', 'نقطة', 'البيع', 'كاشير'],
  ),
  products(
    labelAr: 'الأصناف',
    labelEn: 'Products',
    icon: Icons.inventory_2_outlined,
    keywords: ['products', 'items', 'sku', 'barcode', 'الأصناف', 'المنتجات', 'باركود'],
  ),
  purchases(
    labelAr: 'المشتريات',
    labelEn: 'Purchases',
    icon: Icons.shopping_cart_outlined,
    keywords: ['purchases', 'suppliers', 'po', 'المشتريات', 'الموردين'],
  ),
  inventory(
    labelAr: 'المخزون',
    labelEn: 'Inventory',
    icon: Icons.warehouse_outlined,
    keywords: ['inventory', 'stock', 'warehouse', 'المخزون', 'المستودع', 'الجرد'],
  ),
  accounting(
    labelAr: 'الحسابات',
    labelEn: 'Accounting',
    icon: Icons.account_balance_outlined,
    keywords: ['accounting', 'ledger', 'journal', 'finance', 'الحسابات', 'المحاسبة', 'القيود'],
  ),
  settings(
    labelAr: 'الإعدادات',
    labelEn: 'Settings',
    icon: Icons.settings_outlined,
    keywords: ['settings', 'theme', 'density', 'preferences', 'الإعدادات', 'المظهر'],
  );

  const WatadModuleType({
    required this.labelAr,
    required this.labelEn,
    required this.icon,
    required this.keywords,
  });

  final String labelAr;
  final String labelEn;
  final IconData icon;
  final List<String> keywords;
}
