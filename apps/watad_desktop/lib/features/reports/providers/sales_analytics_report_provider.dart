import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../partners/providers/partners_provider.dart';
import '../../pos/models/pos_models.dart';
import '../../pos/providers/pos_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../engine/watad_report_engine.dart';
import '../models/watad_report_column.dart';
import '../models/watad_report_date_range.dart';
import '../models/watad_report_preset.dart';

const String kSalesProductsReportId = 'sales_analytics_products';
const String kSalesCategoriesReportId = 'sales_analytics_categories';
const String kSalesDailyReportId = 'sales_analytics_daily';
const String kSalesShiftsReportId = 'sales_analytics_shifts';

enum SalesAnalyticsViewMode {
  products('مبيعات الأصناف والربحية', kSalesProductsReportId),
  categories('مبيعات القطاعات والأقسام', kSalesCategoriesReportId),
  daily('ملخص المبيعات اليومي', kSalesDailyReportId),
  shifts('تقرير الورديات والكاشير', kSalesShiftsReportId);

  const SalesAnalyticsViewMode(this.labelAr, this.reportId);
  final String labelAr;
  final String reportId;

  static SalesAnalyticsViewMode fromPresetReportId(String reportId) {
    for (final v in values) {
      if (v.reportId == reportId) return v;
    }
    return SalesAnalyticsViewMode.products;
  }
}

enum SalesCategoryAggregationLevel {
  sector('حسب القطاع', 'sector'),
  department('حسب القسم', 'department'),
  group('حسب المجموعة', 'group');

  const SalesCategoryAggregationLevel(this.labelAr, this.key);
  final String labelAr;
  final String key;
}

@immutable
class ProductSalesRow {
  const ProductSalesRow({
    required this.productId,
    required this.code,
    required this.barcode,
    required this.name,
    required this.sectorName,
    required this.departmentName,
    required this.groupName,
    required this.merchandisePath,
    required this.soldQty,
    required this.returnedQty,
    required this.netQty,
    required this.grossSales,
    required this.totalDiscounts,
    required this.netSales,
    required this.cogs,
    required this.grossProfit,
    required this.profitMarginPercent,
    required this.promoSalesShare,
    required this.hasActiveOffer,
    this.product,
  });

  final String productId;
  final String code;
  final String barcode;
  final String name;
  final String sectorName;
  final String departmentName;
  final String groupName;
  final String merchandisePath;
  final double soldQty;
  final double returnedQty;
  final double netQty;
  final double grossSales;
  final double totalDiscounts;
  final double netSales;
  final double cogs;
  final double grossProfit;
  final double profitMarginPercent;
  final double promoSalesShare;
  final bool hasActiveOffer;
  final WatadProduct? product;
}

@immutable
class CategorySalesRow {
  const CategorySalesRow({
    required this.categoryId,
    required this.categoryCode,
    required this.categoryName,
    required this.hierarchyPath,
    required this.activeSkusSold,
    required this.netUnitsSold,
    required this.netSales,
    required this.revenueSharePercent,
    required this.cogs,
    required this.netProfit,
    required this.profitMarginPercent,
  });

  final String categoryId;
  final String categoryCode;
  final String categoryName;
  final String hierarchyPath;
  final int activeSkusSold;
  final double netUnitsSold;
  final double netSales;
  final double revenueSharePercent;
  final double cogs;
  final double netProfit;
  final double profitMarginPercent;
}

@immutable
class DailySalesRow {
  const DailySalesRow({
    required this.dateKey,
    required this.date,
    required this.salesInvoiceCount,
    required this.returnReceiptCount,
    required this.netUnitsSold,
    required this.averageBasketValue,
    required this.cashTotal,
    required this.cardTotal,
    required this.creditTotal,
    required this.netSalesTotal,
    required this.estimatedProfit,
    required this.marginPercent,
  });

  final String dateKey;
  final DateTime date;
  final int salesInvoiceCount;
  final int returnReceiptCount;
  final double netUnitsSold;
  final double averageBasketValue;
  final double cashTotal;
  final double cardTotal;
  final double creditTotal;
  final double netSalesTotal;
  final double estimatedProfit;
  final double marginPercent;
}

@immutable
class ShiftPerformanceRow {
  const ShiftPerformanceRow({
    required this.shiftId,
    required this.shiftCode,
    required this.cashierName,
    required this.warehouseName,
    required this.openedAt,
    this.closedAt,
    required this.status,
    required this.transactionCount,
    required this.grossSales,
    required this.returnsTotal,
    required this.netSales,
    required this.cashCollected,
    required this.cardCollected,
    required this.creditSales,
    required this.expectedDrawerCash,
    this.actualCountedCash,
    this.drawerVariance,
    required this.supervisorOverrideCount,
    required this.shift,
  });

  final String shiftId;
  final String shiftCode;
  final String cashierName;
  final String warehouseName;
  final DateTime openedAt;
  final DateTime? closedAt;
  final PosShiftStatus status;
  final int transactionCount;
  final double grossSales;
  final double returnsTotal;
  final double netSales;
  final double cashCollected;
  final double cardCollected;
  final double creditSales;
  final double expectedDrawerCash;
  final double? actualCountedCash;
  final double? drawerVariance;
  final int supervisorOverrideCount;
  final PosShift shift;
}

@immutable
class SalesAnalyticsKpis {
  const SalesAnalyticsKpis({
    required this.netSales,
    required this.netReturns,
    required this.grossProfit,
    required this.profitMarginPercent,
    required this.netInvoiceCount,
    required this.averageBasket,
    required this.totalDiscounts,
    required this.totalDrawerVariance,
    required this.totalSupervisorOverrides,
  });

  final double netSales;
  final double netReturns;
  final double grossProfit;
  final double profitMarginPercent;
  final int netInvoiceCount;
  final double averageBasket;
  final double totalDiscounts;
  final double totalDrawerVariance;
  final int totalSupervisorOverrides;
}

String _fmtSaQty(double v) => v % 1 == 0
    ? WatadProduct.formatNumber(v, decimals: 0)
    : WatadProduct.formatNumber(v, decimals: 2);

String _fmtSaMoney(double v) => '${WatadProduct.formatNumber(v)} ج.م';

String _fmtSaPct(double v) =>
    '${WatadProduct.formatNumber(v, decimals: 1)}%';

