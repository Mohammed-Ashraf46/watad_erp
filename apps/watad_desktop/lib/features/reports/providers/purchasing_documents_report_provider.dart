import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../master_data/models/master_data_models.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/models/goods_receipt_models.dart';
import '../../purchasing/models/purchase_invoice_models.dart';
import '../../purchasing/models/purchase_order_models.dart';
import '../../purchasing/models/purchase_return_models.dart';
import '../../purchasing/providers/goods_receipts_provider.dart';
import '../../purchasing/providers/purchase_invoices_provider.dart';
import '../../purchasing/providers/purchase_orders_provider.dart';
import '../../purchasing/providers/purchase_returns_provider.dart';
import '../engine/watad_report_engine.dart';
import '../models/watad_report_column.dart';
import '../models/watad_report_date_range.dart';
import '../models/watad_report_preset.dart';

const String kPurchasingDocumentsReportId = 'purchasing_documents_report';

enum PurchasingReportDocType {
  po('PO', 'أمر شراء', MasterSemanticColor.blue),
  grn('GRN', 'سند توريد', MasterSemanticColor.teal),
  pi('PI', 'فاتورة شراء', MasterSemanticColor.emerald),
  pr('PR', 'مرتجع مشتريات', MasterSemanticColor.rose);

  const PurchasingReportDocType(this.shortCode, this.labelAr, this.colorKey);
  final String shortCode;
  final String labelAr;
  final MasterSemanticColor colorKey;
}

enum PurchasingReportPaymentFilter {
  all('الكل'),
  cash('نقدي / تحويل'),
  credit('آجل / سداد جزئي');

  const PurchasingReportPaymentFilter(this.labelAr);
  final String labelAr;
}

enum PurchasingReportGroupBy {
  none('بدون تجميع', 'none'),
  docType('حسب نوع المستند', 'docType'),
  supplier('حسب المورد', 'supplier'),
  warehouse('حسب المخزن', 'warehouse'),
  month('حسب الشهر', 'month');

  const PurchasingReportGroupBy(this.labelAr, this.key);
  final String labelAr;
  final String key;

  static PurchasingReportGroupBy fromKey(String? key) {
    for (final v in values) {
      if (v.key == key) return v;
    }
    return PurchasingReportGroupBy.none;
  }
}

@immutable
class PurchasingDocumentReportRow {
  const PurchasingDocumentReportRow({
    required this.docId,
    required this.docType,
    required this.docTypeLabel,
    required this.docCode,
    required this.docDate,
    required this.supplierId,
    required this.supplierName,
    required this.warehouseId,
    required this.warehouseName,
    required this.statusLabel,
    required this.statusTone,
    required this.paymentMethodLabel,
    required this.lineCount,
    required this.totalQty,
    required this.bonusQty,
    required this.rejectedQty,
    required this.grossAmount,
    required this.discountAmount,
    required this.netTotal,
    required this.paidAmount,
    required this.remainingAmount,
    required this.linkedDocCodes,
    this.fulfillmentPercent,
    this.matchStatusLabel,
    this.isCashPayment = false,
    this.isCreditPayment = false,
  });

  final String docId;
  final PurchasingReportDocType docType;
  final String docTypeLabel;
  final String docCode;
  final DateTime docDate;
  final String supplierId;
  final String supplierName;
  final String warehouseId;
  final String warehouseName;
  final String statusLabel;
  final MasterSemanticColor statusTone;
  final String paymentMethodLabel;
  final int lineCount;
  final double totalQty;
  final double bonusQty;
  final double rejectedQty;
  final double grossAmount;
  final double discountAmount;
  final double netTotal;
  final double paidAmount;
  final double remainingAmount;
  final String linkedDocCodes;
  final double? fulfillmentPercent;
  final String? matchStatusLabel;
  final bool isCashPayment;
  final bool isCreditPayment;

  String get monthKey =>
      '${docDate.year}-${docDate.month.toString().padLeft(2, '0')}';
}

