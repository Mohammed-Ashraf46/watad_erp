import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

enum DashboardRange {
  today('اليوم'),
  yesterday('أمس'),
  last7Days('7 أيام'),
  thisMonth('هذا الشهر');

  const DashboardRange(this.labelAr);
  final String labelAr;
}

enum DashboardChartMode {
  hourlySales('مبيعات اليوم بالساعة'),
  salesVsPurchases('المبيعات مقابل المشتريات');

  const DashboardChartMode(this.labelAr);
  final String labelAr;
}

enum DashboardDonutMode {
  paymentMethods('طرق الدفع'),
  departments('الأقسام الرئيسية');

  const DashboardDonutMode(this.labelAr);
  final String labelAr;
}

enum DashboardAlertsTab {
  lowStock('نواقص المخزون', DashboardSemanticTone.amber),
  nearExpiry('قرب الصلاحية', DashboardSemanticTone.rose),
  auditOverrides('تجاوزات الكاشير', DashboardSemanticTone.indigo);

  const DashboardAlertsTab(this.labelAr, this.tone);
  final String labelAr;
  final DashboardSemanticTone tone;
}

enum DashboardSectionId {
  kpiStrip('مؤشرات الأداء الرئيسية'),
  chartsRow('الرسوم البيانية والتحليلات'),
  liveShifts('مراقبة نقاط البيع والورديات'),
  smartAlerts('التنبيهات الذكية'),
  topProducts('الأصناف الأكثر مبيعاً'),
  recentTransactions('أحدث الحركات والفواتير');

  const DashboardSectionId(this.labelAr);
  final String labelAr;
}

enum DashboardSemanticTone {
  emerald,
  teal,
  blue,
  indigo,
  amber,
  rose;

  WatadSemanticPalette resolve(WatadColors colors) {
    return switch (this) {
      DashboardSemanticTone.emerald => colors.emerald,
      DashboardSemanticTone.teal => colors.teal,
      DashboardSemanticTone.blue => colors.blue,
      DashboardSemanticTone.indigo => colors.indigo,
      DashboardSemanticTone.amber => colors.amber,
      DashboardSemanticTone.rose => colors.rose,
    };
  }
}

@immutable
class KpiMetric {
  const KpiMetric({
    required this.id,
    required this.title,
    required this.value,
    required this.deltaPercent,
    required this.isPositiveDelta,
    required this.subtitle,
    required this.tone,
    required this.icon,
  });

  final String id;
  final String title;
  final String value;
  final String deltaPercent;
  final bool isPositiveDelta;
  final String subtitle;
  final DashboardSemanticTone tone;
  final IconData icon;
}

@immutable
class HourlySalePoint {
  const HourlySalePoint({
    required this.label,
    required this.salesEgp,
    required this.invoiceCount,
  });

  final String label;
  final double salesEgp;
  final int invoiceCount;
}

@immutable
class ComparisonPoint {
  const ComparisonPoint({
    required this.label,
    required this.salesEgp,
    required this.purchasesEgp,
  });

  final String label;
  final double salesEgp;
  final double purchasesEgp;
}

@immutable
class CategorySlice {
  const CategorySlice({
    required this.label,
    required this.amountEgp,
    required this.percentage,
    required this.tone,
  });

  final String label;
  final double amountEgp;
  final double percentage;
  final DashboardSemanticTone tone;
}

@immutable
class LiveShiftItem {
  const LiveShiftItem({
    required this.terminalCode,
    required this.cashierName,
    required this.shiftStart,
    required this.drawerSalesEgp,
    required this.isOnline,
    this.pendingSyncCount = 0,
  });

  final String terminalCode;
  final String cashierName;
  final String shiftStart;
  final double drawerSalesEgp;
  final bool isOnline;
  final int pendingSyncCount;
}

@immutable
class StockAlertItem {
  const StockAlertItem({
    required this.sku,
    required this.name,
    required this.currentQty,
    required this.minQty,
    required this.unit,
  });

  final String sku;
  final String name;
  final int currentQty;
  final int minQty;
  final String unit;
}