String _fmtSaDt(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

// ---------------------------------------------------------------------------
// Columns for each of the 4 switchable views
// ---------------------------------------------------------------------------

final List<WatadReportColumn<ProductSalesRow>> salesProductColumns = [
  WatadReportColumn<ProductSalesRow>(
    id: 'code',
    label: 'كود الصنف',
    category: WatadReportColumnCategory.identity,
    width: 90,
    isNumeric: true,
    stringValue: (r) => r.code,
    numericValue: (r) => double.tryParse(r.code),
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'barcode',
    label: 'الباركود',
    category: WatadReportColumnCategory.identity,
    width: 120,
    isNumeric: true,
    defaultVisible: false,
    stringValue: (r) => r.barcode.isEmpty ? '—' : r.barcode,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'name',
    label: 'اسم الصنف',
    category: WatadReportColumnCategory.identity,
    width: 220,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.name,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'merchandisePath',
    label: 'التصنيف (القطاع / القسم / المجموعة)',
    category: WatadReportColumnCategory.identity,
    width: 205,
    defaultVisible: false,
    stringValue: (r) => r.merchandisePath,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'soldQty',
    label: 'المباع',
    category: WatadReportColumnCategory.stock,
    width: 82,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaQty(r.soldQty),
    numericValue: (r) => r.soldQty,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'returnedQty',
    label: 'المرتجع',
    category: WatadReportColumnCategory.stock,
    width: 82,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaQty(r.returnedQty),
    numericValue: (r) => r.returnedQty,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'netQty',
    label: 'صافي الكمية',
    category: WatadReportColumnCategory.stock,
    width: 92,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaQty(r.netQty),
    numericValue: (r) => r.netQty,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'grossSales',
    label: 'إجمالي البيع',
    category: WatadReportColumnCategory.valuationProfit,
    width: 122,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.grossSales),
    numericValue: (r) => r.grossSales,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'totalDiscounts',
    label: 'الخصومات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 108,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.totalDiscounts),
    numericValue: (r) => r.totalDiscounts,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'netSales',
    label: 'صافي المبيعات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 132,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.netSales),
    numericValue: (r) => r.netSales,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'cogs',
    label: 'التكلفة التقديرية',
    category: WatadReportColumnCategory.pricingCost,
    width: 126,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.cogs),
    numericValue: (r) => r.cogs,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'grossProfit',
    label: 'مجمل الربح',
    category: WatadReportColumnCategory.valuationProfit,
    width: 126,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.grossProfit),
    numericValue: (r) => r.grossProfit,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'profitMarginPercent',
    label: 'هامش الربح %',
    category: WatadReportColumnCategory.valuationProfit,
    width: 104,
    alignment: TextAlign.end,
    isNumeric: true,
    isPercent: true,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) => _fmtSaPct(r.profitMarginPercent),
    numericValue: (r) => r.profitMarginPercent,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'promoSalesShare',
    label: 'مبيعات العروض',
    category: WatadReportColumnCategory.expiryPromo,
    width: 122,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.promoSalesShare),
    numericValue: (r) => r.promoSalesShare,
  ),
  WatadReportColumn<ProductSalesRow>(
    id: 'hasActiveOffer',
    label: 'حالة العرض',
    category: WatadReportColumnCategory.expiryPromo,
    width: 108,
    alignment: TextAlign.center,
    stringValue: (r) => r.hasActiveOffer ? 'عرض نشط' : 'عادي',
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      final pal = r.hasActiveOffer ? colors.emerald : colors.blue;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: r.hasActiveOffer ? pal.tintBg : colors.panel,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: r.hasActiveOffer ? pal.tintBorder : colors.border,
          ),
        ),
        child: Text(
          r.hasActiveOffer ? 'عرض نشط' : 'عادي',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                color: r.hasActiveOffer ? pal.primary : colors.textMuted,
                fontWeight: FontWeight.w700,
              ),
        ),
      );
    },
  ),
];

final List<WatadReportColumn<CategorySalesRow>> salesCategoryColumns = [
  WatadReportColumn<CategorySalesRow>(
    id: 'categoryCode',
    label: 'الكود',
    category: WatadReportColumnCategory.identity,
    width: 88,
    isNumeric: true,
    stringValue: (r) => r.categoryCode,
  ),
  WatadReportColumn<CategorySalesRow>(
    id: 'categoryName',
    label: 'القطاع / القسم / المجموعة',
    category: WatadReportColumnCategory.identity,
    width: 220,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.categoryName,
  ),
  WatadReportColumn<CategorySalesRow>(
    id: 'hierarchyPath',
    label: 'المسار',
    category: WatadReportColumnCategory.identity,
    width: 210,
    stringValue: (r) => r.hierarchyPath,
  ),
  WatadReportColumn<CategorySalesRow>(
    id: 'activeSkusSold',
    label: 'الأصناف المباعة',
    category: WatadReportColumnCategory.stock,
    width: 105,
    alignment: TextAlign.center,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.activeSkusSold}',
    numericValue: (r) => r.activeSkusSold.toDouble(),
  ),
  WatadReportColumn<CategorySalesRow>(
    id: 'netUnitsSold',
    label: 'صافي الوحدات',
    category: WatadReportColumnCategory.stock,
    width: 105,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaQty(r.netUnitsSold),
    numericValue: (r) => r.netUnitsSold,
  ),
  WatadReportColumn<CategorySalesRow>(
    id: 'netSales',
    label: 'صافي المبيعات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 138,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.netSales),
    numericValue: (r) => r.netSales,
  ),
  WatadReportColumn<CategorySalesRow>(
    id: 'revenueSharePercent',
    label: 'حصة الإيراد %',
    category: WatadReportColumnCategory.valuationProfit,
    width: 108,
    alignment: TextAlign.end,
    isNumeric: true,
    isPercent: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaPct(r.revenueSharePercent),
    numericValue: (r) => r.revenueSharePercent,
  ),
  WatadReportColumn<CategorySalesRow>(
    id: 'cogs',
    label: 'التكلفة التقديرية',
    category: WatadReportColumnCategory.pricingCost,
    width: 132,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.cogs),
    numericValue: (r) => r.cogs,
  ),
  WatadReportColumn<CategorySalesRow>(
    id: 'netProfit',
    label: 'صافي الربح',
    category: WatadReportColumnCategory.valuationProfit,
    width: 132,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.netProfit),
    numericValue: (r) => r.netProfit,
  ),
  WatadReportColumn<CategorySalesRow>(
    id: 'profitMarginPercent',
    label: 'هامش الربح %',
    category: WatadReportColumnCategory.valuationProfit,
    width: 106,
    alignment: TextAlign.end,
    isNumeric: true,
    isPercent: true,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) => _fmtSaPct(r.profitMarginPercent),
    numericValue: (r) => r.profitMarginPercent,
  ),
];