@immutable
class PurchasingDocumentsReportKpis {
  const PurchasingDocumentsReportKpis({
    required this.totalDocsCount,
    required this.totalInvoicesNet,
    required this.totalReturnsNet,
    required this.netPurchases,
    required this.totalUnpaidCredit,
  });

  final int totalDocsCount;
  final double totalInvoicesNet;
  final double totalReturnsNet;
  final double netPurchases;
  final double totalUnpaidCredit;
}

String _fmtPQty(double v) => v % 1 == 0
    ? WatadProduct.formatNumber(v, decimals: 0)
    : WatadProduct.formatNumber(v, decimals: 2);

String _fmtPMoney(double v) => '${WatadProduct.formatNumber(v)} ج.م';

String _fmtPDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final Set<String> _purchasingMonetaryColumnIds = {
  'grossAmount',
  'discountAmount',
  'netTotal',
  'paidAmount',
  'remainingAmount',
};

final List<WatadReportColumn<PurchasingDocumentReportRow>>
    purchasingDocumentsColumns = [
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'docTypeLabel',
    label: 'نوع المستند',
    category: WatadReportColumnCategory.identity,
    width: 112,
    alignment: TextAlign.center,
    stringValue: (r) => r.docTypeLabel,
    cellBuilder: (context, r, col) {
      final pal = r.docType.colorKey.resolve(context.watadColors);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: pal.tintBorder),
        ),
        child: Text(
          r.docTypeLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: pal.primary,
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'docCode',
    label: 'رقم المستند',
    category: WatadReportColumnCategory.identity,
    width: 128,
    isNumeric: true,
    aggregation: WatadReportAggregation.count,
    stringValue: (r) => r.docCode,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'docDate',
    label: 'التاريخ',
    category: WatadReportColumnCategory.identity,
    width: 102,
    alignment: TextAlign.center,
    isNumeric: true,
    stringValue: (r) => _fmtPDate(r.docDate),
    numericValue: (r) => r.docDate.millisecondsSinceEpoch.toDouble(),
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'supplierName',
    label: 'المورد',
    category: WatadReportColumnCategory.identity,
    width: 185,
    stringValue: (r) => r.supplierName,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'warehouseName',
    label: 'المخزن',
    category: WatadReportColumnCategory.stock,
    width: 150,
    stringValue: (r) => r.warehouseName,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'statusLabel',
    label: 'الحالة',
    category: WatadReportColumnCategory.identity,
    width: 130,
    alignment: TextAlign.center,
    stringValue: (r) => r.statusLabel,
    cellBuilder: (context, r, col) {
      final colors = context.watadColors;
      final isDraft = r.statusLabel == 'مسودة';
      final pal = r.statusTone.resolve(colors);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: isDraft ? colors.panel : pal.tintBg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isDraft ? colors.borderStrong : pal.tintBorder,
          ),
        ),
        child: Text(
          r.statusLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: isDraft ? colors.textSecondary : pal.primary,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
        ),
      );
    },
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'paymentMethodLabel',
    label: 'طريقة الدفع',
    category: WatadReportColumnCategory.pricingCost,
    width: 120,
    alignment: TextAlign.center,
    defaultVisible: false,
    stringValue: (r) => r.paymentMethodLabel,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'lineCount',
    label: 'البنود',
    category: WatadReportColumnCategory.stock,
    width: 72,
    alignment: TextAlign.center,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => '${r.lineCount}',
    numericValue: (r) => r.lineCount.toDouble(),
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'totalQty',
    label: 'الكمية',
    category: WatadReportColumnCategory.stock,
    width: 90,
    alignment: TextAlign.end,
    isNumeric: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtPQty(r.totalQty),
    numericValue: (r) => r.totalQty,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'bonusQty',
    label: 'البونص',
    category: WatadReportColumnCategory.stock,
    width: 82,
    alignment: TextAlign.end,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtPQty(r.bonusQty),
    numericValue: (r) => r.bonusQty,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'rejectedQty',
    label: 'مرفوض بالباب',
    category: WatadReportColumnCategory.stock,
    width: 95,
    alignment: TextAlign.end,
    isNumeric: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtPQty(r.rejectedQty),
    numericValue: (r) => r.rejectedQty,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'fulfillmentPercent',
    label: 'نسبة التوريد %',
    category: WatadReportColumnCategory.stock,
    width: 110,
    alignment: TextAlign.end,
    isNumeric: true,
    isPercent: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.average,
    stringValue: (r) => r.fulfillmentPercent == null
        ? '—'
        : '${WatadProduct.formatNumber(r.fulfillmentPercent!, decimals: 1)}%',
    numericValue: (r) => r.fulfillmentPercent,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'matchStatusLabel',
    label: 'المطابقة / الفوترة',
    category: WatadReportColumnCategory.identity,
    width: 138,
    defaultVisible: false,
    stringValue: (r) => r.matchStatusLabel ?? '—',
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'grossAmount',
    label: 'الإجمالي قبل الخصم',
    category: WatadReportColumnCategory.valuationProfit,
    width: 130,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtPMoney(r.grossAmount),
    numericValue: (r) => r.grossAmount,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'discountAmount',
    label: 'الخصم',
    category: WatadReportColumnCategory.valuationProfit,
    width: 105,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtPMoney(r.discountAmount),
    numericValue: (r) => r.discountAmount,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'netTotal',
    label: 'الصافي النهائي',
    category: WatadReportColumnCategory.valuationProfit,
    width: 135,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtPMoney(r.netTotal),
    numericValue: (r) => r.netTotal,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'paidAmount',
    label: 'المسدد',
    category: WatadReportColumnCategory.valuationProfit,
    width: 120,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtPMoney(r.paidAmount),
    numericValue: (r) => r.paidAmount,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'remainingAmount',
    label: 'المتبقي الآجل',
    category: WatadReportColumnCategory.valuationProfit,
    width: 125,
    alignment: TextAlign.end,
    isNumeric: true,
    isCurrency: true,
    defaultVisible: false,
    aggregation: WatadReportAggregation.sum,
    stringValue: (r) => _fmtPMoney(r.remainingAmount),
    numericValue: (r) => r.remainingAmount,
  ),
  WatadReportColumn<PurchasingDocumentReportRow>(
    id: 'linkedDocCodes',
    label: 'مستندات مرتبطة',
    category: WatadReportColumnCategory.identity,
    width: 165,
    stringValue: (r) => r.linkedDocCodes.isEmpty ? '—' : r.linkedDocCodes,
  ),
];

