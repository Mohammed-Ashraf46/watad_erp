import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../pos/models/pos_models.dart';
import '../../pos/providers/pos_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../purchasing/models/purchase_invoice_models.dart';
import '../../purchasing/models/purchase_order_models.dart';
import '../../purchasing/providers/purchase_invoices_provider.dart';
import '../../purchasing/providers/purchase_orders_provider.dart';
import '../models/dashboard_models.dart';

@immutable
class DashboardState {
  const DashboardState({
    required this.range,
    this.chartMode = DashboardChartMode.hourlySales,
    this.donutMode = DashboardDonutMode.paymentMethods,
    this.alertsTab = DashboardAlertsTab.lowStock,
    this.selectedTransaction,
    required this.layoutConfig,
  });

  final DashboardRange range;
  final DashboardChartMode chartMode;
  final DashboardDonutMode donutMode;
  final DashboardAlertsTab alertsTab;
  final RecentTransactionItem? selectedTransaction;
  final DashboardLayoutConfig layoutConfig;

  DashboardState copyWith({
    DashboardRange? range,
    DashboardChartMode? chartMode,
    DashboardDonutMode? donutMode,
    DashboardAlertsTab? alertsTab,
    RecentTransactionItem? selectedTransaction,
    bool clearSelectedTransaction = false,
    DashboardLayoutConfig? layoutConfig,
  }) {
    return DashboardState(
      range: range ?? this.range,
      chartMode: chartMode ?? this.chartMode,
      donutMode: donutMode ?? this.donutMode,
      alertsTab: alertsTab ?? this.alertsTab,
      selectedTransaction: clearSelectedTransaction
          ? null
          : (selectedTransaction ?? this.selectedTransaction),
      layoutConfig: layoutConfig ?? this.layoutConfig,
    );
  }
}

class DashboardController extends Notifier<DashboardState> {
  @override
  DashboardState build() {
    return DashboardState(
      range: DashboardRange.today,
      layoutConfig: DashboardLayoutConfig.defaults(),
    );
  }

  void setRange(DashboardRange range) {
    if (state.range == range) return;
    state = state.copyWith(
      range: range,
      clearSelectedTransaction: true,
    );
  }

  void setChartMode(DashboardChartMode mode) {
    if (state.chartMode == mode) return;
    state = state.copyWith(chartMode: mode);
  }

  void setDonutMode(DashboardDonutMode mode) {
    if (state.donutMode == mode) return;
    state = state.copyWith(donutMode: mode);
  }

  void setAlertsTab(DashboardAlertsTab tab) {
    if (state.alertsTab == tab) return;
    state = state.copyWith(alertsTab: tab);
  }

  void openQuickPeek(RecentTransactionItem item) {
    state = state.copyWith(selectedTransaction: item);
  }

  void closeQuickPeek() {
    if (state.selectedTransaction == null) return;
    state = state.copyWith(clearSelectedTransaction: true);
  }

  void toggleSectionVisibility(DashboardSectionId id) {
    final hidden = Set<DashboardSectionId>.from(state.layoutConfig.hiddenSections);
    if (hidden.contains(id)) {
      hidden.remove(id);
    } else {
      hidden.add(id);
    }
    state = state.copyWith(
      layoutConfig: state.layoutConfig.copyWith(hiddenSections: hidden),
    );
  }

  void moveSection(DashboardSectionId id, int delta) {
    final order = List<DashboardSectionId>.from(state.layoutConfig.order);
    final idx = order.indexOf(id);
    if (idx == -1) return;
    final targetIdx = idx + delta;
    if (targetIdx < 0 || targetIdx >= order.length) return;
    order.removeAt(idx);
    order.insert(targetIdx, id);
    state = state.copyWith(
      layoutConfig: state.layoutConfig.copyWith(order: order),
    );
  }

  void resetLayout() {
    state = state.copyWith(layoutConfig: DashboardLayoutConfig.defaults());
  }
}

final dashboardControllerProvider =
    NotifierProvider<DashboardController, DashboardState>(
  DashboardController.new,
);