final List<WatadReportColumn<DailySalesRow>> salesDailyColumns = [
  WatadReportColumn<DailySalesRow>(
    id: 'dateKey',
    label: 'التاريخ',
    category: WatadReportColumnCategory.identity,
    width: 112,
    isNumeric: true,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.dateKey,
    numericValue: (r) => r.date.millisecondsSinceEpoch.toDouble(),
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'salesInvoiceCount',
    label: 'فواتير البيع',
    category: WatadReportColumnCategory.stock,
    width: 96,
    alignment: TextAlign.center,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.salesInvoiceCount}',
    numericValue: (r) => r.salesInvoiceCount.toDouble(),
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'returnReceiptCount',
    label: 'إيصالات الإرجاع',
    category: WatadReportColumnCategory.stock,
    width: 108,
    alignment: TextAlign.center,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.returnReceiptCount}',
    numericValue: (r) => r.returnReceiptCount.toDouble(),
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'netUnitsSold',
    label: 'صافي الوحدات',
    category: WatadReportColumnCategory.stock,
    width: 104,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaQty(r.netUnitsSold),
    numericValue: (r) => r.netUnitsSold,
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'averageBasketValue',
    label: 'متوسط الفاتورة',
    category: WatadReportColumnCategory.pricingCost,
    width: 120,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) => _fmtSaMoney(r.averageBasketValue),
    numericValue: (r) => r.averageBasketValue,
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'cashTotal',
    label: 'صافي النقدي',
    category: WatadReportColumnCategory.valuationProfit,
    width: 126,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.cashTotal),
    numericValue: (r) => r.cashTotal,
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'cardTotal',
    label: 'الفيزا',
    category: WatadReportColumnCategory.valuationProfit,
    width: 118,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.cardTotal),
    numericValue: (r) => r.cardTotal,
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'creditTotal',
    label: 'الآجل',
    category: WatadReportColumnCategory.valuationProfit,
    width: 115,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.creditTotal),
    numericValue: (r) => r.creditTotal,
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'netSalesTotal',
    label: 'صافي المبيعات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 135,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.netSalesTotal),
    numericValue: (r) => r.netSalesTotal,
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'estimatedProfit',
    label: 'الربح التقديري',
    category: WatadReportColumnCategory.valuationProfit,
    width: 128,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.estimatedProfit),
    numericValue: (r) => r.estimatedProfit,
  ),
  WatadReportColumn<DailySalesRow>(
    id: 'marginPercent',
    label: 'الهامش %',
    category: WatadReportColumnCategory.valuationProfit,
    width: 96,
    alignment: TextAlign.end,
    isNumeric: true,
    isPercent: true,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) => _fmtSaPct(r.marginPercent),
    numericValue: (r) => r.marginPercent,
  ),
];

final List<WatadReportColumn<ShiftPerformanceRow>> salesShiftColumns = [
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'shiftCode',
    label: 'كود الوردية',
    category: WatadReportColumnCategory.identity,
    width: 102,
    isNumeric: true,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.shiftCode,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'cashierName',
    label: 'الكاشير',
    category: WatadReportColumnCategory.identity,
    width: 145,
    stringValue: (r) => r.cashierName,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'warehouseName',
    label: 'الصالة / المخزن',
    category: WatadReportColumnCategory.identity,
    width: 150,
    defaultVisible: false,
    stringValue: (r) => r.warehouseName,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'openedAt',
    label: 'وقت الفتح',
    category: WatadReportColumnCategory.identity,
    width: 132,
    isNumeric: true,
    stringValue: (r) => _fmtSaDt(r.openedAt),
    numericValue: (r) => r.openedAt.millisecondsSinceEpoch.toDouble(),
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'closedAt',
    label: 'وقت التقفيل',
    category: WatadReportColumnCategory.identity,
    width: 132,
    isNumeric: true,
    defaultVisible: false,
    stringValue: (r) => r.closedAt == null ? '—' : _fmtSaDt(r.closedAt!),
    numericValue: (r) => r.closedAt?.millisecondsSinceEpoch.toDouble(),
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'status',
    label: 'الحالة',
    category: WatadReportColumnCategory.identity,
    width: 88,
    alignment: TextAlign.center,
    stringValue: (r) => r.status.labelAr,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      final open = r.status == PosShiftStatus.open;
      final pal = open ? colors.emerald : colors.blue;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          r.status.labelAr,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w800,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'transactionCount',
    label: 'العمليات',
    category: WatadReportColumnCategory.stock,
    width: 78,
    alignment: TextAlign.center,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.transactionCount}',
    numericValue: (r) => r.transactionCount.toDouble(),
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'grossSales',
    label: 'إجمالي البيع',
    category: WatadReportColumnCategory.valuationProfit,
    width: 122,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.grossSales),
    numericValue: (r) => r.grossSales,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'returnsTotal',
    label: 'المرتجعات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 112,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.returnsTotal),
    numericValue: (r) => r.returnsTotal,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'netSales',
    label: 'صافي المبيعات',
    category: WatadReportColumnCategory.valuationProfit,
    width: 132,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.netSales),
    numericValue: (r) => r.netSales,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'cashCollected',
    label: 'تحصيل نقدي',
    category: WatadReportColumnCategory.valuationProfit,
    width: 120,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.cashCollected),
    numericValue: (r) => r.cashCollected,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'cardCollected',
    label: 'فيزا',
    category: WatadReportColumnCategory.valuationProfit,
    width: 112,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.cardCollected),
    numericValue: (r) => r.cardCollected,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'creditSales',
    label: 'آجل',
    category: WatadReportColumnCategory.valuationProfit,
    width: 105,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.creditSales),
    numericValue: (r) => r.creditSales,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'expectedDrawerCash',
    label: 'النقد المتوقع',
    category: WatadReportColumnCategory.pricingCost,
    width: 125,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtSaMoney(r.expectedDrawerCash),
    numericValue: (r) => r.expectedDrawerCash,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'actualCountedCash',
    label: 'النقد المعدود',
    category: WatadReportColumnCategory.pricingCost,
    width: 125,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => r.actualCountedCash == null
        ? '—'
        : _fmtSaMoney(r.actualCountedCash!),
    numericValue: (r) => r.actualCountedCash,
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'drawerVariance',
    label: 'فرق الدرج',
    category: WatadReportColumnCategory.valuationProfit,
    width: 118,
    alignment: TextAlign.center,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) =>
        r.drawerVariance == null ? '—' : _fmtSaMoney(r.drawerVariance!),
    numericValue: (r) => r.drawerVariance,
    cellBuilder: (ctx, r, col) {
      final colors = ctx.watadColors;
      final v = r.drawerVariance;
      if (v == null) {
        return Text(
          '—',
          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
        );
      }
      final pal = v.abs() <= 0.01
          ? colors.emerald
          : (v < 0 ? colors.rose : colors.blue);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          _fmtSaMoney(v),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ctx.tabularStyle(
            Theme.of(ctx).textTheme.labelSmall?.copyWith(
                  color: pal.primary,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      );
    },
  ),
  WatadReportColumn<ShiftPerformanceRow>(
    id: 'supervisorOverrideCount',
    label: 'تجاوزات المشرف',
    category: WatadReportColumnCategory.identity,
    width: 108,
    alignment: TextAlign.center,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.supervisorOverrideCount}',
    numericValue: (r) => r.supervisorOverrideCount.toDouble(),
  ),
];