@immutable
class PurchasingDocumentsReportState {
  const PurchasingDocumentsReportState({
    this.searchQuery = '',
    this.startDate,
    this.endDate,
    this.docTypes = const {},
    this.supplierId,
    this.warehouseId,
    this.paymentFilter = PurchasingReportPaymentFilter.all,
    this.statusFilter,
    this.groupBy = PurchasingReportGroupBy.none,
    this.sortColumnId = 'docDate',
    this.sortAscending = false,
    this.visibleColumnIds = const [
      'docTypeLabel',
      'docCode',
      'docDate',
      'supplierName',
      'warehouseName',
      'statusLabel',
      'totalQty',
      'netTotal',
      'linkedDocCodes',
    ],
    this.activePresetId = 'preset_purch_all',
  });

  final String searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;
  final Set<PurchasingReportDocType> docTypes;
  final String? supplierId;
  final String? warehouseId;
  final PurchasingReportPaymentFilter paymentFilter;
  final String? statusFilter;
  final PurchasingReportGroupBy groupBy;
  final String? sortColumnId;
  final bool sortAscending;
  final List<String> visibleColumnIds;
  final String? activePresetId;

  PurchasingReportDocType? get singleDocType =>
      docTypes.length == 1 ? docTypes.first : null;

  bool get isStrictGrnFilter =>
      docTypes.length == 1 && docTypes.contains(PurchasingReportDocType.grn);

