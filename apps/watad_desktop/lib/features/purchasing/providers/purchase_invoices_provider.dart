import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../auth/state/auth_controller.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../models/goods_receipt_models.dart';
import '../models/purchase_invoice_models.dart';
import '../models/purchase_order_models.dart';
import '../utils/goods_receipt_engine.dart';
import '../utils/purchase_invoice_engine.dart';
import 'goods_receipts_provider.dart';
import 'purchase_orders_provider.dart';

enum PurchaseInvoiceFilterTab {
  all('الكل'),
  posted('معتمدة'),
  draft('مسودة'),
  unpaidOrPartial('آجل / سداد جزئي'),
  overdue('متأخرة السداد'),
  paid('مسددة'),
  cancelled('ملغاة');

  const PurchaseInvoiceFilterTab(this.labelAr);
  final String labelAr;
}

enum PurchaseInvoiceDatePreset {
  all('كل التواريخ'),
  today('اليوم'),
  last7Days('آخر 7 أيام'),
  thisMonth('هذا الشهر'),
  custom('نطاق مخصص');

  const PurchaseInvoiceDatePreset(this.labelAr);
  final String labelAr;
}

enum PurchaseInvoiceSortOption {
  newest('الأحدث أولاً'),
  highestTotal('الأعلى قيمة'),
  highestRemaining('الأعلى متبقي'),
  nearestDueDate('الأقرب استحقاقاً');

  const PurchaseInvoiceSortOption(this.labelAr);
  final String labelAr;
}

@immutable
class PurchaseInvoicesFilterState {
  const PurchaseInvoicesFilterState({
    this.tab = PurchaseInvoiceFilterTab.all,
    this.datePreset = PurchaseInvoiceDatePreset.all,
    this.customDateRange,
    this.supplierIdFilter,
    this.warehouseIdFilter,
    this.searchQuery = '',
    this.sortOption = PurchaseInvoiceSortOption.newest,
  });

  final PurchaseInvoiceFilterTab tab;
  final PurchaseInvoiceDatePreset datePreset;
  final DateTimeRange? customDateRange;
  final String? supplierIdFilter;
  final String? warehouseIdFilter;
  final String searchQuery;
  final PurchaseInvoiceSortOption sortOption;

  bool get hasActiveFilters =>
      tab != PurchaseInvoiceFilterTab.all ||
      datePreset != PurchaseInvoiceDatePreset.all ||
      supplierIdFilter != null ||
      warehouseIdFilter != null ||
      searchQuery.trim().isNotEmpty;

  PurchaseInvoicesFilterState copyWith({
    PurchaseInvoiceFilterTab? tab,
    PurchaseInvoiceDatePreset? datePreset,
    DateTimeRange? customDateRange,
    bool clearCustomDateRange = false,
    String? supplierIdFilter,
    bool clearSupplier = false,
    String? warehouseIdFilter,
    bool clearWarehouse = false,
    String? searchQuery,
    PurchaseInvoiceSortOption? sortOption,
  }) {
    return PurchaseInvoicesFilterState(
      tab: tab ?? this.tab,
      datePreset: datePreset ?? this.datePreset,
      customDateRange: clearCustomDateRange
          ? null
          : (customDateRange ?? this.customDateRange),
      supplierIdFilter:
          clearSupplier ? null : (supplierIdFilter ?? this.supplierIdFilter),
      warehouseIdFilter: clearWarehouse
          ? null
          : (warehouseIdFilter ?? this.warehouseIdFilter),
      searchQuery: searchQuery ?? this.searchQuery,
      sortOption: sortOption ?? this.sortOption,
    );
  }
}

@immutable
class PurchaseInvoicesKpis {
  const PurchaseInvoicesKpis({
    required this.postedTotalValue,
    required this.postedCount,
    required this.paidTotal,
    required this.remainingDueTotal,
    required this.overduePaymentCount,
    required this.draftsCount,
    required this.draftsValue,
  });

  final double postedTotalValue;
  final int postedCount;
  final double paidTotal;
  final double remainingDueTotal;
  final int overduePaymentCount;
  final int draftsCount;
  final double draftsValue;
}

