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
import '../models/purchase_invoice_models.dart';
import '../models/purchase_order_models.dart';
import '../models/purchase_return_models.dart';
import '../utils/purchase_return_engine.dart';
import 'purchase_invoices_provider.dart';

enum PurchaseReturnFilterTab {
  all('الكل'),
  posted('معتمدة'),
  draft('مسودة'),
  deductFromBalance('خصم من الرصيد'),
  cashOrBankRefund('استرداد نقدي/بنكي'),
  cancelled('ملغاة');

  const PurchaseReturnFilterTab(this.labelAr);
  final String labelAr;
}

enum PurchaseReturnDatePreset {
  all('كل التواريخ'),
  today('اليوم'),
  last7Days('آخر 7 أيام'),
  thisMonth('هذا الشهر'),
  custom('نطاق مخصص');

  const PurchaseReturnDatePreset(this.labelAr);
  final String labelAr;
}

enum PurchaseReturnSortOption {
  newest('الأحدث أولاً'),
  highestTotal('الأعلى قيمة'),
  supplierAz('المورد أ-ي');

  const PurchaseReturnSortOption(this.labelAr);
  final String labelAr;
}

@immutable
class PurchaseReturnsFilterState {
  const PurchaseReturnsFilterState({
    this.tab = PurchaseReturnFilterTab.all,
    this.searchQuery = '',
    this.warehouseId,
    this.supplierId,
    this.reason,
    this.datePreset = PurchaseReturnDatePreset.all,
    this.customRange,
    this.sortBy = PurchaseReturnSortOption.newest,
  });

  final PurchaseReturnFilterTab tab;
  final String searchQuery;
  final String? warehouseId;
  final String? supplierId;
  final PurchaseReturnReason? reason;
  final PurchaseReturnDatePreset datePreset;
  final DateTimeRange? customRange;
  final PurchaseReturnSortOption sortBy;

  PurchaseReturnsFilterState copyWith({
    PurchaseReturnFilterTab? tab,
    String? searchQuery,
    String? warehouseId,
    bool clearWarehouse = false,
    String? supplierId,
    bool clearSupplier = false,
    PurchaseReturnReason? reason,
    bool clearReason = false,
    PurchaseReturnDatePreset? datePreset,
    DateTimeRange? customRange,
    bool clearCustomRange = false,
    PurchaseReturnSortOption? sortBy,
  }) {
    return PurchaseReturnsFilterState(
      tab: tab ?? this.tab,
      searchQuery: searchQuery ?? this.searchQuery,
      warehouseId: clearWarehouse ? null : (warehouseId ?? this.warehouseId),
      supplierId: clearSupplier ? null : (supplierId ?? this.supplierId),
      reason: clearReason ? null : (reason ?? this.reason),
      datePreset: datePreset ?? this.datePreset,
      customRange: clearCustomRange ? null : (customRange ?? this.customRange),
      sortBy: sortBy ?? this.sortBy,
    );
  }
}

class PurchaseReturnsFilterNotifier
    extends Notifier<PurchaseReturnsFilterState> {
  @override
  PurchaseReturnsFilterState build() => const PurchaseReturnsFilterState();

  void setTab(PurchaseReturnFilterTab tab) => state = state.copyWith(tab: tab);
  void setSearchQuery(String q) => state = state.copyWith(searchQuery: q);
  void setWarehouse(String? id) =>
      state = state.copyWith(warehouseId: id, clearWarehouse: id == null);
  void setSupplier(String? id) =>
      state = state.copyWith(supplierId: id, clearSupplier: id == null);
  void setReason(PurchaseReturnReason? reason) =>
      state = state.copyWith(reason: reason, clearReason: reason == null);
  void setDatePreset(PurchaseReturnDatePreset preset) => state = state.copyWith(
        datePreset: preset,
        clearCustomRange: preset != PurchaseReturnDatePreset.custom,
      );
  void setCustomRange(DateTimeRange? range) => state = state.copyWith(
        datePreset: range == null
            ? PurchaseReturnDatePreset.all
            : PurchaseReturnDatePreset.custom,
        customRange: range,
        clearCustomRange: range == null,
      );
  void setSort(PurchaseReturnSortOption sortBy) =>
      state = state.copyWith(sortBy: sortBy);
  void resetFilters() => state = const PurchaseReturnsFilterState();
}

