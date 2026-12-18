import 'package:flutter/material.dart';
import '../models/dashboard_models.dart';

abstract interface class DashboardRepository {
  DashboardSnapshot fetchSnapshot(DashboardRange range);
}

/// Realistic Egyptian supermarket mock repository (EGP currency `ج.م`)
/// returning distinct, internally consistent figures per [DashboardRange].
class MockDashboardRepository implements DashboardRepository {
  const MockDashboardRepository();

  @override
  DashboardSnapshot fetchSnapshot(DashboardRange range) {
    final scale = switch (range) {
      DashboardRange.today => 1.0,
      DashboardRange.yesterday => 0.91,
      DashboardRange.last7Days => 6.45,
      DashboardRange.thisMonth => 26.8,
    };

    final netSales = (148650.0 * scale);
    final cashShare = netSales * 0.56;
    final visaShare = netSales * 0.29;
    final walletShare = netSales * 0.12;
    final creditShare = netSales * 0.03;

    final grossProfit = netSales * 0.214;
    final invoices = (412 * scale).round();
    final avgBasket = netSales / invoices;
    final treasuryCash = (84250.0 + (range == DashboardRange.today ? 0 : 12400));
    final returnsVal = (2480.0 * scale);
    final overridesCount = switch (range) {
      DashboardRange.today => 5,
      DashboardRange.yesterday => 4,
      DashboardRange.last7Days => 29,
      DashboardRange.thisMonth => 112,
    };

    return DashboardSnapshot(
      range: range,
      kpis: [
        KpiMetric(
          id: 'net_sales',
          title: 'صافي المبيعات',
          value: '${_fmt(netSales)} ج.م',
          deltaPercent: range == DashboardRange.yesterday ? '-3.2%' : '+14.6%',
          isPositiveDelta: range != DashboardRange.yesterday,
          subtitle:
              'نقدي ${_fmtCompact(cashShare)} • فيزا ${_fmtCompact(visaShare)} • محافظ ${_fmtCompact(walletShare)}',
          tone: DashboardSemanticTone.emerald,
          icon: Icons.payments_outlined,
        ),
        KpiMetric(
          id: 'gross_profit',
          title: 'مجمل الربح والهامش',
          value: '${_fmt(grossProfit)} ج.م',
          deltaPercent: '+2.1%',
          isPositiveDelta: true,
          subtitle: 'هامش ربح 21.4% • صافي بعد المرتجعات',
          tone: DashboardSemanticTone.teal,
          icon: Icons.trending_up_outlined,
        ),
        KpiMetric(
          id: 'invoices_basket',
          title: 'الفواتير ومتوسط السلة',
          value: '$invoices فاتورة',
          deltaPercent: '+8.4%',
          isPositiveDelta: true,
          subtitle: 'متوسط السلة ${_fmt(avgBasket)} ج.م',
          tone: DashboardSemanticTone.blue,
          icon: Icons.receipt_long_outlined,
        ),
        KpiMetric(
          id: 'treasury_liquidity',
          title: 'السيولة بالخزينة والأدراج',
          value: '${_fmt(treasuryCash)} ج.م',
          deltaPercent: '+5.0%',
          isPositiveDelta: true,
          subtitle: '4 أدراج نشطة • الخزينة الرئيسية',
          tone: DashboardSemanticTone.indigo,
          icon: Icons.account_balance_wallet_outlined,
        ),
        KpiMetric(
          id: 'returns_overrides',
          title: 'المرتجعات والتجاوزات',
          value: '${_fmt(returnsVal)} ج.م',
          deltaPercent: '-1.8%',
          isPositiveDelta: false,
          subtitle: '$overridesCount تجاوزات إشرافية مسجلة',
          tone: DashboardSemanticTone.rose,
          icon: Icons.assignment_return_outlined,
        ),
      ],
      hourlySales: [
        HourlySalePoint(label: '09 ص', salesEgp: 6200 * scale, invoiceCount: (19 * scale).round()),
        HourlySalePoint(label: '10 ص', salesEgp: 9800 * scale, invoiceCount: (28 * scale).round()),
        HourlySalePoint(label: '11 ص', salesEgp: 12400 * scale, invoiceCount: (35 * scale).round()),
        HourlySalePoint(label: '12 م', salesEgp: 15100 * scale, invoiceCount: (42 * scale).round()),
        HourlySalePoint(label: '01 م', salesEgp: 13800 * scale, invoiceCount: (39 * scale).round()),
        HourlySalePoint(label: '02 م', salesEgp: 11200 * scale, invoiceCount: (31 * scale).round()),
        HourlySalePoint(label: '03 م', salesEgp: 14600 * scale, invoiceCount: (41 * scale).round()),
        HourlySalePoint(label: '04 م', salesEgp: 18900 * scale, invoiceCount: (52 * scale).round()),
        HourlySalePoint(label: '05 م', salesEgp: 22400 * scale, invoiceCount: (61 * scale).round()),
        HourlySalePoint(label: '06 م', salesEgp: 24250 * scale, invoiceCount: (64 * scale).round()),
      ],
      salesVsPurchases: [
        ComparisonPoint(label: 'السبت', salesEgp: 132400 * (scale > 1 ? 1.1 : 1), purchasesEgp: 89000),
        ComparisonPoint(label: 'الأحد', salesEgp: 128900 * (scale > 1 ? 1.1 : 1), purchasesEgp: 64500),
        ComparisonPoint(label: 'الإثنين', salesEgp: 141200 * (scale > 1 ? 1.1 : 1), purchasesEgp: 95200),
        ComparisonPoint(label: 'الثلاثاء', salesEgp: 136800 * (scale > 1 ? 1.1 : 1), purchasesEgp: 72000),
        ComparisonPoint(label: 'الأربعاء', salesEgp: 154300 * (scale > 1 ? 1.1 : 1), purchasesEgp: 110400),
        ComparisonPoint(label: 'الخميس', salesEgp: 178500 * (scale > 1 ? 1.1 : 1), purchasesEgp: 124000),
        ComparisonPoint(label: 'الجمعة', salesEgp: 162100 * (scale > 1 ? 1.1 : 1), purchasesEgp: 58000),
      ],
      paymentSlices: [
        CategorySlice(label: 'نقدي (Cash)', amountEgp: cashShare, percentage: 56, tone: DashboardSemanticTone.emerald),
        CategorySlice(label: 'فيزا / ماستركارد', amountEgp: visaShare, percentage: 29, tone: DashboardSemanticTone.blue),
        CategorySlice(label: 'فودافون كاش / إنستاباي', amountEgp: walletShare, percentage: 12, tone: DashboardSemanticTone.indigo),
        CategorySlice(label: 'آجل عملاء', amountEgp: creditShare, percentage: 3, tone: DashboardSemanticTone.amber),
      ],
      departmentSlices: [
        CategorySlice(label: 'البقالة والمواد الغذائية', amountEgp: netSales * 0.36, percentage: 36, tone: DashboardSemanticTone.emerald),
        CategorySlice(label: 'الألبان والجبن', amountEgp: netSales * 0.24, percentage: 24, tone: DashboardSemanticTone.teal),
        CategorySlice(label: 'المنظفات والعناية', amountEgp: netSales * 0.18, percentage: 18, tone: DashboardSemanticTone.blue),
        CategorySlice(label: 'المجمدات واللحوم', amountEgp: netSales * 0.13, percentage: 13, tone: DashboardSemanticTone.indigo),
        CategorySlice(label: 'المشروبات والعصائر', amountEgp: netSales * 0.09, percentage: 9, tone: DashboardSemanticTone.amber),
      ],
      liveShifts: [
        LiveShiftItem(
          terminalCode: 'POS1',
          cashierName: 'أحمد محمود',
          shiftStart: '08:00 ص',
          drawerSalesEgp: 46210.50 * (range == DashboardRange.yesterday ? 0.92 : 1),
          isOnline: true,
        ),
        LiveShiftItem(
          terminalCode: 'POS2',
          cashierName: 'سارة علي',
          shiftStart: '08:15 ص',
          drawerSalesEgp: 39840.00 * (range == DashboardRange.yesterday ? 0.89 : 1),
          isOnline: true,
        ),
        LiveShiftItem(
          terminalCode: 'POS3',
          cashierName: 'كريم حسن',
          shiftStart: '12:00 م',
          drawerSalesEgp: 34120.75 * (range == DashboardRange.yesterday ? 0.95 : 1),
          isOnline: false,
          pendingSyncCount: 3,
        ),
        LiveShiftItem(
          terminalCode: 'POS4',
          cashierName: 'نورهان طارق',
          shiftStart: '01:30 م',
          drawerSalesEgp: 28478.75 * (range == DashboardRange.yesterday ? 0.90 : 1),
          isOnline: true,
        ),
      ],
      stockAlerts: const [
        StockAlertItem(sku: 'EG-1042', name: 'لبن جهينة كامل الدسم 1 لتر', currentQty: 8, minQty: 40, unit: 'عبوة'),
        StockAlertItem(sku: 'EG-2019', name: 'أرز الضحى مصري فاخر 1 كجم', currentQty: 14, minQty: 60, unit: 'كيس'),
        StockAlertItem(sku: 'EG-3310', name: 'زيت عافية ذرة 1.6 لتر', currentQty: 5, minQty: 25, unit: 'زجاجة'),
        StockAlertItem(sku: 'EG-4105', name: 'مسحوق برسيل أوتوماتيك 2.5 كجم', currentQty: 6, minQty: 20, unit: 'كيس'),
      ],
      expiryAlerts: const [
        ExpiryAlertItem(name: 'زبادي المراعي طبيعي 105 جم', batchCode: 'B-2611A', daysRemaining: 3, qtyAtRisk: 48),
        ExpiryAlertItem(name: 'جبنة دومتي بلس فيتا 500 جم', batchCode: 'B-2610C', daysRemaining: 5, qtyAtRisk: 22),
        ExpiryAlertItem(name: 'عصير بيتي مانجو 1 لتر', batchCode: 'B-2609F', daysRemaining: 9, qtyAtRisk: 30),
        ExpiryAlertItem(name: 'تورتيلا ريتش بيك 6 قطع', batchCode: 'B-2611D', daysRemaining: 4, qtyAtRisk: 15),
      ],
      auditAlerts: const [
        AuditAlertItem(
          actionType: 'بيع أقل من التكلفة',
          cashierName: 'كريم حسن',
          supervisorName: 'م. طارق إبراهيم',
          time: '02:18 م',
          amountEgp: 420.00,
          tone: DashboardSemanticTone.rose,
        ),
        AuditAlertItem(
          actionType: 'حذف صنف من الفاتورة',
          cashierName: 'سارة علي',
          supervisorName: 'أ. هيثم جمال',
          time: '01:42 م',
          amountEgp: 185.50,
          tone: DashboardSemanticTone.amber,
        ),
        AuditAlertItem(
          actionType: 'خصم يدوي 10%',
          cashierName: 'أحمد محمود',
          supervisorName: 'م. طارق إبراهيم',
          time: '11:55 ص',
          amountEgp: 96.00,
          tone: DashboardSemanticTone.indigo,
        ),
      ],
      topProducts: [
        TopProductItem(
          rank: 1,
          name: 'لبن جهينة كامل الدسم 1 لتر',
          category: 'الألبان والجبن',
          qtySold: (195 * scale).round(),
          totalEgp: 8580.0 * scale,
          ratio: 1.0,
          tone: DashboardSemanticTone.emerald,
        ),
        TopProductItem(
          rank: 2,
          name: 'أرز الضحى مصري فاخر 1 كجم',
          category: 'البقالة',
          qtySold: (164 * scale).round(),
          totalEgp: 7216.0 * scale,
          ratio: 0.84,
          tone: DashboardSemanticTone.teal,
        ),
        TopProductItem(
          rank: 3,
          name: 'زيت عافية ذرة 1.6 لتر',
          category: 'البقالة',
          qtySold: (78 * scale).round(),
          totalEgp: 13260.0 * scale,
          ratio: 0.72,
          tone: DashboardSemanticTone.blue,
        ),
        TopProductItem(
          rank: 4,
          name: 'مسحوق برسيل أوتوماتيك 2.5 كجم',
          category: 'المنظفات',
          qtySold: (62 * scale).round(),
          totalEgp: 10850.0 * scale,
          ratio: 0.58,
          tone: DashboardSemanticTone.indigo,
        ),
        TopProductItem(
          rank: 5,
          name: 'جبنة عبور لاند 500 جم',
          category: 'الألبان والجبن',
          qtySold: (118 * scale).round(),
          totalEgp: 5664.0 * scale,
          ratio: 0.46,
          tone: DashboardSemanticTone.amber,
        ),
        TopProductItem(
          rank: 6,
          name: 'كوكاكولا 1.25 لتر',
          category: 'المشروبات',
          qtySold: (140 * scale).round(),
          totalEgp: 4200.0 * scale,
          ratio: 0.38,
          tone: DashboardSemanticTone.emerald,
        ),
      ],
      recentTransactions: [
        RecentTransactionItem(
          code: 'POS1-261128-0045',
          type: TransactionType.sale,
          partyOrCashier: 'أحمد محمود',
          terminal: 'POS1',
          paymentMethod: 'نقدي',
          time: '02:44 م',
          netTotalEgp: 684.50 * (range == DashboardRange.yesterday ? 0.95 : 1),
          statusLabel: 'مكتملة ومزامنة',
          lines: const [
            TransactionLineItem(name: 'زيت عافية ذرة 1.6 لتر', qty: 2, unitPriceEgp: 170.00, lineTotalEgp: 340.00),
            TransactionLineItem(name: 'أرز الضحى مصري 1 كجم', qty: 4, unitPriceEgp: 44.00, lineTotalEgp: 176.00),
            TransactionLineItem(name: 'لبن جهينة كامل الدسم 1 لتر', qty: 3, unitPriceEgp: 44.00, lineTotalEgp: 132.00),
            TransactionLineItem(name: 'جبنة عبور لاند 500 جم', qty: 1, unitPriceEgp: 36.50, lineTotalEgp: 36.50),
          ],
          paymentBreakdown: const {'نقدي': 684.50},
        ),
        RecentTransactionItem(
          code: 'POS2-261128-0039',
          type: TransactionType.sale,
          partyOrCashier: 'سارة علي',
          terminal: 'POS2',
          paymentMethod: 'فيزا',
          time: '02:39 م',
          netTotalEgp: 1245.00,
          statusLabel: 'مكتملة ومزامنة',
          lines: const [
            TransactionLineItem(name: 'مسحوق برسيل أوتوماتيك 2.5 كجم', qty: 3, unitPriceEgp: 175.00, lineTotalEgp: 525.00),
            TransactionLineItem(name: 'نسكافيه جولد برطمان 200 جم', qty: 2, unitPriceEgp: 360.00, lineTotalEgp: 720.00),
          ],
          paymentBreakdown: const {'فيزا / ماستركارد': 1245.00},
        ),
        RecentTransactionItem(
          code: 'RET1-261128-0003',
          type: TransactionType.returnSale,
          partyOrCashier: 'كريم حسن',
          terminal: 'POS3',
          paymentMethod: 'نقدي',
          time: '02:21 م',
          netTotalEgp: -175.00,
          statusLabel: 'مرتجع معتمد',
          lines: const [
            TransactionLineItem(name: 'مسحوق برسيل أوتوماتيك 2.5 كجم', qty: 1, unitPriceEgp: 175.00, lineTotalEgp: 175.00),
          ],
          paymentBreakdown: const {'رد نقدي من الدرج': 175.00},
        ),
        RecentTransactionItem(
          code: 'PUR-2611-0018',
          type: TransactionType.purchase,
          partyOrCashier: 'شركة جهينة للصناعات الغذائية',
          terminal: 'المستودع الرئيسي',
          paymentMethod: 'آجل مورد',
          time: '01:50 م',
          netTotalEgp: 24600.00,
          statusLabel: 'مستلمة بالمخزن',
          lines: const [
            TransactionLineItem(name: 'لبن جهينة كامل الدسم 1 لتر (كرتون 12)', qty: 30, unitPriceEgp: 490.00, lineTotalEgp: 14700.00),
            TransactionLineItem(name: 'عصير جهينة بيور برتقال 1 لتر', qty: 220, unitPriceEgp: 45.00, lineTotalEgp: 9900.00),
          ],
          paymentBreakdown: const {'آجل مورد (30 يوم)': 24600.00},
        ),
        RecentTransactionItem(
          code: 'POS4-261128-0021',
          type: TransactionType.sale,
          partyOrCashier: 'نورهان طارق',
          terminal: 'POS4',
          paymentMethod: 'إنستاباي',
          time: '01:35 م',
          netTotalEgp: 512.00,
          statusLabel: 'مكتملة ومزامنة',
          lines: const [
            TransactionLineItem(name: 'شاي العروسة ناعم 250 جم', qty: 4, unitPriceEgp: 68.00, lineTotalEgp: 272.00),
            TransactionLineItem(name: 'سكر الأسرة أبيض 1 كجم', qty: 6, unitPriceEgp: 40.00, lineTotalEgp: 240.00),
          ],
          paymentBreakdown: const {'إنستاباي': 512.00},
        ),
        RecentTransactionItem(
          code: 'EXP-261128-0007',
          type: TransactionType.expense,
          partyOrCashier: 'مصروفات صيانة وتبريد',
          terminal: 'الخزينة الرئيسية',
          paymentMethod: 'نقدي',
          time: '12:40 م',
          netTotalEgp: 850.00,
          statusLabel: 'مرحل للخزينة',
          lines: const [
            TransactionLineItem(name: 'صيانة فريزر قسم المجمدات', qty: 1, unitPriceEgp: 850.00, lineTotalEgp: 850.00),
          ],
          paymentBreakdown: const {'الخزينة الرئيسية': 850.00},
        ),
      ],
    );
  }

  static String _fmt(double value) {
    final abs = value.abs();
    final fixed = abs.toStringAsFixed(2);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(intPart[i]);
    }
    final sign = value < 0 ? '-' : '';
    return '$sign${buf.toString()}.${parts[1]}';
  }

  static String _fmtCompact(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}م';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}ألف';
    }
    return value.toStringAsFixed(0);
  }
}