@immutable
class ExpiryAlertItem {
  const ExpiryAlertItem({
    required this.name,
    required this.batchCode,
    required this.daysRemaining,
    required this.qtyAtRisk,
  });

  final String name;
  final String batchCode;
  final int daysRemaining;
  final int qtyAtRisk;
}

@immutable
class AuditAlertItem {
  const AuditAlertItem({
    required this.actionType,
    required this.cashierName,
    required this.supervisorName,
    required this.time,
    required this.amountEgp,
    required this.tone,
  });

  final String actionType;
  final String cashierName;
  final String supervisorName;
  final String time;
  final double amountEgp;
  final DashboardSemanticTone tone;
}

@immutable
class TopProductItem {
  const TopProductItem({
    required this.rank,
    required this.name,
    required this.category,
    required this.qtySold,
    required this.totalEgp,
    required this.ratio,
    required this.tone,
  });

  final int rank;
  final String name;
  final String category;
  final int qtySold;
  final double totalEgp;
  final double ratio;
  final DashboardSemanticTone tone;
}

enum TransactionType {
  sale('بيع', DashboardSemanticTone.emerald),
  returnSale('مرتجع', DashboardSemanticTone.rose),
  purchase('شراء', DashboardSemanticTone.blue),
  expense('سند صرف', DashboardSemanticTone.indigo);

  const TransactionType(this.labelAr, this.tone);
  final String labelAr;
  final DashboardSemanticTone tone;
}

@immutable
class TransactionLineItem {
  const TransactionLineItem({
    required this.name,
    required this.qty,
    required this.unitPriceEgp,
    required this.lineTotalEgp,
  });

  final String name;
  final double qty;
  final double unitPriceEgp;
  final double lineTotalEgp;
}

@immutable
class RecentTransactionItem {
  const RecentTransactionItem({
    required this.code,
    required this.type,
    required this.partyOrCashier,
    required this.terminal,
    required this.paymentMethod,
    required this.time,
    required this.netTotalEgp,
    required this.statusLabel,
    required this.lines,
    required this.paymentBreakdown,
  });

  final String code;
  final TransactionType type;
  final String partyOrCashier;
  final String terminal;
  final String paymentMethod;
  final String time;
  final double netTotalEgp;
  final String statusLabel;
  final List<TransactionLineItem> lines;
  final Map<String, double> paymentBreakdown;
}

@immutable
class DashboardSnapshot {
  const DashboardSnapshot({
    required this.range,
    required this.kpis,
    required this.hourlySales,
    required this.salesVsPurchases,
    required this.paymentSlices,
    required this.departmentSlices,
    required this.liveShifts,
    required this.stockAlerts,
    required this.expiryAlerts,
    required this.auditAlerts,
    required this.topProducts,
    required this.recentTransactions,
  });

  final DashboardRange range;
  final List<KpiMetric> kpis;
  final List<HourlySalePoint> hourlySales;
  final List<ComparisonPoint> salesVsPurchases;
  final List<CategorySlice> paymentSlices;
  final List<CategorySlice> departmentSlices;
  final List<LiveShiftItem> liveShifts;
  final List<StockAlertItem> stockAlerts;
  final List<ExpiryAlertItem> expiryAlerts;
  final List<AuditAlertItem> auditAlerts;
  final List<TopProductItem> topProducts;
  final List<RecentTransactionItem> recentTransactions;
}

@immutable
class DashboardLayoutConfig {
  const DashboardLayoutConfig({
    required this.order,
    required this.hiddenSections,
  });

  factory DashboardLayoutConfig.defaults() {
    return const DashboardLayoutConfig(
      order: DashboardSectionId.values,
      hiddenSections: <DashboardSectionId>{},
    );
  }

  final List<DashboardSectionId> order;
  final Set<DashboardSectionId> hiddenSections;

  bool isVisible(DashboardSectionId id) => !hiddenSections.contains(id);

  DashboardLayoutConfig copyWith({
    List<DashboardSectionId>? order,
    Set<DashboardSectionId>? hiddenSections,
  }) {
    return DashboardLayoutConfig(
      order: order ?? this.order,
      hiddenSections: hiddenSections ?? this.hiddenSections,
    );
  }
}