@immutable
class SalesAnalyticsReportState {
  const SalesAnalyticsReportState({
    this.viewMode = SalesAnalyticsViewMode.products,
    this.categoryLevel = SalesCategoryAggregationLevel.group,
    this.searchQuery = '',
    this.startDate,
    this.endDate,
    this.warehouseId,
    this.supplierId,
    this.paymentMethodFilter,
    this.cashierFilter,
    this.merchandiseFilter = const MerchandiseFilterSelection(),
    this.onlyActivePromos = false,
    this.sortByView = const {
      SalesAnalyticsViewMode.products: (col: 'netSales', asc: false),
      SalesAnalyticsViewMode.categories: (col: 'netSales', asc: false),
      SalesAnalyticsViewMode.daily: (col: 'dateKey', asc: false),
      SalesAnalyticsViewMode.shifts: (col: 'openedAt', asc: false),
    },
    this.visibleColumnIdsByView = const {
      SalesAnalyticsViewMode.products: [
        'code',
        'name',
        'soldQty',
        'returnedQty',
        'netQty',
        'netSales',
        'cogs',
        'grossProfit',
        'profitMarginPercent',
        'hasActiveOffer',
      ],
      SalesAnalyticsViewMode.categories: [
        'categoryCode',
        'categoryName',
        'hierarchyPath',
        'activeSkusSold',
        'netUnitsSold',
        'netSales',
        'revenueSharePercent',
        'netProfit',
        'profitMarginPercent',
      ],
      SalesAnalyticsViewMode.daily: [
        'dateKey',
        'salesInvoiceCount',
        'returnReceiptCount',
        'netUnitsSold',
        'averageBasketValue',
        'cashTotal',
        'cardTotal',
        'creditTotal',
        'netSalesTotal',
        'estimatedProfit',
        'marginPercent',
      ],
      SalesAnalyticsViewMode.shifts: [
        'shiftCode',
        'cashierName',
        'openedAt',
        'status',
        'transactionCount',
        'returnsTotal',
        'netSales',
        'cashCollected',
        'cardCollected',
        'expectedDrawerCash',
        'actualCountedCash',
        'drawerVariance',
        'supervisorOverrideCount',
      ],
    },
    this.activePresetIdByView = const {},
  });

  final SalesAnalyticsViewMode viewMode;
  final SalesCategoryAggregationLevel categoryLevel;
  final String searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? warehouseId;
  final String? supplierId;
  final PosPaymentMethod? paymentMethodFilter;
  final String? cashierFilter;
  final MerchandiseFilterSelection merchandiseFilter;
  final bool onlyActivePromos;
  final Map<SalesAnalyticsViewMode, ({String? col, bool asc})> sortByView;
  final Map<SalesAnalyticsViewMode, List<String>> visibleColumnIdsByView;
  final Map<SalesAnalyticsViewMode, String?> activePresetIdByView;

  String? get activeSortCol => sortByView[viewMode]?.col;
  bool get activeSortAsc => sortByView[viewMode]?.asc ?? false;
  List<String> get activeVisibleIds =>
      visibleColumnIdsByView[viewMode] ?? const [];
  String? get activePresetId => activePresetIdByView[viewMode];

  List<WatadReportColumn<ProductSalesRow>> get visibleProductCols {
    final ids = visibleColumnIdsByView[SalesAnalyticsViewMode.products] ?? [];
    final map = {for (final c in salesProductColumns) c.id: c};
    return [for (final id in ids) if (map.containsKey(id)) map[id]!];
  }

  List<WatadReportColumn<CategorySalesRow>> get visibleCategoryCols {
    final ids = visibleColumnIdsByView[SalesAnalyticsViewMode.categories] ?? [];
    final map = {for (final c in salesCategoryColumns) c.id: c};
    return [for (final id in ids) if (map.containsKey(id)) map[id]!];
  }

  List<WatadReportColumn<DailySalesRow>> get visibleDailyCols {
    final ids = visibleColumnIdsByView[SalesAnalyticsViewMode.daily] ?? [];
    final map = {for (final c in salesDailyColumns) c.id: c};
    return [for (final id in ids) if (map.containsKey(id)) map[id]!];
  }

  List<WatadReportColumn<ShiftPerformanceRow>> get visibleShiftCols {
    final ids = visibleColumnIdsByView[SalesAnalyticsViewMode.shifts] ?? [];
    final map = {for (final c in salesShiftColumns) c.id: c};
    return [for (final id in ids) if (map.containsKey(id)) map[id]!];
  }

  int get activeFilterCount {
    var c = 0;
    if (searchQuery.trim().isNotEmpty) c++;
    if (startDate != null || endDate != null) c++;
    if (warehouseId != null) c++;
    if (supplierId != null) c++;
    if (paymentMethodFilter != null) c++;
    if (cashierFilter != null) c++;
    if (!merchandiseFilter.isEmpty) c++;
    if (onlyActivePromos) c++;
    return c;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  SalesAnalyticsReportState copyWith({
    SalesAnalyticsViewMode? viewMode,
    SalesCategoryAggregationLevel? categoryLevel,
    String? searchQuery,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? warehouseId,
    bool clearWarehouse = false,
    String? supplierId,
    bool clearSupplier = false,
    PosPaymentMethod? paymentMethodFilter,
    bool clearPaymentMethod = false,
    String? cashierFilter,
    bool clearCashier = false,
    MerchandiseFilterSelection? merchandiseFilter,
    bool? onlyActivePromos,
    Map<SalesAnalyticsViewMode, ({String? col, bool asc})>? sortByView,
    Map<SalesAnalyticsViewMode, List<String>>? visibleColumnIdsByView,
    Map<SalesAnalyticsViewMode, String?>? activePresetIdByView,
  }) {
    return SalesAnalyticsReportState(
      viewMode: viewMode ?? this.viewMode,
      categoryLevel: categoryLevel ?? this.categoryLevel,
      searchQuery: searchQuery ?? this.searchQuery,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      warehouseId: clearWarehouse ? null : (warehouseId ?? this.warehouseId),
      supplierId: clearSupplier ? null : (supplierId ?? this.supplierId),
      paymentMethodFilter: clearPaymentMethod
          ? null
          : (paymentMethodFilter ?? this.paymentMethodFilter),
      cashierFilter:
          clearCashier ? null : (cashierFilter ?? this.cashierFilter),
      merchandiseFilter: merchandiseFilter ?? this.merchandiseFilter,
      onlyActivePromos: onlyActivePromos ?? this.onlyActivePromos,
      sortByView: sortByView ?? this.sortByView,
      visibleColumnIdsByView:
          visibleColumnIdsByView ?? this.visibleColumnIdsByView,
      activePresetIdByView: activePresetIdByView ?? this.activePresetIdByView,
    );
  }
}

/// Pure multi-view Sales, Profitability & Shifts analytics engine.
abstract final class SalesAnalyticsReportEngine {
  static List<PosTransaction> filterTransactions({
    required List<PosTransaction> transactions,
    required SalesAnalyticsReportState filter,
  }) {
    return [
      for (final tx in transactions)
        if (_txMatches(tx, filter)) tx,
    ];
  }