final purchaseReturnsFilterProvider =
    NotifierProvider<PurchaseReturnsFilterNotifier, PurchaseReturnsFilterState>(
  PurchaseReturnsFilterNotifier.new,
);

@immutable
class PurchaseReturnsKpi {
  const PurchaseReturnsKpi({
    required this.totalCount,
    required this.postedValue,
    required this.creditNotesValue,
    required this.draftCount,
  });

  final int totalCount;
  final double postedValue;
  final double creditNotesValue;
  final int draftCount;
}

class PurchaseReturnsNotifier extends Notifier<List<PurchaseReturn>> {
  int _nextSequence = 7;

  @override
  List<PurchaseReturn> build() => _buildSeedReturns();

  String _currentActorName() =>
      ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';

  int peekNextSequence() => _nextSequence;
  String peekNextCode() => PurchaseReturn.formatCode(_nextSequence);

  PurchaseReturn? byId(String id) {
    for (final ret in state) {
      if (ret.id == id) return ret;
    }
    return null;
  }

  /// Creates or updates a draft purchase return and records an audit event.
  PurchaseReturn saveDraft(PurchaseReturn draft) {
    final existing = draft.id.isNotEmpty ? byId(draft.id) : null;
    final actor = _currentActorName();

    if (existing != null) {
      final updated = draft.copyWith(
        status: PurchaseReturnStatus.draft,
      );
      state = [
        for (final r in state)
          if (r.id == updated.id) updated else r,
      ];
      ref.read(auditLogProvider.notifier).record(
            module: AuditModule.purchasing,
            action: AuditAction.updated,
            severity: AuditSeverity.info,
            entityType: 'purchase_return',
            entityId: updated.id,
            entityCode: updated.code,
            entityTitle:
                'مرتجع مورد ${updated.code} - ${updated.supplierNameSnapshot}',
            summaryAr: 'تحديث مسودة مرتجع المورد ${updated.code}',
          );
      return updated;
    }

    final seq = draft.sequenceNumber > 0 ? draft.sequenceNumber : _nextSequence++;
    if (seq >= _nextSequence) _nextSequence = seq + 1;
    final created = draft.copyWith(
      id: 'pr_${DateTime.now().microsecondsSinceEpoch}_$seq',
      sequenceNumber: seq,
      status: PurchaseReturnStatus.draft,
      createdBy: draft.createdBy.trim().isEmpty ? actor : draft.createdBy,
    );
    state = [created, ...state];

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.created,
          severity: AuditSeverity.info,
          entityType: 'purchase_return',
          entityId: created.id,
          entityCode: created.code,
          entityTitle:
              'مرتجع مورد ${created.code} - ${created.supplierNameSnapshot}',
          summaryAr: 'إنشاء مسودة مرتجع مورد ${created.code}',
        );
    return created;
  }

  /// Validates stock & returnable invoice limits, posts the purchase return,
  /// deducts inventory & AVCO, adjusts supplier payable balance, and links back
  /// to the source Purchase Invoice if referenced.
  ({String? error, PurchaseReturn? posted}) postReturn(PurchaseReturn draft) {
    final products = ref.read(productsProvider).products;
    final warehouses = ref.read(warehousesProvider);
    WatadWarehouse? targetWh;
    for (final w in warehouses) {
      if (w.id == draft.warehouseId) {
        targetWh = w;
        break;
      }
    }
    final allowNegative = targetWh?.allowNegativeStock ?? false;

    PurchaseInvoice? sourceInvoice;
    if (draft.linkedInvoiceId != null && draft.linkedInvoiceId!.isNotEmpty) {
      sourceInvoice =
          ref.read(purchaseInvoicesProvider.notifier).byId(draft.linkedInvoiceId!);
    }

    final validationError = PurchaseReturnEngine.validateBeforePost(
      doc: draft,
      products: products,
      warehouses: warehouses,
      sourceInvoice: sourceInvoice,
    );
    if (validationError != null) {
      return (error: validationError, posted: null);
    }

    final existing = draft.id.isNotEmpty ? byId(draft.id) : null;
    if (existing != null && existing.status == PurchaseReturnStatus.posted) {
      return (error: 'تم ترحيل هذا المرتجع للمخزون والحسابات بالفعل.', posted: null);
    }

    final actor = _currentActorName();
    final seq = existing != null
        ? existing.sequenceNumber
        : (draft.sequenceNumber > 0 ? draft.sequenceNumber : _nextSequence++);
    if (seq >= _nextSequence) _nextSequence = seq + 1;
    final finalId = existing?.id ?? 'pr_${DateTime.now().microsecondsSinceEpoch}_$seq';

    final posted = draft.copyWith(
      id: finalId,
      sequenceNumber: seq,
      status: PurchaseReturnStatus.posted,
      postedBy: actor,
      postedAt: DateTime.now(),
      createdBy: draft.createdBy.trim().isEmpty ? actor : draft.createdBy,
    );

    if (existing != null) {
      state = [
        for (final r in state)
          if (r.id == posted.id) posted else r,
      ];
    } else {
      state = [posted, ...state];
    }

    // 1. Deduct warehouse inventory & adjust AVCO
    final productsNotifier = ref.read(productsProvider.notifier);
    for (final line in posted.lines) {
      final outgoingPieces = line.totalBasePieces;
      if (outgoingPieces <= 0) continue;
      final lineCost = posted.linesSubtotal > 0
          ? line.lineNetTotal -
              (posted.headerDeductionAmount *
                  (line.lineNetTotal / posted.linesSubtotal))
          : line.lineNetTotal;
      productsNotifier.applyPurchaseReturnDeduction(
        productId: line.productId,
        warehouseId: posted.warehouseId,
        outgoingBasePieces: outgoingPieces,
        outgoingTotalNetCost: lineCost.clamp(0.0, double.infinity),
        allowNegativeStock: allowNegative,
      );
    }

    // 2. Reduce supplier payable balance (for deductFromBalance) & purchase KPIs
    final balanceReduction =
        posted.settlementMethod == PurchaseReturnSettlement.deductFromBalance
            ? posted.netTotal
            : 0.0;
    ref.read(partnersProvider.notifier).applyPurchaseReturnImpact(
          supplierId: posted.supplierId,
          balanceReduction: balanceReduction,
          returnAmountDelta: posted.netTotal,
        );

    // 3. Link return back to source Purchase Invoice lines
    if (posted.linkedInvoiceId != null && posted.linkedInvoiceId!.isNotEmpty) {
      final returnedByLine =
          <String, ({double returnedQty, double returnedBonusQty})>{};
      for (final line in posted.lines) {
        final invLineId = line.sourceInvoiceLineId;
        if (invLineId == null || invLineId.isEmpty) continue;
        final prev = returnedByLine[invLineId];
        returnedByLine[invLineId] = (
          returnedQty: (prev?.returnedQty ?? 0) + line.returnQty,
          returnedBonusQty:
              (prev?.returnedBonusQty ?? 0) + line.returnBonusQty,
        );
      }
      ref.read(purchaseInvoicesProvider.notifier).applyReturnReference(
            invoiceId: posted.linkedInvoiceId!,
            returnId: posted.id,
            returnCode: posted.code,
            returnedByInvoiceLineId: returnedByLine,
          );
    }

    final srcTag = posted.linkedInvoiceCode != null
        ? ' • مرتبط بالفاتورة ${posted.linkedInvoiceCode}'
        : '';
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.approved,
          severity: AuditSeverity.warning,
          entityType: 'purchase_return',
          entityId: posted.id,
          entityCode: posted.code,
          entityTitle:
              'مرتجع مورد ${posted.code} - ${posted.supplierNameSnapshot}',
          summaryAr:
              'اعتماد مرتجع مورد بقيمة ${posted.netTotal.toStringAsFixed(2)} ج.م (${posted.settlementMethod.labelAr})$srcTag',
        );

    return (error: null, posted: posted);
  }

  /// Cancels a return with a required reason and records a critical audit event.
  void cancelReturn(String returnId, String reason) {
    final target = byId(returnId);
    if (target == null || target.status == PurchaseReturnStatus.cancelled) {
      return;
    }
    final updated = target.copyWith(
      status: PurchaseReturnStatus.cancelled,
      cancellationReason: reason.trim(),
    );
    state = [
      for (final r in state)
        if (r.id == returnId) updated else r,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.cancelled,
          severity: AuditSeverity.critical,
          entityType: 'purchase_return',
          entityId: updated.id,
          entityCode: updated.code,
          entityTitle:
              'مرتجع مورد ${updated.code} - ${updated.supplierNameSnapshot}',
          summaryAr:
              'إلغاء مرتجع مورد ${updated.code}: ${reason.trim()}',
          note: reason.trim(),
        );
  }

  /// Deletes a draft return only.
  void deleteDraft(String returnId) {
    final target = byId(returnId);
    if (target == null || target.status != PurchaseReturnStatus.draft) return;
    state = [
      for (final r in state)
        if (r.id != returnId) r,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.deleted,
          severity: AuditSeverity.warning,
          entityType: 'purchase_return',
          entityId: target.id,
          entityCode: target.code,
          entityTitle:
              'مرتجع مورد ${target.code} - ${target.supplierNameSnapshot}',
          summaryAr: 'حذف مسودة مرتجع المورد ${target.code}',
        );
  }

  List<PurchaseReturn> _buildSeedReturns() {
    final suppliers =
        ref.read(partnersProvider).where((p) => p.isSupplier).toList();
    final warehouses = ref.read(warehousesProvider);
    final products = ref.read(productsProvider).products;
    final units = ref.read(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};
    final invoices = ref.read(purchaseInvoicesProvider);

    WatadPartner supAt(int i) => suppliers[i % suppliers.length];
    WatadWarehouse whAt(int i) => warehouses[i % warehouses.length];
    WatadProduct prodAt(int i) => products[i % products.length];

    PurchaseInvoice? postedInvAt(int i) {
      final posted = invoices
          .where((inv) => inv.status == PurchaseInvoiceStatus.posted)
          .toList();
      if (posted.isEmpty) return null;
      return posted[i % posted.length];
    }

    PurchaseReturnLine lineFromProd(
      String id,
      WatadProduct p, {
      required double qty,
      double bonus = 0,
      required PurchaseReturnReason reason,
      PurchaseInvoice? linkedInv,
    }) {
      final purUnit = p.units.firstWhere(
        (u) => u.isDefaultPurchase,
        orElse: () => p.baseUnit,
      );
      final uName = unitNames[purUnit.unitId] ?? 'وحدة';
      final factor = purUnit.conversionFactor;
      final label = factor > 1 ? '$uName × ${factor.toInt()}' : uName;
      final baseCost = p.lastNetCost > 0 ? p.lastNetCost : p.averageCost;
      final unitCost = (baseCost * factor) > 0 ? (baseCost * factor) : 100.0;
      return PurchaseReturnLine(
        lineId: id,
        sourceInvoiceId: linkedInv?.id,
        sourceInvoiceCode: linkedInv?.code,
        sourceInvoiceLineId:
            linkedInv != null && linkedInv.lines.isNotEmpty
                ? linkedInv.lines.first.lineId
                : null,
        productId: p.id,
        productCode: p.itemCode,
        productName: p.nameAr,
        primaryBarcode: purUnit.barcodes.isNotEmpty
            ? purUnit.barcodes.first.barcode
            : null,
        unitId: purUnit.unitId,
        unitName: label,
        conversionFactor: factor,
        maxReturnableQtySnapshot: linkedInv != null && linkedInv.lines.isNotEmpty
            ? linkedInv.lines.first.receivedQty
            : null,
        returnQty: qty,
        returnBonusQty: bonus,
        unitNetCost: unitCost,
        reason: reason,
      );
    }

    final now = DateTime.now();
    final s1 = supAt(0);
    final s2 = supAt(1);
    final s3 = supAt(2);
    final s4 = supAt(3);
    final wh1 = whAt(0);
    final wh2 = whAt(1);
    final inv1 = postedInvAt(0);
    final inv2 = postedInvAt(1);
    final inv3 = postedInvAt(2);

    return [
      PurchaseReturn(
        id: 'pr_seed_1',
        sequenceNumber: 1,
        status: PurchaseReturnStatus.posted,
        supplierId: inv1?.supplierId ?? s1.id,
        supplierCodeSnapshot: inv1?.supplierCodeSnapshot ?? s1.code,
        supplierNameSnapshot: inv1?.supplierNameSnapshot ?? s1.nameAr,
        warehouseId: inv1?.warehouseId ?? wh1.id,
        warehouseNameSnapshot: inv1?.warehouseNameSnapshot ?? wh1.name,
        linkedInvoiceId: inv1?.id,
        linkedInvoiceCode: inv1?.code,
        supplierCreditNoteNumber: 'CN-1041',
        returnDate: now.subtract(const Duration(days: 1, hours: 3)),
        settlementMethod: PurchaseReturnSettlement.deductFromBalance,
        defaultReason: PurchaseReturnReason.damaged,
        createdBy: 'طارق إبراهيم',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 1, hours: 2)),
        notes: 'عبوات متضررة أثناء التفريغ في الرصيف',
        lines: [
          lineFromProd(
            'prl_1_1',
            prodAt(0),
            qty: 3,
            reason: PurchaseReturnReason.damaged,
            linkedInv: inv1,
          ),
        ],
      ),
      PurchaseReturn(
        id: 'pr_seed_2',
        sequenceNumber: 2,
        status: PurchaseReturnStatus.posted,
        supplierId: inv2?.supplierId ?? s2.id,
        supplierCodeSnapshot: inv2?.supplierCodeSnapshot ?? s2.code,
        supplierNameSnapshot: inv2?.supplierNameSnapshot ?? s2.nameAr,
        warehouseId: inv2?.warehouseId ?? wh1.id,
        warehouseNameSnapshot: inv2?.warehouseNameSnapshot ?? wh1.name,
        linkedInvoiceId: inv2?.id,
        linkedInvoiceCode: inv2?.code,
        supplierCreditNoteNumber: 'CN-2088',
        returnDate: now.subtract(const Duration(days: 3)),
        settlementMethod: PurchaseReturnSettlement.deductFromBalance,
        defaultReason: PurchaseReturnReason.nearExpiry,
        createdBy: 'أحمد محمود',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 3)),
        lines: [
          lineFromProd(
            'prl_2_1',
            prodAt(1),
            qty: 2,
            reason: PurchaseReturnReason.nearExpiry,
            linkedInv: inv2,
          ),
        ],
      ),
      PurchaseReturn(
        id: 'pr_seed_3',
        sequenceNumber: 3,
        status: PurchaseReturnStatus.posted,
        supplierId: s3.id,
        supplierCodeSnapshot: s3.code,
        supplierNameSnapshot: s3.nameAr,
        warehouseId: wh2.id,
        warehouseNameSnapshot: wh2.name,
        returnDate: now.subtract(const Duration(days: 5)),
        settlementMethod: PurchaseReturnSettlement.cashRefund,
        defaultReason: PurchaseReturnReason.slowMoving,
        createdBy: 'منى حسن',
        postedBy: 'منى حسن',
        postedAt: now.subtract(const Duration(days: 5)),
        notes: 'ارتجاع فائض كمية موسمية وتحصيل القيمة نقداً',
        lines: [
          lineFromProd(
            'prl_3_1',
            prodAt(2),
            qty: 5,
            reason: PurchaseReturnReason.slowMoving,
          ),
        ],
      ),
      PurchaseReturn(
        id: 'pr_seed_4',
        sequenceNumber: 4,
        status: PurchaseReturnStatus.draft,
        supplierId: inv3?.supplierId ?? s1.id,
        supplierCodeSnapshot: inv3?.supplierCodeSnapshot ?? s1.code,
        supplierNameSnapshot: inv3?.supplierNameSnapshot ?? s1.nameAr,
        warehouseId: inv3?.warehouseId ?? wh1.id,
        warehouseNameSnapshot: inv3?.warehouseNameSnapshot ?? wh1.name,
        linkedInvoiceId: inv3?.id,
        linkedInvoiceCode: inv3?.code,
        returnDate: now.subtract(const Duration(hours: 6)),
        settlementMethod: PurchaseReturnSettlement.deductFromBalance,
        defaultReason: PurchaseReturnReason.wrongItem,
        createdBy: 'طارق إبراهيم',
        notes: 'في انتظار موافقة مندوب المورد على الاستلام',
        lines: [
          lineFromProd(
            'prl_4_1',
            prodAt(3),
            qty: 2,
            reason: PurchaseReturnReason.wrongItem,
            linkedInv: inv3,
          ),
        ],
      ),
      PurchaseReturn(
        id: 'pr_seed_5',
        sequenceNumber: 5,
        status: PurchaseReturnStatus.posted,
        supplierId: s4.id,
        supplierCodeSnapshot: s4.code,
        supplierNameSnapshot: s4.nameAr,
        warehouseId: wh1.id,
        warehouseNameSnapshot: wh1.name,
        supplierCreditNoteNumber: 'CN-4092',
        returnDate: now.subtract(const Duration(days: 10)),
        settlementMethod: PurchaseReturnSettlement.deductFromBalance,
        defaultReason: PurchaseReturnReason.priceDispute,
        headerDeductionType: HeaderDiscountType.fixed,
        headerDeductionValue: 50.0,
        createdBy: 'طارق إبراهيم',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 10)),
        lines: [
          lineFromProd(
            'prl_5_1',
            prodAt(4),
            qty: 4,
            reason: PurchaseReturnReason.priceDispute,
          ),
        ],
      ),
      PurchaseReturn(
        id: 'pr_seed_6',
        sequenceNumber: 6,
        status: PurchaseReturnStatus.cancelled,
        supplierId: s2.id,
        supplierCodeSnapshot: s2.code,
        supplierNameSnapshot: s2.nameAr,
        warehouseId: wh2.id,
        warehouseNameSnapshot: wh2.name,
        returnDate: now.subtract(const Duration(days: 14)),
        settlementMethod: PurchaseReturnSettlement.deductFromBalance,
        defaultReason: PurchaseReturnReason.other,
        createdBy: 'أحمد محمود',
        cancellationReason: 'تم استبدال الكمية مباشرة من المندوب بدون إشعار دائن',
        lines: [
          lineFromProd(
            'prl_6_1',
            prodAt(5),
            qty: 1,
            reason: PurchaseReturnReason.other,
          ),
        ],
      ),
    ];
  }
}