  bool get isMixedDocTypes => docTypes.length != 1;

  List<WatadReportColumn<PurchasingDocumentReportRow>> visibleColumns({
    required bool blindReceivingMode,
  }) {
    final hideMoney = blindReceivingMode && isStrictGrnFilter;
    final byId = {for (final c in purchasingDocumentsColumns) c.id: c};
    final out = <WatadReportColumn<PurchasingDocumentReportRow>>[];
    for (final id in visibleColumnIds) {
      if (hideMoney && _purchasingMonetaryColumnIds.contains(id)) continue;
      final col = byId[id];
      if (col != null) out.add(col);
    }
    return out;
  }

  int get activeFilterCount {
    var c = 0;
    if (searchQuery.trim().isNotEmpty) c++;
    if (startDate != null || endDate != null) c++;
    if (docTypes.isNotEmpty) c++;
    if (supplierId != null) c++;
    if (warehouseId != null) c++;
    if (paymentFilter != PurchasingReportPaymentFilter.all) c++;
    if (statusFilter != null) c++;
    if (groupBy != PurchasingReportGroupBy.none) c++;
    return c;
  }

  bool get hasActiveFilters => activeFilterCount > 0;

  PurchasingDocumentsReportState copyWith({
    String? searchQuery,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    Set<PurchasingReportDocType>? docTypes,
    String? supplierId,
    bool clearSupplier = false,
    String? warehouseId,
    bool clearWarehouse = false,
    PurchasingReportPaymentFilter? paymentFilter,
    String? statusFilter,
    bool clearStatus = false,
    PurchasingReportGroupBy? groupBy,
    String? sortColumnId,
    bool clearSortColumn = false,
    bool? sortAscending,
    List<String>? visibleColumnIds,
    String? activePresetId,
    bool clearActivePreset = false,
  }) {
    return PurchasingDocumentsReportState(
      searchQuery: searchQuery ?? this.searchQuery,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      docTypes: docTypes ?? this.docTypes,
      supplierId: clearSupplier ? null : (supplierId ?? this.supplierId),
      warehouseId: clearWarehouse ? null : (warehouseId ?? this.warehouseId),
      paymentFilter: paymentFilter ?? this.paymentFilter,
      statusFilter: clearStatus ? null : (statusFilter ?? this.statusFilter),
      groupBy: groupBy ?? this.groupBy,
      sortColumnId:
          clearSortColumn ? null : (sortColumnId ?? this.sortColumnId),
      sortAscending: sortAscending ?? this.sortAscending,
      visibleColumnIds: visibleColumnIds ?? this.visibleColumnIds,
      activePresetId:
          clearActivePreset ? null : (activePresetId ?? this.activePresetId),
    );
  }
}