/// Live reactive Dashboard snapshot aggregating real state from POS,
/// Purchasing, Inventory, and the Global Audit Trail.
final liveDashboardSnapshotProvider = Provider<DashboardSnapshot>((ref) {
  final range = ref.watch(dashboardControllerProvider.select((s) => s.range));
  final posTxs = ref.watch(posTransactionsProvider);
  final shifts = ref.watch(posShiftsProvider);
  final purchaseInvoices = ref.watch(purchaseInvoicesProvider);
  final purchaseOrders = ref.watch(purchaseOrdersProvider).orders;
  final products = ref.watch(productsProvider).products;
  final hierarchy = ref.watch(merchandiseHierarchyProvider);
  final auditEvents = ref.watch(auditLogProvider);

  double productMinStock(WatadProduct p) =>
      p.warehouseStocks.fold<double>(0, (s, w) => s + w.minStock);

  String productCategoryLabel(WatadProduct p) {
    final path = hierarchy.resolvePath(p.categoryId);
    return path.department?.nameAr ??
        path.sector?.nameAr ??
        path.group?.nameAr ??
        'أصناف عامة';
  }

  final now = DateTime.now();
  final todayStart = DateTime(now.year, now.month, now.day);
  final yesterdayStart = todayStart.subtract(const Duration(days: 1));
  final last7Start = todayStart.subtract(const Duration(days: 6));
  final monthStart = DateTime(now.year, now.month, 1);

  bool inRange(DateTime ts) {
    return switch (range) {
      DashboardRange.today => !ts.isBefore(todayStart),
      DashboardRange.yesterday =>
        !ts.isBefore(yesterdayStart) && ts.isBefore(todayStart),
      DashboardRange.last7Days => !ts.isBefore(last7Start),
      DashboardRange.thisMonth => !ts.isBefore(monthStart),
    };
  }

  String fmt(double v) => WatadProduct.formatNumber(v);
  String fmtCompact(double v) =>
      v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0);
  String fmtTime(DateTime d) {
    final h12 = d.hour == 0 ? 12 : (d.hour > 12 ? d.hour - 12 : d.hour);
    final suffix = d.hour >= 12 ? 'م' : 'ص';
    return '${h12.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} $suffix';
  }

  // 1. Live POS Sales & Returns in Selected Range
  final rangePos = posTxs.where((t) => inRange(t.timestamp)).toList();
  final rangeSales =
      rangePos.where((t) => t.mode == PosMode.sale).toList(growable: false);
  final rangeReturns = rangePos
      .where((t) => t.mode == PosMode.returnMode)
      .toList(growable: false);

  final grossSales = rangeSales.fold<double>(0, (s, t) => s + t.netTotal);
  final returnsTotal = rangeReturns.fold<double>(0, (s, t) => s + t.netTotal);
  final netSales = grossSales - returnsTotal;

  final cashSum = rangeSales.fold<double>(0, (s, t) => s + t.cashAmount);
  final cardSum = rangeSales.fold<double>(0, (s, t) => s + t.cardAmount);
  final creditSum = rangeSales.fold<double>(0, (s, t) => s + t.creditAmount);
  final avgBasket = rangeSales.isEmpty ? 0.0 : grossSales / rangeSales.length;

  // 2. Live Purchasing Metrics
  final postedInvoices = purchaseInvoices
      .where((i) => i.status == PurchaseInvoiceStatus.posted)
      .toList(growable: false);
  final rangePostedPurchases = postedInvoices
      .where((i) => inRange(i.invoiceDate))
      .toList(growable: false);
  final postedPurchasesTotal =
      rangePostedPurchases.fold<double>(0, (s, i) => s + i.netTotal);
  final remainingPayable =
      postedInvoices.fold<double>(0, (s, i) => s + i.remainingDue);
  final openPoCount = purchaseOrders
      .where(
        (po) =>
            po.status == PurchaseOrderStatus.sent ||
            po.status == PurchaseOrderStatus.partiallyReceived,
      )
      .length;

  // 3. Live Inventory Metrics
  final activeProducts =
      products.where((p) => p.isActive).toList(growable: false);
  final lowStockProducts = activeProducts
      .where(
        (p) =>
            p.totalStock > 0 &&
            p.totalStock <= math.max(5.0, productMinStock(p)),
      )
      .toList(growable: false);
  final outOfStockCount =
      activeProducts.where((p) => p.totalStock <= 0).length;

  // 4. Live KPI Cards
  final kpis = <KpiMetric>[
    KpiMetric(
      id: 'net_sales',
      title: 'صافي المبيعات',
      value: '${fmt(netSales)} ج.م',
      deltaPercent: '${rangeSales.length} عملية',
      isPositiveDelta: netSales >= 0,
      subtitle:
          'نقدي ${fmtCompact(cashSum)} • فيزا ${fmtCompact(cardSum)} • آجل ${fmtCompact(creditSum)}',
      tone: DashboardSemanticTone.emerald,
      icon: Icons.payments_outlined,
    ),
    KpiMetric(
      id: 'purchases_payables',
      title: 'المشتريات والذمم الدائنة',
      value: '${fmt(postedPurchasesTotal)} ج.م',
      deltaPercent: '$openPoCount أمر مفتوح',
      isPositiveDelta: true,
      subtitle: 'متبقي للموردين: ${fmt(remainingPayable)} ج.م',
      tone: DashboardSemanticTone.blue,
      icon: Icons.shopping_cart_checkout_outlined,
    ),
    KpiMetric(
      id: 'invoices_basket',
      title: 'فواتير الكاشير ومتوسط السلة',
      value: '${rangeSales.length} فاتورة',
      deltaPercent: shifts.any((s) => s.status == PosShiftStatus.open)
          ? 'وردية مفتوحة'
          : '${shifts.length} وردية',
      isPositiveDelta: true,
      subtitle: 'متوسط السلة ${fmt(avgBasket)} ج.م',
      tone: DashboardSemanticTone.teal,
      icon: Icons.receipt_long_outlined,
    ),
    KpiMetric(
      id: 'inventory_health',
      title: 'الأصناف والنواقص المخزنية',
      value: '${activeProducts.length} صنف نشط',
      deltaPercent: '${lowStockProducts.length} نقص',
      isPositiveDelta: lowStockProducts.isEmpty && outOfStockCount == 0,
      subtitle:
          'تحت الحد: ${lowStockProducts.length} • نفد المخزون: $outOfStockCount',
      tone: lowStockProducts.isNotEmpty || outOfStockCount > 0
          ? DashboardSemanticTone.amber
          : DashboardSemanticTone.indigo,
      icon: Icons.inventory_2_outlined,
    ),
    KpiMetric(
      id: 'returns_audit',
      title: 'المرتجعات والرقابة الفورية',
      value: '${fmt(returnsTotal)} ج.م',
      deltaPercent: '${auditEvents.length} حدث',
      isPositiveDelta: rangeReturns.isEmpty,
      subtitle: '${rangeReturns.length} مرتجع • ${auditEvents.where((e) => e.severity != AuditSeverity.info).length} تنبيه رقابي',
      tone: DashboardSemanticTone.rose,
      icon: Icons.assignment_return_outlined,
    ),
  ];

  // 5. Live Hourly Sales Buckets (09 AM -> 10 PM)
  const hours = [9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20];
  final hourlySales = <HourlySalePoint>[
    for (final hr in hours)
      () {
        final inHour = rangeSales.where((t) => t.timestamp.hour == hr).toList();
        final h12 = hr == 12 ? 12 : (hr > 12 ? hr - 12 : hr);
        final suffix = hr >= 12 ? 'م' : 'ص';
        return HourlySalePoint(
          label: '${h12.toString().padLeft(2, '0')} $suffix',
          salesEgp: inHour.fold<double>(0, (s, t) => s + t.netTotal),
          invoiceCount: inHour.length,
        );
      }(),
  ];

  // 6. Live 7-Day Sales vs Purchases Comparison
  const dayNames = [
    '',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  final salesVsPurchases = <ComparisonPoint>[
    for (var offset = 6; offset >= 0; offset--)
      () {
        final day = todayStart.subtract(Duration(days: offset));
        final nextDay = day.add(const Duration(days: 1));
        final daySales = posTxs
            .where(
              (t) =>
                  t.mode == PosMode.sale &&
                  !t.timestamp.isBefore(day) &&
                  t.timestamp.isBefore(nextDay),
            )
            .fold<double>(0, (s, t) => s + t.netTotal);
        final dayPurchases = postedInvoices
            .where(
              (i) =>
                  !i.invoiceDate.isBefore(day) &&
                  i.invoiceDate.isBefore(nextDay),
            )
            .fold<double>(0, (s, i) => s + i.netTotal);
        return ComparisonPoint(
          label: dayNames[day.weekday],
          salesEgp: daySales,
          purchasesEgp: dayPurchases,
        );
      }(),
  ];

  // 7. Live Payment Donut Slices
  final totalPayMix = math.max(1.0, cashSum + cardSum + creditSum);
  final paymentSlices = <CategorySlice>[
    CategorySlice(
      label: 'نقدي (Cash)',
      amountEgp: cashSum,
      percentage: (cashSum / totalPayMix) * 100,
      tone: DashboardSemanticTone.emerald,
    ),
    CategorySlice(
      label: 'فيزا / بطاقة',
      amountEgp: cardSum,
      percentage: (cardSum / totalPayMix) * 100,
      tone: DashboardSemanticTone.blue,
    ),
    CategorySlice(
      label: 'آجل عملاء',
      amountEgp: creditSum,
      percentage: (creditSum / totalPayMix) * 100,
      tone: DashboardSemanticTone.amber,
    ),
  ];

  // 8. Live Department / Product Group Donut Slices
  final prodById = {for (final p in products) p.id: p};
  final deptTotals = <String, double>{};
  for (final tx in rangeSales) {
    for (final line in tx.lines) {
      final prod = prodById[line.productId];
      final key =
          prod != null ? productCategoryLabel(prod) : 'أصناف عامة';
      deptTotals[key] = (deptTotals[key] ?? 0) + line.netLineTotal;
    }
  }
  final sortedDepts = deptTotals.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final deptGrand =
      math.max(1.0, sortedDepts.fold<double>(0, (s, e) => s + e.value));
  const tones = [
    DashboardSemanticTone.emerald,
    DashboardSemanticTone.teal,
    DashboardSemanticTone.blue,
    DashboardSemanticTone.indigo,
    DashboardSemanticTone.amber,
  ];
  final departmentSlices = sortedDepts.isEmpty
      ? const [
          CategorySlice(
            label: 'لا توجد مبيعات في النطاق',
            amountEgp: 0,
            percentage: 100,
            tone: DashboardSemanticTone.teal,
          ),
        ]
      : [
          for (var i = 0; i < math.min(5, sortedDepts.length); i++)
            CategorySlice(
              label: sortedDepts[i].key,
              amountEgp: sortedDepts[i].value,
              percentage: (sortedDepts[i].value / deptGrand) * 100,
              tone: tones[i % tones.length],
            ),
        ];

  // 9. Live Shifts Monitor
  final liveShifts = <LiveShiftItem>[
    for (final sh in shifts.take(6))
      LiveShiftItem(
        terminalCode: sh.code,
        cashierName: sh.cashierName,
        shiftStart: fmtTime(sh.openedAt),
        drawerSalesEgp: sh.netSalesTotal,
        isOnline: sh.status == PosShiftStatus.open,
        pendingSyncCount: sh.salesCount,
      ),
  ];

  // 10. Live Stock Alerts, Expiry Alerts & Audit Feed
  final sortedLow = [...activeProducts]
    ..sort((a, b) => a.totalStock.compareTo(b.totalStock));
  final stockAlerts = <StockAlertItem>[
    for (final p in sortedLow.take(5))
      StockAlertItem(
        sku: p.itemCode,
        name: p.nameAr,
        currentQty: p.totalStock.round(),
        minQty: math.max(10, productMinStock(p).round()),
        unit: p.baseUnit.unitId == 'u_kg' ? 'كجم' : 'قطعة',
      ),
  ];

  final expiryList = <ExpiryAlertItem>[];
  for (final inv in postedInvoices) {
    for (final l in inv.lines) {
      if (l.expiryDate != null) {
        final days = l.expiryDate!.difference(now).inDays;
        expiryList.add(
          ExpiryAlertItem(
            name: l.productName,
            batchCode: l.batchNumber ?? inv.code,
            daysRemaining: math.max(0, days),
            qtyAtRisk: l.receivedQty.round(),
          ),
        );
      }
    }
  }
  expiryList.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
  final expiryAlerts = expiryList.isNotEmpty
      ? expiryList.take(5).toList()
      : const <ExpiryAlertItem>[
          ExpiryAlertItem(
            name: 'لا توجد تشغيلات قريبة الصلاحية حالياً',
            batchCode: '—',
            daysRemaining: 0,
            qtyAtRisk: 0,
          ),
        ];

  final auditAlerts = <AuditAlertItem>[
    for (final ev in auditEvents.take(5))
      AuditAlertItem(
        actionType: '${ev.module.labelAr}: ${ev.action.labelAr}',
        cashierName: '${ev.actorName} • ${ev.entityTitle}',
        supervisorName: ev.actorRoleAr,
        time: fmtTime(ev.timestamp),
        amountEgp: 0,
        tone: switch (ev.severity) {
          AuditSeverity.critical => DashboardSemanticTone.rose,
          AuditSeverity.warning => DashboardSemanticTone.amber,
          AuditSeverity.info => DashboardSemanticTone.blue,
        },
      ),
  ];

  // 11. Live Top Selling Products
  final topMap = <String, ({String name, String cat, double qty, double total})>{};
  for (final tx in rangeSales) {
    for (final l in tx.lines) {
      final prod = prodById[l.productId];
      final prev = topMap[l.productId];
      topMap[l.productId] = (
        name: l.productName,
        cat: prod != null ? productCategoryLabel(prod) : 'أصناف السوبر ماركت',
        qty: (prev?.qty ?? 0) + l.qty,
        total: (prev?.total ?? 0) + l.netLineTotal,
      );
    }
  }
  final topList = topMap.values.toList()
    ..sort((a, b) => b.total.compareTo(a.total));
  final maxTop = topList.isEmpty ? 1.0 : math.max(1.0, topList.first.total);
  final topProducts = <TopProductItem>[
    for (var i = 0; i < math.min(6, topList.length); i++)
      TopProductItem(
        rank: i + 1,
        name: topList[i].name,
        category: topList[i].cat,
        qtySold: topList[i].qty.round(),
        totalEgp: topList[i].total,
        ratio: topList[i].total / maxTop,
        tone: tones[i % tones.length],
      ),
  ];

  // 12. Live Recent Transactions Feed (POS + Purchasing merged chronologically)
  final mergedFeed = <({DateTime ts, RecentTransactionItem item})>[];
  for (final tx in posTxs.take(10)) {
    mergedFeed.add((
      ts: tx.timestamp,
      item: RecentTransactionItem(
        code: tx.code,
        type: tx.mode == PosMode.sale
            ? TransactionType.sale
            : TransactionType.returnSale,
        partyOrCashier: tx.customerName != 'عميل نقدي (عابر)'
            ? tx.customerName
            : tx.cashierName,
        terminal: tx.cashierName,
        paymentMethod: tx.paymentMethod.labelAr,
        time: fmtTime(tx.timestamp),
        netTotalEgp: tx.mode == PosMode.sale ? tx.netTotal : -tx.netTotal,
        statusLabel: tx.mode == PosMode.sale ? 'فاتورة كاشير مكتملة' : 'مرتجع عميل',
        lines: [
          for (final l in tx.lines)
            TransactionLineItem(
              name: l.productName,
              qty: l.qty,
              unitPriceEgp: l.unitPrice,
              lineTotalEgp: l.netLineTotal,
            ),
        ],
        paymentBreakdown: {
          if (tx.cashAmount > 0) 'نقدي': tx.cashAmount,
          if (tx.cardAmount > 0) 'فيزا / بطاقة': tx.cardAmount,
          if (tx.creditAmount > 0) 'آجل': tx.creditAmount,
          if (tx.cashAmount == 0 && tx.cardAmount == 0 && tx.creditAmount == 0)
            tx.paymentMethod.labelAr: tx.netTotal,
        },
      ),
    ));
  }
  for (final inv in postedInvoices.take(5)) {
    mergedFeed.add((
      ts: inv.invoiceDate,
      item: RecentTransactionItem(
        code: inv.code,
        type: TransactionType.purchase,
        partyOrCashier: inv.supplierNameSnapshot,
        terminal: inv.warehouseNameSnapshot,
        paymentMethod: inv.paymentMethod.labelAr,
        time: fmtTime(inv.invoiceDate),
        netTotalEgp: inv.netTotal,
        statusLabel: inv.paymentStatus.labelAr,
        lines: [
          for (final l in inv.lines)
            TransactionLineItem(
              name: l.productName,
              qty: l.receivedQty,
              unitPriceEgp: l.unitNetCost,
              lineTotalEgp: l.lineNetTotal,
            ),
        ],
        paymentBreakdown: {
          'إجمالي الفاتورة': inv.netTotal,
          'المدفوع': inv.paidAmount,
          'المتبقي': inv.remainingDue,
        },
      ),
    ));
  }
  mergedFeed.sort((a, b) => b.ts.compareTo(a.ts));

  return DashboardSnapshot(
    range: range,
    kpis: kpis,
    hourlySales: hourlySales,
    salesVsPurchases: salesVsPurchases,
    paymentSlices: paymentSlices,
    departmentSlices: departmentSlices,
    liveShifts: liveShifts,
    stockAlerts: stockAlerts,
    expiryAlerts: expiryAlerts,
    auditAlerts: auditAlerts,
    topProducts: topProducts,
    recentTransactions:
        mergedFeed.take(8).map((e) => e.item).toList(growable: false),
  );
});