final purchaseReturnsProvider =
    NotifierProvider<PurchaseReturnsNotifier, List<PurchaseReturn>>(
  PurchaseReturnsNotifier.new,
);

final filteredPurchaseReturnsProvider = Provider<List<PurchaseReturn>>((ref) {
  final all = ref.watch(purchaseReturnsProvider);
  final f = ref.watch(purchaseReturnsFilterProvider);

  final now = DateTime.now();
  final todayStart = DateTime(now.year, now.month, now.day);

  final filtered = all.where((ret) {
    switch (f.tab) {
      case PurchaseReturnFilterTab.all:
        break;
      case PurchaseReturnFilterTab.posted:
        if (ret.status != PurchaseReturnStatus.posted) return false;
      case PurchaseReturnFilterTab.draft:
        if (ret.status != PurchaseReturnStatus.draft) return false;
      case PurchaseReturnFilterTab.deductFromBalance:
        if (ret.status != PurchaseReturnStatus.posted ||
            ret.settlementMethod != PurchaseReturnSettlement.deductFromBalance) {
          return false;
        }
      case PurchaseReturnFilterTab.cashOrBankRefund:
        if (ret.status != PurchaseReturnStatus.posted ||
            ret.settlementMethod ==
                PurchaseReturnSettlement.deductFromBalance) {
          return false;
        }
      case PurchaseReturnFilterTab.cancelled:
        if (ret.status != PurchaseReturnStatus.cancelled) return false;
    }

    if (f.warehouseId != null && ret.warehouseId != f.warehouseId) {
      return false;
    }
    if (f.supplierId != null && ret.supplierId != f.supplierId) {
      return false;
    }
    if (f.reason != null && ret.defaultReason != f.reason) {
      return false;
    }

    final d = DateTime(
      ret.returnDate.year,
      ret.returnDate.month,
      ret.returnDate.day,
    );
    switch (f.datePreset) {
      case PurchaseReturnDatePreset.all:
        break;
      case PurchaseReturnDatePreset.today:
        if (d != todayStart) return false;
      case PurchaseReturnDatePreset.last7Days:
        final cutoff = todayStart.subtract(const Duration(days: 6));
        if (d.isBefore(cutoff)) return false;
      case PurchaseReturnDatePreset.thisMonth:
        if (d.year != now.year || d.month != now.month) return false;
      case PurchaseReturnDatePreset.custom:
        if (f.customRange != null) {
          final start = DateTime(
            f.customRange!.start.year,
            f.customRange!.start.month,
            f.customRange!.start.day,
          );
          final end = DateTime(
            f.customRange!.end.year,
            f.customRange!.end.month,
            f.customRange!.end.day,
          );
          if (d.isBefore(start) || d.isAfter(end)) return false;
        }
    }

    if (!PurchaseReturnSearchMatcher.matches(ret, f.searchQuery)) {
      return false;
    }
    return true;
  }).toList();

  switch (f.sortBy) {
    case PurchaseReturnSortOption.newest:
      filtered.sort((a, b) => b.returnDate.compareTo(a.returnDate));
    case PurchaseReturnSortOption.highestTotal:
      filtered.sort((a, b) => b.netTotal.compareTo(a.netTotal));
    case PurchaseReturnSortOption.supplierAz:
      filtered.sort(
        (a, b) => a.supplierNameSnapshot.compareTo(b.supplierNameSnapshot),
      );
  }
  return filtered;
});

final purchaseReturnsKpiProvider = Provider<PurchaseReturnsKpi>((ref) {
  final all = ref.watch(purchaseReturnsProvider);
  double postedValue = 0;
  double creditNotesValue = 0;
  int draftCount = 0;
  for (final r in all) {
    if (r.status == PurchaseReturnStatus.posted) {
      postedValue += r.netTotal;
      if (r.settlementMethod == PurchaseReturnSettlement.deductFromBalance) {
        creditNotesValue += r.netTotal;
      }
    } else if (r.status == PurchaseReturnStatus.draft) {
      draftCount++;
    }
  }
  return PurchaseReturnsKpi(
    totalCount: all.length,
    postedValue: postedValue,
    creditNotesValue: creditNotesValue,
    draftCount: draftCount,
  );
});