/// Pure aggregation + filter engine across PO, GRN, PI, and PR documents.
abstract final class PurchasingDocumentsReportEngine {
  static List<PurchasingDocumentReportRow> aggregateDocuments({
    required List<PurchaseOrder> purchaseOrders,
    required List<GoodsReceiptNote> goodsReceipts,
    required List<PurchaseInvoice> purchaseInvoices,
    required List<PurchaseReturn> purchaseReturns,
    required bool blindReceivingMode,
  }) {
    final rows = <PurchasingDocumentReportRow>[];

    for (final po in purchaseOrders) {
      final tone = switch (po.status) {
        PurchaseOrderStatus.draft => MasterSemanticColor.teal,
        PurchaseOrderStatus.sent => MasterSemanticColor.blue,
        PurchaseOrderStatus.partiallyReceived => MasterSemanticColor.amber,
        PurchaseOrderStatus.received => MasterSemanticColor.emerald,
        PurchaseOrderStatus.closedShort => MasterSemanticColor.indigo,
        PurchaseOrderStatus.cancelled => MasterSemanticColor.rose,
      };
      rows.add(
        PurchasingDocumentReportRow(
          docId: po.id,
          docType: PurchasingReportDocType.po,
          docTypeLabel: PurchasingReportDocType.po.labelAr,
          docCode: po.code,
          docDate: po.orderDate,
          supplierId: po.supplierId,
          supplierName: po.supplierNameSnapshot,
          warehouseId: po.warehouseId,
          warehouseName: po.warehouseNameSnapshot,
          statusLabel: po.status.labelAr,
          statusTone: tone,
          paymentMethodLabel: po.paymentTermsLabel,
          lineCount: po.linesCount,
          totalQty: po.totalOrderedUnits,
          bonusQty: po.totalBonusUnits,
          rejectedQty: 0,
          grossAmount: po.linesGrossTotal,
          discountAmount: po.linesDiscountTotal + po.headerDiscountAmount,
          netTotal: po.netTotal,
          paidAmount: 0,
          remainingAmount: 0,
          linkedDocCodes: po.linkedInvoiceCodes.join('، '),
          fulfillmentPercent: po.receivingProgress * 100.0,
          matchStatusLabel: po.isOpen ? 'مفتوح للتوريد' : po.status.labelAr,
        ),
      );
    }

    for (final grn in goodsReceipts) {
      final tone = switch (grn.status) {
        GoodsReceiptStatus.draft => MasterSemanticColor.teal,
        GoodsReceiptStatus.posted => MasterSemanticColor.blue,
        GoodsReceiptStatus.partiallyInvoiced => MasterSemanticColor.amber,
        GoodsReceiptStatus.invoiced => MasterSemanticColor.emerald,
        GoodsReceiptStatus.cancelled => MasterSemanticColor.rose,
      };
      final linked = [
        ...grn.linkedPurchaseOrderCodes,
        ...grn.linkedInvoiceCodes,
      ].join('، ');
      final prov = blindReceivingMode ? 0.0 : grn.provisionalNetTotal;
      rows.add(
        PurchasingDocumentReportRow(
          docId: grn.id,
          docType: PurchasingReportDocType.grn,
          docTypeLabel: PurchasingReportDocType.grn.labelAr,
          docCode: grn.code,
          docDate: grn.receiptDate,
          supplierId: grn.supplierId,
          supplierName: grn.supplierNameSnapshot,
          warehouseId: grn.warehouseId,
          warehouseName: grn.warehouseNameSnapshot,
          statusLabel: grn.status.labelAr,
          statusTone: tone,
          paymentMethodLabel: '—',
          lineCount: grn.linesCount,
          totalQty: grn.totalReceivedUnits,
          bonusQty: grn.totalBonusUnits,
          rejectedQty: grn.totalRejectedUnits,
          grossAmount: prov,
          discountAmount: 0,
          netTotal: prov,
          paidAmount: 0,
          remainingAmount: 0,
          linkedDocCodes: linked,
          matchStatusLabel: grn.origin == GoodsReceiptOrigin.autoFromInvoice
              ? 'توريد تلقائي'
              : (grn.linkedInvoiceCodes.isEmpty
                  ? 'بانتظار الفاتورة'
                  : 'مفوتر (${(grn.invoicingProgress * 100).toStringAsFixed(0)}%)'),
        ),
      );
    }

    for (final pi in purchaseInvoices) {
      final tone = switch (pi.status) {
        PurchaseInvoiceStatus.draft => MasterSemanticColor.teal,
        PurchaseInvoiceStatus.posted => MasterSemanticColor.emerald,
        PurchaseInvoiceStatus.cancelled => MasterSemanticColor.rose,
      };
      final isCash = pi.paymentMethod == PurchasePaymentMethod.cash ||
          pi.paymentMethod == PurchasePaymentMethod.bankTransfer;
      final isCredit = pi.paymentMethod == PurchasePaymentMethod.credit ||
          pi.paymentMethod == PurchasePaymentMethod.partialCash;
      final linked = [
        ...pi.linkedPurchaseOrderCodes,
        ...pi.linkedGrnCodes,
        ...pi.linkedReturnCodes,
      ].join('، ');
      final matchLabel = pi.hasPaperVariance
          ? 'فرق فاتورة ورقية'
          : (pi.hasManualGrnLinks ? 'مطابق GRN' : 'مباشر للمخزن');
      rows.add(
        PurchasingDocumentReportRow(
          docId: pi.id,
          docType: PurchasingReportDocType.pi,
          docTypeLabel: PurchasingReportDocType.pi.labelAr,
          docCode: pi.code,
          docDate: pi.invoiceDate,
          supplierId: pi.supplierId,
          supplierName: pi.supplierNameSnapshot,
          warehouseId: pi.warehouseId,
          warehouseName: pi.warehouseNameSnapshot,
          statusLabel: pi.status.labelAr,
          statusTone: tone,
          paymentMethodLabel: pi.paymentMethod.labelAr,
          lineCount: pi.linesCount,
          totalQty: pi.totalReceivedUnits,
          bonusQty: pi.totalBonusUnits,
          rejectedQty: 0,
          grossAmount: pi.linesSubtotal,
          discountAmount: pi.headerDiscountAmount,
          netTotal: pi.netTotal,
          paidAmount: pi.paidAmount,
          remainingAmount: pi.remainingDue,
          linkedDocCodes: linked,
          matchStatusLabel: matchLabel,
          isCashPayment: isCash,
          isCreditPayment: isCredit,
        ),
      );
    }

    for (final pr in purchaseReturns) {
      final tone = switch (pr.status) {
        PurchaseReturnStatus.draft => MasterSemanticColor.teal,
        PurchaseReturnStatus.posted => MasterSemanticColor.emerald,
        PurchaseReturnStatus.cancelled => MasterSemanticColor.rose,
      };
      final isCash =
          pr.settlementMethod == PurchaseReturnSettlement.cashRefund ||
              pr.settlementMethod == PurchaseReturnSettlement.bankRefund;
      final isCredit =
          pr.settlementMethod == PurchaseReturnSettlement.deductFromBalance;
      rows.add(
        PurchasingDocumentReportRow(
          docId: pr.id,
          docType: PurchasingReportDocType.pr,
          docTypeLabel: PurchasingReportDocType.pr.labelAr,
          docCode: pr.code,
          docDate: pr.returnDate,
          supplierId: pr.supplierId,
          supplierName: pr.supplierNameSnapshot,
          warehouseId: pr.warehouseId,
          warehouseName: pr.warehouseNameSnapshot,
          statusLabel: pr.status.labelAr,
          statusTone: tone,
          paymentMethodLabel: pr.settlementMethod.labelAr,
          lineCount: pr.linesCount,
          totalQty: pr.totalReturnedUnits,
          bonusQty: pr.totalBonusReturnedUnits,
          rejectedQty: 0,
          grossAmount: pr.linesSubtotal,
          discountAmount: pr.headerDeductionAmount,
          netTotal: pr.netTotal,
          paidAmount: 0,
          remainingAmount: 0,
          linkedDocCodes: pr.linkedInvoiceCode ?? '',
          matchStatusLabel:
              pr.isLinkedToInvoice ? 'مرتبط بفاتورة' : 'مرتجع مباشر',
          isCashPayment: isCash,
          isCreditPayment: isCredit,
        ),
      );
    }

    return List.unmodifiable(rows);
  }