class PurchaseInvoicesFilterNotifier
    extends Notifier<PurchaseInvoicesFilterState> {
  @override
  PurchaseInvoicesFilterState build() => const PurchaseInvoicesFilterState();

  void setTab(PurchaseInvoiceFilterTab tab) {
    state = state.copyWith(tab: tab);
  }

  void setDatePreset(PurchaseInvoiceDatePreset preset) {
    state = state.copyWith(
      datePreset: preset,
      clearCustomDateRange: preset != PurchaseInvoiceDatePreset.custom,
    );
  }

  void setCustomDateRange(DateTimeRange range) {
    state = state.copyWith(
      datePreset: PurchaseInvoiceDatePreset.custom,
      customDateRange: range,
    );
  }

  void setSupplierFilter(String? supplierId) {
    state = state.copyWith(
      supplierIdFilter: supplierId,
      clearSupplier: supplierId == null,
    );
  }

  void setWarehouseFilter(String? warehouseId) {
    state = state.copyWith(
      warehouseIdFilter: warehouseId,
      clearWarehouse: warehouseId == null,
    );
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setSortOption(PurchaseInvoiceSortOption sort) {
    state = state.copyWith(sortOption: sort);
  }

  void resetAll() {
    state = const PurchaseInvoicesFilterState();
  }
}

class PurchaseInvoicesNotifier extends Notifier<List<PurchaseInvoice>> {
  int _nextSequence = 10;
  int _nextAutoGrnSequence = 7;

  @override
  List<PurchaseInvoice> build() => _buildSeedInvoices();

  String _currentActorName() =>
      ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';

  String peekNextCode() => PurchaseInvoice.formatCode(_nextSequence);

  String peekNextAutoGrnCode() =>
      PurchaseInvoice.formatAutoGrnCode(_nextAutoGrnSequence);

  PurchaseInvoice? byId(String id) {
    for (final inv in state) {
      if (inv.id == id) return inv;
    }
    return null;
  }

  /// Creates or updates a draft invoice and records an audit event.
  PurchaseInvoice saveDraft(PurchaseInvoice draft) {
    final existing = draft.id.isNotEmpty ? byId(draft.id) : null;
    final actor = _currentActorName();

    if (existing != null) {
      final updated = draft.copyWith(
        status: PurchaseInvoiceStatus.draft,
        isStockPosted: false,
      );
      state = [
        for (final inv in state)
          if (inv.id == updated.id) updated else inv,
      ];
      ref.read(auditLogProvider.notifier).record(
            module: AuditModule.purchasing,
            action: AuditAction.updated,
            severity: AuditSeverity.info,
            entityType: 'purchase_invoice',
            entityId: updated.id,
            entityCode: updated.code,
            entityTitle:
                'فاتورة شراء ${updated.code} - ${updated.supplierNameSnapshot}',
            summaryAr: 'تحديث مسودة فاتورة الشراء ${updated.code}',
          );
      return updated;
    }

    final seq = _nextSequence++;
    final created = draft.copyWith(
      id: draft.id.isEmpty ? 'pi_$seq' : draft.id,
      sequenceNumber: seq,
      status: PurchaseInvoiceStatus.draft,
      isStockPosted: false,
      createdBy: actor,
    );
    state = [created, ...state];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.created,
          severity: AuditSeverity.info,
          entityType: 'purchase_invoice',
          entityId: created.id,
          entityCode: created.code,
          entityTitle:
              'فاتورة شراء ${created.code} - ${created.supplierNameSnapshot}',
          summaryAr:
              'إنشاء مسودة فاتورة شراء للمورد ${created.supplierNameSnapshot}',
        );
    return created;
  }

  /// One-Click Automatic Posting Engine:
  /// Validates duplicate supplier paper invoice, assigns PI + Auto-GRN codes,
  /// updates warehouse stock + AVCO + lastNetCost, updates supplier balance &
  /// target achievement, syncs linked POs, and logs an audit event.
  ({String? error, PurchaseInvoice? posted}) postInvoice(
    PurchaseInvoice invoice, {
    bool applySellingPriceUpdates = false,
  }) {
    final duplicate = PurchaseInvoiceEngine.findDuplicateSupplierInvoice(
      existingInvoices: state,
      supplierId: invoice.supplierId,
      supplierInvoiceNumber: invoice.supplierInvoiceNumber,
      excludeInvoiceId: invoice.id.isEmpty ? null : invoice.id,
    );
    if (duplicate != null) {
      return (
        error:
            'رقم فاتورة المورد (${invoice.supplierInvoiceNumber}) مسجل مسبقاً في الفاتورة ${duplicate.code} لنفس المورد.',
        posted: null,
      );
    }

    final existing = invoice.id.isNotEmpty ? byId(invoice.id) : null;
    if (existing != null && existing.status == PurchaseInvoiceStatus.posted) {
      return (
        error: 'الفاتورة ${existing.code} معتمدة بالفعل.',
        posted: null,
      );
    }

    // Receiving Policy Guard
    final settings = ref.read(purchasingControlSettingsProvider);
    if (settings.receivingPolicy == ReceivingPolicy.requireGrnBeforeInvoice &&
        invoice.lines.any((l) => !l.isBackedByGrn)) {
      return (
        error:
            'السياسة الرقابية مفعّلة: لا يمكن اعتماد أصناف بدون سند توريد مخزني مسبق.',
        posted: null,
      );
    }

    // 3-Way Match Hard Block Guard
    final allGrns = ref.read(goodsReceiptsProvider);
    final allPos = ref.read(purchaseOrdersProvider).orders;
    final grnIds = <String>{
      ...invoice.linkedGrnIds,
      for (final l in invoice.lines)
        if (l.sourceGrnId != null) l.sourceGrnId!,
    };
    final poIds = <String>{
      ...invoice.linkedPurchaseOrderIds,
      for (final l in invoice.lines)
        if (l.sourcePurchaseOrderId != null) l.sourcePurchaseOrderId!,
    };
    final linkedGrns =
        allGrns.where((g) => grnIds.contains(g.id)).toList(growable: false);
    final linkedPos =
        allPos.where((p) => poIds.contains(p.id)).toList(growable: false);

    if (linkedGrns.isNotEmpty || linkedPos.isNotEmpty) {
      final matchReport = GoodsReceiptEngine.evaluateThreeWayMatch(
        invoice: invoice,
        linkedGrns: linkedGrns,
        linkedPos: linkedPos,
        settings: settings,
      );
      if (matchReport.isBlocked) {
        final blocked = matchReport.issues
            .where((i) => i.severity == ThreeWayMatchSeverity.blocked)
            .map((i) => '${i.productName}: ${i.detailsAr}')
            .join(' | ');
        return (
          error: 'فشل المطابقة الثلاثية: $blocked',
          posted: null,
        );
      }
    }

    final hasUnlinkedLines = invoice.lines.any((l) => !l.isBackedByGrn);
    final actor = _currentActorName();
    final now = DateTime.now();
    final seq = existing != null ? existing.sequenceNumber : _nextSequence++;
    final autoGrn = (hasUnlinkedLines && invoice.autoGrnCode == null)
        ? PurchaseInvoice.formatAutoGrnCode(_nextAutoGrnSequence++)
        : invoice.autoGrnCode;

    final clampedPaid = invoice.paymentMethod == PurchasePaymentMethod.cash
        ? invoice.netTotal
        : invoice.paidAmount.clamp(0.0, invoice.netTotal);

    final linkedGrnCodesResolved = <String>{
      ...invoice.linkedGrnCodes,
      for (final g in linkedGrns) g.code,
    }.toList(growable: false);

    final posted = invoice.copyWith(
      id: invoice.id.isEmpty ? 'pi_$seq' : invoice.id,
      sequenceNumber: seq,
      status: PurchaseInvoiceStatus.posted,
      isStockPosted: true,
      linkedGrnIds: grnIds.toList(growable: false),
      linkedGrnCodes: linkedGrnCodesResolved,
      autoGrnCode: autoGrn,
      paidAmount: clampedPaid,
      postedAt: now,
      postedBy: actor,
      createdBy: existing?.createdBy ?? actor,
    );

    if (existing != null) {
      state = [
        for (final inv in state)
          if (inv.id == posted.id) posted else inv,
      ];
    } else {
      state = [posted, ...state];
    }

    // 1. Line-by-line Anti-Double-Stock stock/AVCO update
    final productsNotifier = ref.read(productsProvider.notifier);
    final priceDiffs = <AuditFieldDiff>[];
    final grnLineBilling =
        <String, ({double billedQty, double billedBonus})>{};
    final unlinkedLines = <PurchaseInvoiceLine>[];
    var totalCogsVariance = 0.0;

    for (final line in posted.lines) {
      final proRataNetTotal =
          PurchaseInvoiceEngine.computeProRataLineNetTotal(posted, line);
      final shouldUpdatePrice =
          applySellingPriceUpdates && line.hasSellingPriceChanged;

      if (line.isBackedByGrn) {
        final provisionalUnit =
            line.provisionalUnitCostSnapshot ?? line.unitNetCost;
        final provisionalTotal = line.receivedQty * provisionalUnit;
        final pieceNetCost = line.totalBasePieces > 0
            ? proRataNetTotal / line.totalBasePieces
            : 0.0;

        totalCogsVariance += productsNotifier.applyPurchaseCostRevaluation(
          productId: line.productId,
          receivedBasePieces: line.totalBasePieces,
          provisionalTotalCost: provisionalTotal,
          finalInvoiceTotalCost: proRataNetTotal,
          newLastNetPieceCost: pieceNetCost,
          updatedSellingPrice: shouldUpdatePrice ? line.sellingPrice : null,
        );

        if (line.sourceGrnLineId != null) {
          grnLineBilling[line.sourceGrnLineId!] = (
            billedQty: line.receivedQty,
            billedBonus: line.bonusQty,
          );
        }
      } else {
        unlinkedLines.add(line);
        productsNotifier.applyPurchaseReceipt(
          productId: line.productId,
          warehouseId: posted.warehouseId,
          incomingBasePieces: line.totalBasePieces,
          incomingTotalNetCost: proRataNetTotal,
          newRetailSellingPrice: shouldUpdatePrice ? line.sellingPrice : null,
        );
      }

      if (shouldUpdatePrice) {
        priceDiffs.add(
          AuditFieldDiff(
            fieldKey: 'salePrice_${line.productCode}',
            fieldLabelAr: 'سعر بيع ${line.productName}',
            oldValue:
                '${line.catalogSellingPriceSnapshot.toStringAsFixed(2)} ج.م',
            newValue: '${line.sellingPrice.toStringAsFixed(2)} ج.م',
            isSensitive: true,
          ),
        );
      }
    }

    // 2. Update supplier payable balance & monthly/yearly target achievement
    ref.read(partnersProvider.notifier).applyPurchaseInvoiceImpact(
          supplierId: posted.supplierId,
          balanceDelta: posted.remainingDue,
          purchaseAmountDelta: posted.netTotal,
        );

    // 3. Apply GRN billing & sync ONLY unlinked direct PO lines
    if (grnLineBilling.isNotEmpty) {
      ref.read(goodsReceiptsProvider.notifier).applyInvoiceBilling(
            invoiceId: posted.id,
            invoiceCode: posted.code,
            grnLineBilling: grnLineBilling,
          );
    }

    if (unlinkedLines.isNotEmpty) {
      final directInvoiceSubset = posted.copyWith(lines: unlinkedLines);
      ref
          .read(purchaseOrdersProvider.notifier)
          .applyInvoiceReceipt(directInvoiceSubset);
      if (autoGrn != null) {
        ref
            .read(goodsReceiptsProvider.notifier)
            .registerAutoGrnFromInvoice(directInvoiceSubset);
      }
    }

    // 4. Record global append-only Audit event
    final grnTag = linkedGrnCodesResolved.isNotEmpty
        ? ' (مطابق مع ${linkedGrnCodesResolved.join("، ")})'
        : (autoGrn != null ? ' (توريد تلقائي $autoGrn)' : '');
    final cogsTag = totalCogsVariance.abs() > 0.01
        ? ' • تسوية تكلفة مباع مسبقاً: ${totalCogsVariance.toStringAsFixed(2)} ج.م'
        : '';

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.approved,
          severity: AuditSeverity.info,
          entityType: 'purchase_invoice',
          entityId: posted.id,
          entityCode: posted.code,
          entityTitle:
              'فاتورة شراء ${posted.code} - ${posted.supplierNameSnapshot}',
          summaryAr:
              'اعتماد فاتورة شراء بقيمة ${posted.netTotal.toStringAsFixed(2)} ج.م$grnTag$cogsTag',
          diffs: priceDiffs,
        );

    return (error: null, posted: posted);
  }

  /// Records a full or partial payment against a posted invoice.
  String? recordPayment({
    required String invoiceId,
    required double amount,
    required PurchasePaymentMethod method,
    String? note,
  }) {
    final target = byId(invoiceId);
    if (target == null) return 'الفاتورة غير موجودة.';
    if (target.status != PurchaseInvoiceStatus.posted) {
      return 'لا يمكن تسجيل سداد لفاتورة غير معتمدة.';
    }
    if (amount <= 0) return 'يرجى إدخال مبلغ سداد صحيح أكبر من صفر.';

    final applied = math.min(amount, target.remainingDue);
    if (applied <= 0.001) return 'الفاتورة مسددة بالكامل بالفعل.';

    final nextPaid = (target.paidAmount + applied).clamp(0.0, target.netTotal);
    final updated = target.copyWith(
      paidAmount: nextPaid,
      paymentMethod: method,
    );

    state = [
      for (final inv in state)
        if (inv.id == invoiceId) updated else inv,
    ];

    ref.read(partnersProvider.notifier).applyPurchaseInvoiceImpact(
          supplierId: target.supplierId,
          balanceDelta: -applied,
        );

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.updated,
          severity: AuditSeverity.info,
          entityType: 'purchase_invoice',
          entityId: updated.id,
          entityCode: updated.code,
          entityTitle:
              'فاتورة شراء ${updated.code} - ${updated.supplierNameSnapshot}',
          summaryAr:
              'تسجيل دفعة سداد ${applied.toStringAsFixed(2)} ج.م (${method.labelAr})',
          note: note,
          diffs: [
            AuditFieldDiff(
              fieldKey: 'paidAmount',
              fieldLabelAr: 'المبلغ المسدد',
              oldValue: '${target.paidAmount.toStringAsFixed(2)} ج.م',
              newValue: '${nextPaid.toStringAsFixed(2)} ج.م',
              isSensitive: true,
            ),
          ],
        );

    return null;
  }

  /// Records a posted Purchase Return against [invoiceId], updating line
  /// `returnedQty`/`returnedBonusQty` and appending [returnId]/[returnCode] to
  /// `linkedReturnIds`/`linkedReturnCodes`.
  void applyReturnReference({
    required String invoiceId,
    required String returnId,
    required String returnCode,
    required Map<String, ({double returnedQty, double returnedBonusQty})>
        returnedByInvoiceLineId,
  }) {
    final target = byId(invoiceId);
    if (target == null) return;

    final updatedLines = [
      for (final line in target.lines)
        if (returnedByInvoiceLineId.containsKey(line.lineId))
          line.copyWith(
            returnedQty: line.returnedQty +
                returnedByInvoiceLineId[line.lineId]!.returnedQty,
            returnedBonusQty: line.returnedBonusQty +
                returnedByInvoiceLineId[line.lineId]!.returnedBonusQty,
          )
        else
          line,
    ];

    final nextIds = target.linkedReturnIds.contains(returnId)
        ? target.linkedReturnIds
        : [...target.linkedReturnIds, returnId];
    final nextCodes = target.linkedReturnCodes.contains(returnCode)
        ? target.linkedReturnCodes
        : [...target.linkedReturnCodes, returnCode];

    final updated = target.copyWith(
      lines: updatedLines,
      linkedReturnIds: nextIds,
      linkedReturnCodes: nextCodes,
    );

    state = [
      for (final inv in state)
        if (inv.id == invoiceId) updated else inv,
    ];
  }

  /// Cancels a posted or draft invoice with a required reason and logs a
  /// critical audit event.
  void cancelInvoice(String invoiceId, String reason) {
    final target = byId(invoiceId);
    if (target == null || target.status == PurchaseInvoiceStatus.cancelled) {
      return;
    }
    final updated = target.copyWith(
      status: PurchaseInvoiceStatus.cancelled,
      cancellationReason: reason.trim(),
    );
    state = [
      for (final inv in state)
        if (inv.id == invoiceId) updated else inv,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.cancelled,
          severity: AuditSeverity.critical,
          entityType: 'purchase_invoice',
          entityId: updated.id,
          entityCode: updated.code,
          entityTitle:
              'فاتورة شراء ${updated.code} - ${updated.supplierNameSnapshot}',
          summaryAr: 'إلغاء فاتورة الشراء ${updated.code}',
          note: reason.trim(),
          diffs: [
            AuditFieldDiff(
              fieldKey: 'status',
              fieldLabelAr: 'حالة الفاتورة',
              oldValue: target.status.labelAr,
              newValue: PurchaseInvoiceStatus.cancelled.labelAr,
              isSensitive: true,
            ),
          ],
        );
  }

  bool deleteDraft(String invoiceId) {
    final target = byId(invoiceId);
    if (target == null || target.status != PurchaseInvoiceStatus.draft) {
      return false;
    }
    state = state.where((i) => i.id != invoiceId).toList(growable: false);
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.deleted,
          severity: AuditSeverity.critical,
          entityType: 'purchase_invoice',
          entityId: target.id,
          entityCode: target.code,
          entityTitle:
              'فاتورة شراء ${target.code} - ${target.supplierNameSnapshot}',
          summaryAr: 'حذف مسودة فاتورة الشراء ${target.code}',
        );
    return true;
  }

  List<PurchaseInvoice> _buildSeedInvoices() {
    final suppliers =
        ref.read(partnersProvider).where((p) => p.isSupplier).toList();
    final warehouses = ref.read(warehousesProvider);
    final products = ref.read(productsProvider).products;
    final units = ref.read(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};
    final orders = ref.read(purchaseOrdersProvider).orders;

    WatadPartner supAt(int i) => suppliers[i % suppliers.length];
    WatadWarehouse whAt(int i) => warehouses[i % warehouses.length];
    WatadProduct prodAt(int i) => products[i % products.length];

    PurchaseOrder? poBySeq(int seq) {
      for (final o in orders) {
        if (o.sequenceNumber == seq) return o;
      }
      return null;
    }

    PurchaseInvoiceLine lineFromProd(
      String id,
      WatadProduct p, {
      required double qty,
      double bonus = 0,
      double? unitNetCostOverride,
      DateTime? expiryDate,
      PaperInvoiceCostBreakdown? breakdown,
      PurchaseOrder? linkedPo,
    }) {
      final purUnit = p.units.firstWhere(
        (u) => u.isDefaultPurchase,
        orElse: () => p.baseUnit,
      );
      final uName = unitNames[purUnit.unitId] ?? 'وحدة';
      final factor = purUnit.conversionFactor;
      final label = factor > 1 ? '$uName × ${factor.toInt()}' : uName;
      final defaultNet =
          (p.lastNetCost > 0 ? p.lastNetCost : p.averageCost) * factor;
      final netCost = unitNetCostOverride ?? (defaultNet > 0 ? defaultNet : 100);
      final catalogPrice = p.effectiveSalePrice(p.baseUnit);

      return PurchaseInvoiceLine(
        lineId: id,
        productId: p.id,
        productCode: p.itemCode,
        productName: p.nameAr,
        primaryBarcode: purUnit.barcodes.isNotEmpty
            ? purUnit.barcodes.first.barcode
            : null,
        unitId: purUnit.unitId,
        unitName: label,
        conversionFactor: factor,
        receivedQty: qty,
        bonusQty: bonus,
        unitNetCost: netCost,
        paperBreakdown: breakdown,
        lastNetCostSnapshot: defaultNet,
        sellingPrice: catalogPrice,
        catalogSellingPriceSnapshot: catalogPrice,
        expiryDate: expiryDate,
        sourcePurchaseOrderId: linkedPo?.id,
        sourcePurchaseOrderCode: linkedPo?.code,
        sourcePurchaseOrderLineId:
            linkedPo != null && linkedPo.lines.isNotEmpty
                ? linkedPo.lines.first.lineId
                : null,
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final s1 = supAt(0);
    final s2 = supAt(1);
    final s3 = supAt(2);
    final s4 = supAt(3);
    final whMain = whAt(0);
    final whCold = whAt(1);

    final po1 = poBySeq(1);
    final po2 = poBySeq(2);
    final po10 = poBySeq(10);

    final p1 = prodAt(0);
    final p2 = prodAt(1);
    final p3 = prodAt(2);
    final p4 = prodAt(3);
    final p5 = prodAt(4);
    final p6 = prodAt(5);

    final inv1Lines = [
      lineFromProd('pil_1_1', p1, qty: 24, bonus: 2, linkedPo: po10),
      lineFromProd(
        'pil_1_2',
        p2,
        qty: 18,
        expiryDate: today.add(const Duration(days: 45)),
      ),
    ];
    final inv1Total = inv1Lines.fold(0.0, (s, l) => s + l.lineNetTotal);

    final inv4Lines = [
      lineFromProd(
        'pil_4_1',
        p1,
        qty: 40,
        bonus: 4,
        linkedPo: po1,
        breakdown: const PaperInvoiceCostBreakdown(
          paperGrossUnitPrice: 260,
          discount1Percent: 5,
          discount2Percent: 2,
          taxPercent: 14,
        ),
      ),
    ];
    final inv4Total = inv4Lines.fold(0.0, (s, l) => s + l.lineNetTotal);

    final inv6Lines = [
      lineFromProd('pil_6_1', p5, qty: 30, bonus: 3),
      lineFromProd('pil_6_2', p6, qty: 15),
    ];
    final inv6Total = inv6Lines.fold(0.0, (s, l) => s + l.lineNetTotal);

    return <PurchaseInvoice>[
      // 1. Posted + Paid (Cash) linked to PO10
      PurchaseInvoice(
        id: 'pi_1',
        sequenceNumber: 1,
        supplierInvoiceNumber: 'INV-88412',
        paperInvoiceTotal: inv1Total,
        supplierId: s1.id,
        supplierCodeSnapshot: s1.code,
        supplierNameSnapshot: s1.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        invoiceDate: today.subtract(const Duration(days: 1)),
        dueDate: today.subtract(const Duration(days: 1)),
        status: PurchaseInvoiceStatus.posted,
        paymentMethod: PurchasePaymentMethod.cash,
        paidAmount: inv1Total,
        linkedPurchaseOrderIds: po10 != null ? [po10.id] : const [],
        linkedPurchaseOrderCodes: po10 != null ? [po10.code] : const [],
        autoGrnCode: 'GRN000000001',
        isStockPosted: true,
        notes: 'توريد ألبان ومشروبات — مسددة نقدياً عند الاستلام.',
        lines: inv1Lines,
        postedAt: now.subtract(const Duration(days: 1)),
        postedBy: 'طارق إبراهيم',
      ),
      // 2. Posted + Partially Paid (linked to PO2)
      PurchaseInvoice(
        id: 'pi_2',
        sequenceNumber: 2,
        supplierInvoiceNumber: 'SH-2026-441',
        supplierId: s3.id,
        supplierCodeSnapshot: s3.code,
        supplierNameSnapshot: s3.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        invoiceDate: today.subtract(const Duration(days: 2)),
        dueDate: today.add(const Duration(days: 12)),
        status: PurchaseInvoiceStatus.posted,
        paymentMethod: PurchasePaymentMethod.partialCash,
        paidAmount: 4500,
        linkedPurchaseOrderIds: po2 != null ? [po2.id] : const [],
        linkedPurchaseOrderCodes: po2 != null ? [po2.code] : const [],
        autoGrnCode: 'GRN000000002',
        isStockPosted: true,
        notes: 'دفعة أولى من أمر الشراء — مدفوع 4,500 ج.م نقدي.',
        lines: [
          lineFromProd(
            'pil_2_1',
            p3,
            qty: 30,
            bonus: 3,
            unitNetCostOverride:
                (p3.lastNetCost * p3.baseUnit.conversionFactor) * 1.06,
            expiryDate: today.add(const Duration(days: 22)),
            linkedPo: po2,
          ),
          lineFromProd('pil_2_2', p4, qty: 15),
        ],
        postedAt: now.subtract(const Duration(days: 2)),
        postedBy: 'كريم مصطفى',
      ),
      // 3. Posted + Unpaid OVERDUE by 4 days
      PurchaseInvoice(
        id: 'pi_3',
        sequenceNumber: 3,
        supplierInvoiceNumber: '77409',
        supplierId: s2.id,
        supplierCodeSnapshot: s2.code,
        supplierNameSnapshot: s2.nameAr,
        warehouseId: whCold.id,
        warehouseNameSnapshot: whCold.name,
        invoiceDate: today.subtract(const Duration(days: 18)),
        dueDate: today.subtract(const Duration(days: 4)),
        status: PurchaseInvoiceStatus.posted,
        paymentMethod: PurchasePaymentMethod.credit,
        paidAmount: 0,
        autoGrnCode: 'GRN000000003',
        isStockPosted: true,
        notes: 'فاتورة ثلاجات آجل 14 يوم — مستحقة السداد.',
        lines: [
          lineFromProd(
            'pil_3_1',
            p2,
            qty: 40,
            bonus: 4,
            expiryDate: today.add(const Duration(days: 14)),
          ),
        ],
        postedAt: now.subtract(const Duration(days: 18)),
        postedBy: 'طارق إبراهيم',
      ),
      // 4. Posted + Paid (Bank Transfer) linked to PO1
      PurchaseInvoice(
        id: 'pi_4',
        sequenceNumber: 4,
        supplierInvoiceNumber: 'JH-90211',
        paperInvoiceTotal: inv4Total,
        supplierId: s1.id,
        supplierCodeSnapshot: s1.code,
        supplierNameSnapshot: s1.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        invoiceDate: today.subtract(const Duration(days: 7)),
        dueDate: today.add(const Duration(days: 23)),
        status: PurchaseInvoiceStatus.posted,
        paymentMethod: PurchasePaymentMethod.bankTransfer,
        paidAmount: inv4Total,
        linkedPurchaseOrderIds: po1 != null ? [po1.id] : const [],
        linkedPurchaseOrderCodes: po1 != null ? [po1.code] : const [],
        autoGrnCode: 'GRN000000004',
        isStockPosted: true,
        notes: 'سداد عبر تحويل بنكي لحساب شركة جهينة.',
        lines: inv4Lines,
        postedAt: now.subtract(const Duration(days: 7)),
        postedBy: 'طارق إبراهيم',
      ),
      // 5. Posted + Unpaid OVERDUE by 2 days with Paper Variance
      PurchaseInvoice(
        id: 'pi_5',
        sequenceNumber: 5,
        supplierInvoiceNumber: 'MR-55102',
        paperInvoiceTotal: 6420,
        supplierId: s4.id,
        supplierCodeSnapshot: s4.code,
        supplierNameSnapshot: s4.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        invoiceDate: today.subtract(const Duration(days: 16)),
        dueDate: today.subtract(const Duration(days: 2)),
        status: PurchaseInvoiceStatus.posted,
        paymentMethod: PurchasePaymentMethod.credit,
        paidAmount: 0,
        autoGrnCode: 'GRN000000005',
        isStockPosted: true,
        lines: [
          lineFromProd('pil_5_1', p4, qty: 20),
          lineFromProd('pil_5_2', p5, qty: 12),
        ],
        postedAt: now.subtract(const Duration(days: 16)),
        postedBy: 'كريم مصطفى',
      ),
      // 6. Posted + Partially Paid (today)
      PurchaseInvoice(
        id: 'pi_6',
        sequenceNumber: 6,
        supplierInvoiceNumber: 'ED-31904',
        supplierId: s3.id,
        supplierCodeSnapshot: s3.code,
        supplierNameSnapshot: s3.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        invoiceDate: today,
        dueDate: today.add(const Duration(days: 20)),
        status: PurchaseInvoiceStatus.posted,
        paymentMethod: PurchasePaymentMethod.partialCash,
        paidAmount: (inv6Total * 0.5).roundToDouble(),
        autoGrnCode: 'GRN000000006',
        isStockPosted: true,
        lines: inv6Lines,
        postedAt: now,
        postedBy: 'طارق إبراهيم',
      ),
      // 7. Draft
      PurchaseInvoice(
        id: 'pi_7',
        sequenceNumber: 7,
        supplierInvoiceNumber: 'DF-1029',
        supplierId: s2.id,
        supplierCodeSnapshot: s2.code,
        supplierNameSnapshot: s2.nameAr,
        warehouseId: whCold.id,
        warehouseNameSnapshot: whCold.name,
        invoiceDate: today,
        dueDate: today.add(const Duration(days: 14)),
        status: PurchaseInvoiceStatus.draft,
        notes: 'بانتظار مراجعة بونص المندوب قبل الاعتماد.',
        lines: [
          lineFromProd('pil_7_1', p2, qty: 15, bonus: 1),
        ],
      ),
      // 8. Draft
      PurchaseInvoice(
        id: 'pi_8',
        sequenceNumber: 8,
        supplierId: s4.id,
        supplierCodeSnapshot: s4.code,
        supplierNameSnapshot: s4.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        invoiceDate: today,
        status: PurchaseInvoiceStatus.draft,
        lines: [
          lineFromProd('pil_8_1', p6, qty: 10),
        ],
      ),
      // 9. Cancelled
      PurchaseInvoice(
        id: 'pi_9',
        sequenceNumber: 9,
        supplierInvoiceNumber: 'ERR-0091',
        supplierId: s1.id,
        supplierCodeSnapshot: s1.code,
        supplierNameSnapshot: s1.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        invoiceDate: today.subtract(const Duration(days: 5)),
        status: PurchaseInvoiceStatus.cancelled,
        cancellationReason: 'خطأ في تسعيرة المورد — تم إعادة الإصدار برقم صحيح',
        lines: [
          lineFromProd('pil_9_1', p1, qty: 5),
        ],
      ),
    ];
  }
}

final purchaseInvoicesProvider =
    NotifierProvider<PurchaseInvoicesNotifier, List<PurchaseInvoice>>(
  PurchaseInvoicesNotifier.new,
);

final purchaseInvoicesFilterProvider = NotifierProvider<
    PurchaseInvoicesFilterNotifier, PurchaseInvoicesFilterState>(
  PurchaseInvoicesFilterNotifier.new,
);

final filteredPurchaseInvoicesProvider =
    Provider<List<PurchaseInvoice>>((ref) {
  final invoices = ref.watch(purchaseInvoicesProvider);
  final filter = ref.watch(purchaseInvoicesFilterProvider);

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final weekStart = today.subtract(const Duration(days: 7));
  final monthStart = DateTime(now.year, now.month, 1);

  final list = invoices.where((inv) {
    switch (filter.tab) {
      case PurchaseInvoiceFilterTab.all:
        break;
      case PurchaseInvoiceFilterTab.posted:
        if (inv.status != PurchaseInvoiceStatus.posted) return false;
      case PurchaseInvoiceFilterTab.draft:
        if (inv.status != PurchaseInvoiceStatus.draft) return false;
      case PurchaseInvoiceFilterTab.unpaidOrPartial:
        if (inv.status != PurchaseInvoiceStatus.posted ||
            inv.paymentStatus == PurchasePaymentStatus.paid) {
          return false;
        }
      case PurchaseInvoiceFilterTab.overdue:
        if (!inv.isPaymentOverdue) return false;
      case PurchaseInvoiceFilterTab.paid:
        if (inv.status != PurchaseInvoiceStatus.posted ||
            inv.paymentStatus != PurchasePaymentStatus.paid) {
          return false;
        }
      case PurchaseInvoiceFilterTab.cancelled:
        if (inv.status != PurchaseInvoiceStatus.cancelled) return false;
    }

    if (filter.supplierIdFilter != null &&
        inv.supplierId != filter.supplierIdFilter) {
      return false;
    }
    if (filter.warehouseIdFilter != null &&
        inv.warehouseId != filter.warehouseIdFilter) {
      return false;
    }

    final invDay = DateTime(
      inv.invoiceDate.year,
      inv.invoiceDate.month,
      inv.invoiceDate.day,
    );
    switch (filter.datePreset) {
      case PurchaseInvoiceDatePreset.all:
        break;
      case PurchaseInvoiceDatePreset.today:
        if (invDay != today) return false;
      case PurchaseInvoiceDatePreset.last7Days:
        if (invDay.isBefore(weekStart)) return false;
      case PurchaseInvoiceDatePreset.thisMonth:
        if (invDay.isBefore(monthStart)) return false;
      case PurchaseInvoiceDatePreset.custom:
        final range = filter.customDateRange;
        if (range != null) {
          final start =
              DateTime(range.start.year, range.start.month, range.start.day);
          final end = DateTime(range.end.year, range.end.month, range.end.day);
          if (invDay.isBefore(start) || invDay.isAfter(end)) return false;
        }
    }

    if (!PurchaseInvoiceSearchMatcher.matches(inv, filter.searchQuery)) {
      return false;
    }

    return true;
  }).toList();

  list.sort((a, b) {
    return switch (filter.sortOption) {
      PurchaseInvoiceSortOption.newest =>
        b.sequenceNumber.compareTo(a.sequenceNumber),
      PurchaseInvoiceSortOption.highestTotal =>
        b.netTotal.compareTo(a.netTotal),
      PurchaseInvoiceSortOption.highestRemaining =>
        b.remainingDue.compareTo(a.remainingDue),
      PurchaseInvoiceSortOption.nearestDueDate => () {
          final da = a.dueDate;
          final db = b.dueDate;
          if (da == null && db == null) {
            return b.sequenceNumber.compareTo(a.sequenceNumber);
          }
          if (da == null) return 1;
          if (db == null) return -1;
          return da.compareTo(db);
        }(),
    };
  });

  return List<PurchaseInvoice>.unmodifiable(list);
});

final purchaseInvoicesKpiProvider = Provider<PurchaseInvoicesKpis>((ref) {
  final invoices = ref.watch(purchaseInvoicesProvider);

  var postedTotalValue = 0.0;
  var postedCount = 0;
  var paidTotal = 0.0;
  var remainingDueTotal = 0.0;
  var overduePaymentCount = 0;
  var draftsCount = 0;
  var draftsValue = 0.0;

  for (final inv in invoices) {
    if (inv.status == PurchaseInvoiceStatus.posted) {
      postedCount++;
      postedTotalValue += inv.netTotal;
      paidTotal += inv.paidAmount;
      remainingDueTotal += inv.remainingDue;
      if (inv.isPaymentOverdue) overduePaymentCount++;
    } else if (inv.status == PurchaseInvoiceStatus.draft) {
      draftsCount++;
      draftsValue += inv.netTotal;
    }
  }

  return PurchaseInvoicesKpis(
    postedTotalValue: postedTotalValue,
    postedCount: postedCount,
    paidTotal: paidTotal,
    remainingDueTotal: remainingDueTotal,
    overduePaymentCount: overduePaymentCount,
    draftsCount: draftsCount,
    draftsValue: draftsValue,
  );
});