  static bool _txMatches(
    PosTransaction tx,
    SalesAnalyticsReportState f,
  ) {
    if (!WatadReportDateRangeHelper.matchesDateRange(
      tx.timestamp,
      startDate: f.startDate,
      endDate: f.endDate,
    )) {
      return false;
    }
    if (f.warehouseId != null && tx.warehouseId != f.warehouseId) return false;
    if (f.paymentMethodFilter != null &&
        tx.paymentMethod != f.paymentMethodFilter) {
      return false;
    }
    if (f.cashierFilter != null && tx.cashierName != f.cashierFilter) {
      return false;
    }
    return true;
  }

  static List<ProductSalesRow> aggregateProductSales({
    required List<PosTransaction> filteredTransactions,
    required List<WatadProduct> products,
    required MerchandiseHierarchyResolver resolver,
    required Set<String> activeOfferProductIds,
    required SalesAnalyticsReportState filter,
    String? supplierNameFilter,
  }) {
    final prodById = {for (final p in products) p.id: p};
    final accum = <String, _ProductSalesAccum>{};

    for (final tx in filteredTransactions) {
      final sign = tx.mode == PosMode.sale ? 1.0 : -1.0;
      for (final line in tx.lines) {
        final prod = prodById[line.productId];
        if (supplierNameFilter != null && supplierNameFilter.isNotEmpty) {
          final target = supplierNameFilter.trim().toLowerCase();
          final matchesPrimary =
              prod != null && prod.primarySupplierName.trim().toLowerCase() == target;
          if (!matchesPrimary) continue;
        }
        if (!filter.merchandiseFilter.isEmpty) {
          if (!resolver.matchesFilter(
            productCategoryId: prod?.categoryId,
            sectorId: filter.merchandiseFilter.sectorId,
            departmentId: filter.merchandiseFilter.departmentId,
            groupId: filter.merchandiseFilter.groupId,
          )) {
            continue;
          }
        }
        final hasOffer =
            activeOfferProductIds.contains(line.productId) || line.isPromoApplied;
        if (filter.onlyActivePromos && !hasOffer) continue;

        final acc = accum.putIfAbsent(
          line.productId,
          () => _ProductSalesAccum(
            productId: line.productId,
            code: line.productCode,
            barcode: line.barcodeScanned ??
                (prod != null && prod.baseUnit.barcodes.isNotEmpty
                    ? prod.baseUnit.barcodes.first.barcode
                    : ''),
            name: prod?.nameAr ?? line.productName,
            product: prod,
            path: resolver.resolvePath(prod?.categoryId),
            hasActiveOffer: activeOfferProductIds.contains(line.productId),
          ),
        );

        final pieces = line.qty * line.conversionFactor;
        final allocTxDiscount = tx.subtotal > 0
            ? tx.discountAmount * (line.netLineTotal / tx.subtotal)
            : 0.0;
        final lineNet = math.max(0.0, line.netLineTotal - allocTxDiscount);
        final lineGrossBeforeDisc =
            math.max(lineNet, line.qty * line.originalCatalogPrice);
        final lineDiscounts = math.max(0.0, lineGrossBeforeDisc - lineNet);
        final unitPieceCost = prod != null
            ? prod.averageCost
            : (line.conversionFactor > 0
                ? line.costSnapshot / line.conversionFactor
                : line.costSnapshot);

        if (sign > 0) {
          acc.soldQty += pieces;
          acc.grossSales += lineGrossBeforeDisc;
          acc.totalDiscounts += lineDiscounts;
          acc.netSales += lineNet;
          acc.cogs += pieces * unitPieceCost;
          if (line.isPromoApplied) {
            acc.promoSalesShare += lineNet;
          }
        } else {
          acc.returnedQty += pieces;
          acc.netSales -= lineNet;
          acc.cogs -= pieces * unitPieceCost;
        }
      }
    }

    final q = filter.searchQuery.trim().toLowerCase();
    final rows = <ProductSalesRow>[];
    for (final a in accum.values) {
      final path = a.path;
      final sectorName = path.sector?.nameAr ?? 'غير مصنف';
      final deptName = path.department?.nameAr ?? '—';
      final groupName = path.group?.nameAr ?? '—';
      final breadcrumb =
          path.fullBreadcrumb.isEmpty ? 'غير مصنف' : path.fullBreadcrumb;

      if (q.isNotEmpty) {
        final hit = a.name.toLowerCase().contains(q) ||
            a.code.toLowerCase().contains(q) ||
            a.barcode.toLowerCase().contains(q) ||
            breadcrumb.toLowerCase().contains(q);
        if (!hit) continue;
      }

      final netQty = a.soldQty - a.returnedQty;
      final profit = a.netSales - a.cogs;
      final margin = a.netSales.abs() < 0.01
          ? 0.0
          : (profit / a.netSales) * 100.0;

      rows.add(
        ProductSalesRow(
          productId: a.productId,
          code: a.code,
          barcode: a.barcode,
          name: a.name,
          sectorName: sectorName,
          departmentName: deptName,
          groupName: groupName,
          merchandisePath: breadcrumb,
          soldQty: a.soldQty,
          returnedQty: a.returnedQty,
          netQty: netQty,
          grossSales: a.grossSales,
          totalDiscounts: a.totalDiscounts,
          netSales: a.netSales,
          cogs: a.cogs,
          grossProfit: profit,
          profitMarginPercent: margin,
          promoSalesShare: a.promoSalesShare,
          hasActiveOffer: a.hasActiveOffer,
          product: a.product,
        ),
      );
    }

    return List.unmodifiable(rows);
  }

  static List<CategorySalesRow> aggregateCategorySales({
    required List<ProductSalesRow> productSalesRows,
    required MerchandiseHierarchyResolver resolver,
    required SalesCategoryAggregationLevel level,
    required SalesAnalyticsReportState filter,
  }) {
    final accum = <String, _CategorySalesAccum>{};
    var totalNetSales = 0.0;

    for (final r in productSalesRows) {
      totalNetSales += r.netSales;
      final path = resolver.resolvePath(r.product?.categoryId);
      final WatadCategoryNode? node = switch (level) {
        SalesCategoryAggregationLevel.sector => path.sector,
        SalesCategoryAggregationLevel.department =>
          path.department ?? path.sector,
        SalesCategoryAggregationLevel.group =>
          path.group ?? path.department ?? path.sector,
      };
      final key = node?.id ?? 'uncategorized';
      final acc = accum.putIfAbsent(
        key,
        () => _CategorySalesAccum(
          categoryId: key,
          code: node?.code ?? '—',
          name: node?.nameAr ?? 'غير مصنف',
          hierarchyPath: path.fullBreadcrumb.isEmpty
              ? 'غير مصنف'
              : path.fullBreadcrumb,
        ),
      );
      acc.skus.add(r.productId);
      acc.netUnits += r.netQty;
      acc.netSales += r.netSales;
      acc.cogs += r.cogs;
    }

    final q = filter.searchQuery.trim().toLowerCase();
    final rows = <CategorySalesRow>[];
    for (final a in accum.values) {
      if (q.isNotEmpty) {
        final hit = a.name.toLowerCase().contains(q) ||
            a.code.toLowerCase().contains(q) ||
            a.hierarchyPath.toLowerCase().contains(q);
        if (!hit) continue;
      }
      final profit = a.netSales - a.cogs;
      final share = totalNetSales.abs() < 0.01
          ? 0.0
          : (a.netSales / totalNetSales) * 100.0;
      final margin = a.netSales.abs() < 0.01
          ? 0.0
          : (profit / a.netSales) * 100.0;

      rows.add(
        CategorySalesRow(
          categoryId: a.categoryId,
          categoryCode: a.code,
          categoryName: a.name,
          hierarchyPath: a.hierarchyPath,
          activeSkusSold: a.skus.length,
          netUnitsSold: a.netUnits,
          netSales: a.netSales,
          revenueSharePercent: share,
          cogs: a.cogs,
          netProfit: profit,
          profitMarginPercent: margin,
        ),
      );
    }

    return List.unmodifiable(rows);
  }