  static List<PurchasingDocumentReportRow> filterRows({
    required List<PurchasingDocumentReportRow> rows,
    required PurchasingDocumentsReportState filter,
  }) {
    final q = filter.searchQuery.trim().toLowerCase();
    return [
      for (final r in rows)
        if (_matches(r, filter, q)) r,
    ];
  }

  static bool _matches(
    PurchasingDocumentReportRow r,
    PurchasingDocumentsReportState f,
    String q,
  ) {
    if (!WatadReportDateRangeHelper.matchesDateRange(
      r.docDate,
      startDate: f.startDate,
      endDate: f.endDate,
    )) {
      return false;
    }

    if (f.docTypes.isNotEmpty && !f.docTypes.contains(r.docType)) {
      return false;
    }
    if (f.supplierId != null && r.supplierId != f.supplierId) return false;
    if (f.warehouseId != null && r.warehouseId != f.warehouseId) return false;
    if (f.statusFilter != null && r.statusLabel != f.statusFilter) return false;

    switch (f.paymentFilter) {
      case PurchasingReportPaymentFilter.all:
        break;
      case PurchasingReportPaymentFilter.cash:
        if (!r.isCashPayment) return false;
      case PurchasingReportPaymentFilter.credit:
        if (!r.isCreditPayment) return false;
    }

    if (q.isNotEmpty) {
      final hit = r.docCode.toLowerCase().contains(q) ||
          r.supplierName.toLowerCase().contains(q) ||
          r.warehouseName.toLowerCase().contains(q) ||
          r.linkedDocCodes.toLowerCase().contains(q);
      if (!hit) return false;
    }

    return true;
  }