  static List<DailySalesRow> aggregateDailySales({
    required List<PosTransaction> filteredTransactions,
    required List<WatadProduct> products,
    required SalesAnalyticsReportState filter,
  }) {
    final prodById = {for (final p in products) p.id: p};
    final accum = <String, _DailySalesAccum>{};

    for (final tx in filteredTransactions) {
      final d = tx.timestamp;
      final dateKey = WatadReportDateRangeHelper.formatYmd(d);
      final dayOnly = DateTime(d.year, d.month, d.day);
      final acc = accum.putIfAbsent(
        dateKey,
        () => _DailySalesAccum(dateKey: dateKey, date: dayOnly),
      );

      final isSale = tx.mode == PosMode.sale;
      final sign = isSale ? 1.0 : -1.0;
      if (isSale) {
        acc.salesCount++;
        acc.cashTotal += tx.cashAmount > 0 ||
                tx.cardAmount > 0 ||
                tx.creditAmount > 0
            ? tx.cashAmount
            : (tx.paymentMethod == PosPaymentMethod.cash ? tx.netTotal : 0.0);
        acc.cardTotal += tx.cardAmount > 0
            ? tx.cardAmount
            : (tx.paymentMethod == PosPaymentMethod.card ? tx.netTotal : 0.0);
        acc.creditTotal += tx.creditAmount > 0
            ? tx.creditAmount
            : (tx.paymentMethod == PosPaymentMethod.credit ? tx.netTotal : 0.0);
        acc.netSalesTotal += tx.netTotal;
      } else {
        acc.returnCount++;
        acc.cashTotal -= tx.cashAmount > 0 ||
                tx.cardAmount > 0 ||
                tx.creditAmount > 0
            ? tx.cashAmount
            : (tx.paymentMethod == PosPaymentMethod.cash ? tx.netTotal : 0.0);
        acc.cardTotal -= tx.cardAmount;
        acc.creditTotal -= tx.creditAmount;
        acc.netSalesTotal -= tx.netTotal;
      }

      var lineCogs = 0.0;
      for (final line in tx.lines) {
        final pieces = line.qty * line.conversionFactor;
        acc.netUnitsSold += sign * pieces;
        final prod = prodById[line.productId];
        final unitPieceCost = prod != null
            ? prod.averageCost
            : (line.conversionFactor > 0
                ? line.costSnapshot / line.conversionFactor
                : line.costSnapshot);
        lineCogs += pieces * unitPieceCost;
      }
      acc.totalCogs += sign * lineCogs;
    }

    final q = filter.searchQuery.trim().toLowerCase();
    return [
      for (final a in accum.values)
        if (q.isEmpty || a.dateKey.contains(q))
          () {
            final profit = a.netSalesTotal - a.totalCogs;
            final avgBasket = a.salesCount == 0
                ? 0.0
                : a.netSalesTotal / a.salesCount;
            final margin = a.netSalesTotal.abs() < 0.01
                ? 0.0
                : (profit / a.netSalesTotal) * 100.0;
            return DailySalesRow(
              dateKey: a.dateKey,
              date: a.date,
              salesInvoiceCount: a.salesCount,
              returnReceiptCount: a.returnCount,
              netUnitsSold: a.netUnitsSold,
              averageBasketValue: avgBasket,
              cashTotal: a.cashTotal,
              cardTotal: a.cardTotal,
              creditTotal: a.creditTotal,
              netSalesTotal: a.netSalesTotal,
              estimatedProfit: profit,
              marginPercent: margin,
            );
          }(),
    ];
  }

  static List<ShiftPerformanceRow> aggregateShiftPerformance({
    required List<PosShift> shifts,
    required List<PosTransaction> allTransactions,
    required List<AuditEvent> auditEvents,
    required SalesAnalyticsReportState filter,
    DateTime? now,
  }) {
    final refNow = now ?? DateTime.now();
    final txByShift = <String, List<PosTransaction>>{};
    for (final tx in allTransactions) {
      txByShift.putIfAbsent(tx.shiftId, () => []).add(tx);
    }

    final q = filter.searchQuery.trim().toLowerCase();
    final rows = <ShiftPerformanceRow>[];

    for (final s in shifts) {
      if (!WatadReportDateRangeHelper.matchesDateRange(
        s.openedAt,
        startDate: filter.startDate,
        endDate: filter.endDate,
      )) {
        continue;
      }
      if (filter.warehouseId != null && s.warehouseId != filter.warehouseId) {
        continue;
      }
      if (filter.cashierFilter != null &&
          s.cashierName != filter.cashierFilter) {
        continue;
      }
      if (q.isNotEmpty) {
        final hit = s.code.toLowerCase().contains(q) ||
            s.cashierName.toLowerCase().contains(q) ||
            s.warehouseName.toLowerCase().contains(q);
        if (!hit) continue;
      }

      final shiftTxs = txByShift[s.id] ?? const <PosTransaction>[];
      var computedGross = 0.0;
      var computedReturns = 0.0;
      var computedCash = 0.0;
      var computedCard = 0.0;
      var computedCredit = 0.0;
      for (final tx in shiftTxs) {
        if (tx.mode == PosMode.sale) {
          computedGross += tx.netTotal;
          computedCash += tx.cashAmount > 0 ||
                  tx.cardAmount > 0 ||
                  tx.creditAmount > 0
              ? tx.cashAmount
              : (tx.paymentMethod == PosPaymentMethod.cash ? tx.netTotal : 0.0);
          computedCard += tx.cardAmount > 0
              ? tx.cardAmount
              : (tx.paymentMethod == PosPaymentMethod.card ? tx.netTotal : 0.0);
          computedCredit += tx.creditAmount > 0
              ? tx.creditAmount
              : (tx.paymentMethod == PosPaymentMethod.credit
                  ? tx.netTotal
                  : 0.0);
        } else {
          computedReturns += tx.netTotal;
        }
      }

      final grossSales =
          s.grossSalesTotal > 0 ? s.grossSalesTotal : computedGross;
      final returnsTotal =
          s.totalCashReturns > 0 ? s.totalCashReturns : computedReturns;
      final cashCollected =
          s.totalCashSales > 0 ? s.totalCashSales : computedCash;
      final cardCollected =
          s.totalCardSales > 0 ? s.totalCardSales : computedCard;
      final creditSales =
          s.totalCreditSales > 0 ? s.totalCreditSales : computedCredit;
      final txCount = (s.salesCount + s.returnsCount) > 0
          ? (s.salesCount + s.returnsCount)
          : shiftTxs.length;

      final shiftEnd = s.closedAt ?? refNow;
      final overrideCount = auditEvents.where((e) {
        if (e.module != AuditModule.pos) return false;
        final isShiftActorOrEntity =
            e.entityId == s.id || e.actorName == s.cashierName;
        if (!isShiftActorOrEntity) return false;
        if (e.timestamp.isBefore(s.openedAt) || e.timestamp.isAfter(shiftEnd)) {
          return false;
        }
        final isOverride = e.severity != AuditSeverity.info ||
            e.action == AuditAction.deleted ||
            e.summaryAr.contains('مشرف') ||
            e.summaryAr.contains('PIN') ||
            e.summaryAr.contains('تجاوز') ||
            e.entityType.contains('override');
        return isOverride;
      }).length;

      rows.add(
        ShiftPerformanceRow(
          shiftId: s.id,
          shiftCode: s.code,
          cashierName: s.cashierName,
          warehouseName: s.warehouseName,
          openedAt: s.openedAt,
          closedAt: s.closedAt,
          status: s.status,
          transactionCount: txCount,
          grossSales: grossSales,
          returnsTotal: returnsTotal,
          netSales: grossSales - returnsTotal,
          cashCollected: cashCollected,
          cardCollected: cardCollected,
          creditSales: creditSales,
          expectedDrawerCash: s.expectedDrawerCash,
          actualCountedCash: s.actualClosingCash,
          drawerVariance: s.cashVariance,
          supervisorOverrideCount: overrideCount,
          shift: s,
        ),
      );
    }

    return List.unmodifiable(rows);
  }

  static SalesAnalyticsKpis computeKpis({
    required List<PosTransaction> filteredTransactions,
    required List<ProductSalesRow> productRows,
    required List<ShiftPerformanceRow> shiftRows,
  }) {
    var netSales = 0.0;
    var netReturns = 0.0;
    var discounts = 0.0;
    var saleCount = 0;

    for (final tx in filteredTransactions) {
      if (tx.mode == PosMode.sale) {
        saleCount++;
        netSales += tx.netTotal;
        discounts += tx.discountAmount +
            tx.lines.fold(
              0.0,
              (s, l) => s + l.promoSavings + l.lineDiscountAmount,
            );
      } else {
        netReturns += tx.netTotal;
      }
    }

    final profit =
        productRows.fold<double>(0.0, (s, r) => s + r.grossProfit);
    final prodNetSales =
        productRows.fold<double>(0.0, (s, r) => s + r.netSales);
    final effectiveNetSales = prodNetSales != 0 ? prodNetSales : (netSales - netReturns);
    final margin = effectiveNetSales.abs() < 0.01
        ? 0.0
        : (profit / effectiveNetSales) * 100.0;
    final avgBasket = saleCount == 0 ? 0.0 : netSales / saleCount;
    final totalVar = shiftRows.fold<double>(
      0.0,
      (s, r) => s + (r.drawerVariance ?? 0.0),
    );
    final overrides = shiftRows.fold<int>(
      0,
      (s, r) => s + r.supervisorOverrideCount,
    );

    return SalesAnalyticsKpis(
      netSales: netSales - netReturns,
      netReturns: netReturns,
      grossProfit: profit,
      profitMarginPercent: margin,
      netInvoiceCount: saleCount,
      averageBasket: avgBasket,
      totalDiscounts: discounts,
      totalDrawerVariance: totalVar,
      totalSupervisorOverrides: overrides,
    );
  }
}

class _ProductSalesAccum {
  _ProductSalesAccum({
    required this.productId,
    required this.code,
    required this.barcode,
    required this.name,
    required this.product,
    required this.path,
    required this.hasActiveOffer,
  });

  final String productId;
  final String code;
  final String barcode;
  final String name;
  final WatadProduct? product;
  final ResolvedMerchandisePath path;
  final bool hasActiveOffer;
  double soldQty = 0;
  double returnedQty = 0;
  double grossSales = 0;
  double totalDiscounts = 0;
  double netSales = 0;
  double cogs = 0;
  double promoSalesShare = 0;
}

class _CategorySalesAccum {
  _CategorySalesAccum({
    required this.categoryId,
    required this.code,
    required this.name,
    required this.hierarchyPath,
  });

  final String categoryId;
  final String code;
  final String name;
  final String hierarchyPath;
  final Set<String> skus = {};
  double netUnits = 0;
  double netSales = 0;
  double cogs = 0;
}

class _DailySalesAccum {
  _DailySalesAccum({required this.dateKey, required this.date});

  final String dateKey;
  final DateTime date;
  int salesCount = 0;
  int returnCount = 0;
  double netUnitsSold = 0;
  double cashTotal = 0;
  double cardTotal = 0;
  double creditTotal = 0;
  double netSalesTotal = 0;
  double totalCogs = 0;
}

class SalesAnalyticsReportNotifier extends Notifier<SalesAnalyticsReportState> {
  @override
  SalesAnalyticsReportState build() => const SalesAnalyticsReportState();

  void setViewMode(SalesAnalyticsViewMode mode) =>
      state = state.copyWith(viewMode: mode);

  void setCategoryLevel(SalesCategoryAggregationLevel level) =>
      state = state.copyWith(categoryLevel: level);

  void setSearchQuery(String v) => state = state.copyWith(searchQuery: v);

  void setDateRange(DateTime? start, DateTime? end) => state = state.copyWith(
        startDate: start,
        clearStartDate: start == null,
        endDate: end,
        clearEndDate: end == null,
      );

  void setWarehouseId(String? id) => state =
      state.copyWith(warehouseId: id, clearWarehouse: id == null);

  void setSupplierId(String? id) => state =
      state.copyWith(supplierId: id, clearSupplier: id == null);

  void setPaymentMethod(PosPaymentMethod? m) => state = state.copyWith(
        paymentMethodFilter: m,
        clearPaymentMethod: m == null,
      );

  void setCashier(String? cashier) => state = state.copyWith(
        cashierFilter: cashier,
        clearCashier: cashier == null,
      );

  void setMerchandiseFilter(MerchandiseFilterSelection selection) =>
      state = state.copyWith(merchandiseFilter: selection);

  void setOnlyActivePromos(bool v) =>
      state = state.copyWith(onlyActivePromos: v);