  static PurchasingDocumentsReportKpis computeKpis(
    List<PurchasingDocumentReportRow> rows,
  ) {
    var piNet = 0.0;
    var prNet = 0.0;
    var unpaid = 0.0;
    for (final r in rows) {
      if (r.docType == PurchasingReportDocType.pi &&
          r.statusTone != MasterSemanticColor.rose) {
        piNet += r.netTotal;
        unpaid += r.remainingAmount;
      } else if (r.docType == PurchasingReportDocType.pr &&
          r.statusTone != MasterSemanticColor.rose) {
        prNet += r.netTotal;
      }
    }
    return PurchasingDocumentsReportKpis(
      totalDocsCount: rows.length,
      totalInvoicesNet: piNet,
      totalReturnsNet: prNet,
      netPurchases: piNet - prNet,
      totalUnpaidCredit: unpaid,
    );
  }
}

class PurchasingDocumentsReportNotifier
    extends Notifier<PurchasingDocumentsReportState> {
  @override
  PurchasingDocumentsReportState build() =>
      const PurchasingDocumentsReportState();

  void setSearchQuery(String v) => state = state.copyWith(searchQuery: v);

  void setDateRange(DateTime? start, DateTime? end) => state = state.copyWith(
        startDate: start,
        clearStartDate: start == null,
        endDate: end,
        clearEndDate: end == null,
      );

  void setSingleDocType(PurchasingReportDocType? docType) => state =
      state.copyWith(
        docTypes: docType == null ? const {} : {docType},
        clearActivePreset: true,
      );

  void toggleDocType(PurchasingReportDocType t) {
    final next = Set<PurchasingReportDocType>.from(state.docTypes);
    if (next.contains(t)) {
      next.remove(t);
    } else {
      next.add(t);
    }
    state = state.copyWith(docTypes: next, clearActivePreset: true);
  }

  void clearDocTypes() =>
      state = state.copyWith(docTypes: const {}, clearActivePreset: true);

  void setSupplierId(String? id) => state =
      state.copyWith(supplierId: id, clearSupplier: id == null);

  void setWarehouseId(String? id) => state =
      state.copyWith(warehouseId: id, clearWarehouse: id == null);

  void setPaymentFilter(PurchasingReportPaymentFilter f) =>
      state = state.copyWith(paymentFilter: f);

  void setStatusFilter(String? status) =>
      state = state.copyWith(statusFilter: status, clearStatus: status == null);

  void setGroupBy(PurchasingReportGroupBy g) =>
      state = state.copyWith(groupBy: g, clearActivePreset: true);

  void toggleSort(String columnId) {
    if (state.sortColumnId == columnId) {
      state = state.copyWith(
        sortAscending: !state.sortAscending,
        clearActivePreset: true,
      );
    } else {
      state = state.copyWith(
        sortColumnId: columnId,
        sortAscending: true,
        clearActivePreset: true,
      );
    }
  }

  void setVisibleColumns(List<String> columnIds) {
    if (columnIds.isEmpty) return;
    state = state.copyWith(
      visibleColumnIds: List.unmodifiable(columnIds),
      clearActivePreset: true,
    );
  }

  void applyPreset(WatadReportPreset preset) {
    final nextTypes = switch (preset.id) {
      'preset_purch_po' => {PurchasingReportDocType.po},
      'preset_purch_grn' => {PurchasingReportDocType.grn},
      'preset_purch_pi' => {PurchasingReportDocType.pi},
      'preset_purch_pr' => {PurchasingReportDocType.pr},
      'preset_purch_all' => <PurchasingReportDocType>{},
      _ => state.docTypes,
    };
    state = state.copyWith(
      docTypes: nextTypes,
      visibleColumnIds: List.unmodifiable(preset.visibleColumnIds),
      groupBy: PurchasingReportGroupBy.fromKey(preset.groupByKey),
      sortColumnId: preset.sortColumnId,
      clearSortColumn: preset.sortColumnId == null,
      sortAscending: preset.sortAscending,
      activePresetId: preset.id,
    );
  }

  void resetFilters() {
    state = state.copyWith(
      searchQuery: '',
      clearStartDate: true,
      clearEndDate: true,
      docTypes: const {},
      clearSupplier: true,
      clearWarehouse: true,
      paymentFilter: PurchasingReportPaymentFilter.all,
      clearStatus: true,
      groupBy: PurchasingReportGroupBy.none,
    );
  }
}

final purchasingDocumentsReportProvider = NotifierProvider<
    PurchasingDocumentsReportNotifier, PurchasingDocumentsReportState>(
  PurchasingDocumentsReportNotifier.new,
);

final purchasingDocumentsRawProvider =
    Provider<List<PurchasingDocumentReportRow>>((ref) {
  final pos = ref.watch(purchaseOrdersProvider.select((s) => s.orders));
  final grns = ref.watch(goodsReceiptsProvider);
  final pis = ref.watch(purchaseInvoicesProvider);
  final prs = ref.watch(purchaseReturnsProvider);
  final control = ref.watch(purchasingControlSettingsProvider);
  final state = ref.watch(purchasingDocumentsReportProvider);

  return PurchasingDocumentsReportEngine.aggregateDocuments(
    purchaseOrders: pos,
    goodsReceipts: grns,
    purchaseInvoices: pis,
    purchaseReturns: prs,
    blindReceivingMode: control.blindReceivingMode && state.isStrictGrnFilter,
  );
});

final purchasingDocumentsResultProvider =
    Provider<WatadReportResult<PurchasingDocumentReportRow>>((ref) {
  final raw = ref.watch(purchasingDocumentsRawProvider);
  final state = ref.watch(purchasingDocumentsReportProvider);
  final blind =
      ref.watch(purchasingControlSettingsProvider).blindReceivingMode;
  final visibleCols = state.visibleColumns(blindReceivingMode: blind);
  final filtered = PurchasingDocumentsReportEngine.filterRows(
    rows: raw,
    filter: state,
  );

  return WatadReportEngine.process<PurchasingDocumentReportRow>(
    rows: filtered,
    visibleColumns: visibleCols,
    sortColumnId: state.sortColumnId,
    sortAscending: state.sortAscending,
    groupByKey: state.groupBy.key,
    groupTitleResolver: (row, key) {
      return switch (PurchasingReportGroupBy.fromKey(key)) {
        PurchasingReportGroupBy.none => '',
        PurchasingReportGroupBy.docType => row.docTypeLabel,
        PurchasingReportGroupBy.supplier => row.supplierName,
        PurchasingReportGroupBy.warehouse => row.warehouseName,
        PurchasingReportGroupBy.month => row.monthKey,
      };
    },
  );
});

final purchasingDocumentsKpiProvider =
    Provider<PurchasingDocumentsReportKpis>((ref) {
  final rows = ref.watch(purchasingDocumentsResultProvider).flatRows;
  return PurchasingDocumentsReportEngine.computeKpis(rows);
});