  void toggleSort(String columnId) {
    final mode = state.viewMode;
    final cur = state.sortByView[mode];
    final nextAsc = cur?.col == columnId ? !cur!.asc : true;
    final nextSortMap =
        Map<SalesAnalyticsViewMode, ({String? col, bool asc})>.from(
      state.sortByView,
    );
    nextSortMap[mode] = (col: columnId, asc: nextAsc);

    final nextPresetMap = Map<SalesAnalyticsViewMode, String?>.from(
      state.activePresetIdByView,
    );
    nextPresetMap[mode] = null;

    state = state.copyWith(
      sortByView: nextSortMap,
      activePresetIdByView: nextPresetMap,
    );
  }

  void setVisibleColumnsForCurrentView(List<String> ids) {
    if (ids.isEmpty) return;
    final mode = state.viewMode;
    final nextCols = Map<SalesAnalyticsViewMode, List<String>>.from(
      state.visibleColumnIdsByView,
    );
    nextCols[mode] = List.unmodifiable(ids);

    final nextPresetMap = Map<SalesAnalyticsViewMode, String?>.from(
      state.activePresetIdByView,
    );
    nextPresetMap[mode] = null;

    state = state.copyWith(
      visibleColumnIdsByView: nextCols,
      activePresetIdByView: nextPresetMap,
    );
  }

  void applyPreset(WatadReportPreset preset) {
    final mode = SalesAnalyticsViewMode.fromPresetReportId(preset.reportId);
    final nextCols = Map<SalesAnalyticsViewMode, List<String>>.from(
      state.visibleColumnIdsByView,
    );
    nextCols[mode] = List.unmodifiable(preset.visibleColumnIds);

    final nextSort =
        Map<SalesAnalyticsViewMode, ({String? col, bool asc})>.from(
      state.sortByView,
    );
    nextSort[mode] = (col: preset.sortColumnId, asc: preset.sortAscending);

    final nextPreset = Map<SalesAnalyticsViewMode, String?>.from(
      state.activePresetIdByView,
    );
    nextPreset[mode] = preset.id;

    state = state.copyWith(
      viewMode: mode,
      visibleColumnIdsByView: nextCols,
      sortByView: nextSort,
      activePresetIdByView: nextPreset,
    );
  }

  void resetFilters() {
    state = state.copyWith(
      searchQuery: '',
      clearStartDate: true,
      clearEndDate: true,
      clearWarehouse: true,
      clearSupplier: true,
      clearPaymentMethod: true,
      clearCashier: true,
      merchandiseFilter: const MerchandiseFilterSelection(),
      onlyActivePromos: false,
    );
  }
}

final salesAnalyticsReportProvider = NotifierProvider<
    SalesAnalyticsReportNotifier, SalesAnalyticsReportState>(
  SalesAnalyticsReportNotifier.new,
);

final salesFilteredTransactionsProvider = Provider<List<PosTransaction>>((ref) {
  final txs = ref.watch(posTransactionsProvider);
  final filter = ref.watch(salesAnalyticsReportProvider);
  return SalesAnalyticsReportEngine.filterTransactions(
    transactions: txs,
    filter: filter,
  );
});

final salesProductRowsRawProvider = Provider<List<ProductSalesRow>>((ref) {
  final txs = ref.watch(salesFilteredTransactionsProvider);
  final products = ref.watch(productsProvider).products;
  final partners = ref.watch(partnersProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);
  final activeOfferIds =
      ref.watch(activeProductOffersProvider).keys.toSet();
  final filter = ref.watch(salesAnalyticsReportProvider);

  String? supplierName;
  if (filter.supplierId != null) {
    for (final p in partners) {
      if (p.id == filter.supplierId) {
        supplierName = p.nameAr;
        break;
      }
    }
  }

  return SalesAnalyticsReportEngine.aggregateProductSales(
    filteredTransactions: txs,
    products: products,
    resolver: resolver,
    activeOfferProductIds: activeOfferIds,
    filter: filter,
    supplierNameFilter: supplierName,
  );
});

final salesProductResultProvider =
    Provider<WatadReportResult<ProductSalesRow>>((ref) {
  final rows = ref.watch(salesProductRowsRawProvider);
  final state = ref.watch(salesAnalyticsReportProvider);
  final sort = state.sortByView[SalesAnalyticsViewMode.products];
  return WatadReportEngine.process<ProductSalesRow>(
    rows: rows,
    visibleColumns: state.visibleProductCols,
    sortColumnId: sort?.col,
    sortAscending: sort?.asc ?? false,
  );
});

final salesCategoryResultProvider =
    Provider<WatadReportResult<CategorySalesRow>>((ref) {
  final prodRows = ref.watch(salesProductRowsRawProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);
  final state = ref.watch(salesAnalyticsReportProvider);
  final rows = SalesAnalyticsReportEngine.aggregateCategorySales(
    productSalesRows: prodRows,
    resolver: resolver,
    level: state.categoryLevel,
    filter: state,
  );
  final sort = state.sortByView[SalesAnalyticsViewMode.categories];
  return WatadReportEngine.process<CategorySalesRow>(
    rows: rows,
    visibleColumns: state.visibleCategoryCols,
    sortColumnId: sort?.col,
    sortAscending: sort?.asc ?? false,
  );
});

final salesDailyResultProvider =
    Provider<WatadReportResult<DailySalesRow>>((ref) {
  final txs = ref.watch(salesFilteredTransactionsProvider);
  final products = ref.watch(productsProvider).products;
  final state = ref.watch(salesAnalyticsReportProvider);
  final rows = SalesAnalyticsReportEngine.aggregateDailySales(
    filteredTransactions: txs,
    products: products,
    filter: state,
  );
  final sort = state.sortByView[SalesAnalyticsViewMode.daily];
  return WatadReportEngine.process<DailySalesRow>(
    rows: rows,
    visibleColumns: state.visibleDailyCols,
    sortColumnId: sort?.col,
    sortAscending: sort?.asc ?? false,
  );
});

final salesShiftResultProvider =
    Provider<WatadReportResult<ShiftPerformanceRow>>((ref) {
  final shifts = ref.watch(posShiftsProvider);
  final txs = ref.watch(posTransactionsProvider);
  final events = ref.watch(auditLogProvider);
  final state = ref.watch(salesAnalyticsReportProvider);
  final rows = SalesAnalyticsReportEngine.aggregateShiftPerformance(
    shifts: shifts,
    allTransactions: txs,
    auditEvents: events,
    filter: state,
  );
  final sort = state.sortByView[SalesAnalyticsViewMode.shifts];
  return WatadReportEngine.process<ShiftPerformanceRow>(
    rows: rows,
    visibleColumns: state.visibleShiftCols,
    sortColumnId: sort?.col,
    sortAscending: sort?.asc ?? false,
  );
});

final salesAnalyticsKpiProvider = Provider<SalesAnalyticsKpis>((ref) {
  final txs = ref.watch(salesFilteredTransactionsProvider);
  final prodRows = ref.watch(salesProductRowsRawProvider);
  final shiftRows = ref.watch(salesShiftResultProvider).flatRows;
  return SalesAnalyticsReportEngine.computeKpis(
    filteredTransactions: txs,
    productRows: prodRows,
    shiftRows: shiftRows,
  );
});
