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
import 'purchase_orders_provider.dart';

enum GoodsReceiptFilterTab {
  all('الكل'),
  awaitingInvoice('بانتظار الفاتورة'),
  partiallyInvoiced('مفوتر جزئياً'),
  invoiced('مفوتر بالكامل'),
  draft('مسودة'),
  autoFromInvoice('توريد تلقائي'),
  withRejections('بها تالف بالباب'),
  cancelled('ملغي');

  const GoodsReceiptFilterTab(this.labelAr);
  final String labelAr;
}

enum GoodsReceiptDatePreset {
  all('كل التواريخ'),
  today('اليوم'),
  last7Days('آخر 7 أيام'),
  thisMonth('هذا الشهر'),
  custom('نطاق مخصص');

  const GoodsReceiptDatePreset(this.labelAr);
  final String labelAr;
}

enum GoodsReceiptSortOption {
  newest('الأحدث أولاً'),
  highestUnits('الأعلى كمية'),
  highestProvisional('الأعلى قيمة تقديرية');

  const GoodsReceiptSortOption(this.labelAr);
  final String labelAr;
}

@immutable
class GoodsReceiptsFilterState {
  const GoodsReceiptsFilterState({
    this.tab = GoodsReceiptFilterTab.all,
    this.datePreset = GoodsReceiptDatePreset.all,
    this.customDateRange,
    this.supplierIdFilter,
    this.warehouseIdFilter,
    this.searchQuery = '',
    this.sortOption = GoodsReceiptSortOption.newest,
  });

  final GoodsReceiptFilterTab tab;
  final GoodsReceiptDatePreset datePreset;
  final DateTimeRange? customDateRange;
  final String? supplierIdFilter;
  final String? warehouseIdFilter;
  final String searchQuery;
  final GoodsReceiptSortOption sortOption;

  bool get hasActiveFilters =>
      tab != GoodsReceiptFilterTab.all ||
      datePreset != GoodsReceiptDatePreset.all ||
      supplierIdFilter != null ||
      warehouseIdFilter != null ||
      searchQuery.trim().isNotEmpty;

  GoodsReceiptsFilterState copyWith({
    GoodsReceiptFilterTab? tab,
    GoodsReceiptDatePreset? datePreset,
    DateTimeRange? customDateRange,
    bool clearCustomDateRange = false,
    String? supplierIdFilter,
    bool clearSupplier = false,
    String? warehouseIdFilter,
    bool clearWarehouse = false,
    String? searchQuery,
    GoodsReceiptSortOption? sortOption,
  }) {
    return GoodsReceiptsFilterState(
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
class GoodsReceiptsKpis {
  const GoodsReceiptsKpis({
    required this.awaitingInvoiceCount,
    required this.awaitingInvoiceProvisionalValue,
    required this.invoicedOrPartialCount,
    required this.avgInvoicingProgress,
    required this.rejectedItemsGrnCount,
    required this.draftsCount,
    required this.autoGrnCount,
  });

  final int awaitingInvoiceCount;
  final double awaitingInvoiceProvisionalValue;
  final int invoicedOrPartialCount;
  final double avgInvoicingProgress;
  final int rejectedItemsGrnCount;
  final int draftsCount;
  final int autoGrnCount;
}

class PurchasingControlSettingsNotifier
    extends Notifier<PurchasingControlSettings> {
  @override
  PurchasingControlSettings build() => const PurchasingControlSettings();

  void setReceivingPolicy(ReceivingPolicy policy) {
    state = state.copyWith(receivingPolicy: policy);
  }

  void toggleBlindReceivingMode() {
    state = state.copyWith(blindReceivingMode: !state.blindReceivingMode);
  }

  void setBlindReceivingMode(bool value) {
    state = state.copyWith(blindReceivingMode: value);
  }

  void setPriceTolerancePercent(double pct) {
    state = state.copyWith(
      priceVarianceTolerancePercent: pct.clamp(0.0, 100.0),
    );
  }
}

final purchasingControlSettingsProvider = NotifierProvider<
    PurchasingControlSettingsNotifier, PurchasingControlSettings>(
  PurchasingControlSettingsNotifier.new,
);

class GoodsReceiptsFilterNotifier extends Notifier<GoodsReceiptsFilterState> {
  @override
  GoodsReceiptsFilterState build() => const GoodsReceiptsFilterState();

  void setTab(GoodsReceiptFilterTab tab) => state = state.copyWith(tab: tab);

  void setDatePreset(GoodsReceiptDatePreset preset) {
    state = state.copyWith(
      datePreset: preset,
      clearCustomDateRange: preset != GoodsReceiptDatePreset.custom,
    );
  }

  void setCustomDateRange(DateTimeRange range) {
    state = state.copyWith(
      datePreset: GoodsReceiptDatePreset.custom,
      customDateRange: range,
    );
  }

  void setSupplierFilter(String? id) {
    state = state.copyWith(supplierIdFilter: id, clearSupplier: id == null);
  }

  void setWarehouseFilter(String? id) {
    state = state.copyWith(warehouseIdFilter: id, clearWarehouse: id == null);
  }

  void setSearchQuery(String q) => state = state.copyWith(searchQuery: q);

  void setSortOption(GoodsReceiptSortOption sort) =>
      state = state.copyWith(sortOption: sort);

  void resetAll() => state = const GoodsReceiptsFilterState();
}

class GoodsReceiptsNotifier extends Notifier<List<GoodsReceiptNote>> {
  int _nextSequence = 9;

  @override
  List<GoodsReceiptNote> build() => _buildSeedGrns();

  String _currentActorName() =>
      ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';

  String peekNextCode() => GoodsReceiptNote.formatCode(_nextSequence);

  GoodsReceiptNote? byId(String id) {
    for (final grn in state) {
      if (grn.id == id) return grn;
    }
    return null;
  }

  GoodsReceiptNote saveDraft(GoodsReceiptNote draft) {
    final existing = draft.id.isNotEmpty ? byId(draft.id) : null;
    final actor = _currentActorName();

    if (existing != null) {
      final updated = draft.copyWith(status: GoodsReceiptStatus.draft);
      state = [
        for (final g in state)
          if (g.id == updated.id) updated else g,
      ];
      ref.read(auditLogProvider.notifier).record(
            module: AuditModule.inventory,
            action: AuditAction.updated,
            severity: AuditSeverity.info,
            entityType: 'goods_receipt',
            entityId: updated.id,
            entityCode: updated.code,
            entityTitle:
                'سند توريد ${updated.code} - ${updated.supplierNameSnapshot}',
            summaryAr: 'تحديث مسودة سند التوريد المخزني ${updated.code}',
          );
      return updated;
    }

    final seq = _nextSequence++;
    final created = draft.copyWith(
      id: draft.id.isEmpty ? 'grn_$seq' : draft.id,
      sequenceNumber: seq,
      origin: GoodsReceiptOrigin.manualGrn,
      status: GoodsReceiptStatus.draft,
      createdBy: actor,
    );
    state = [created, ...state];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.created,
          severity: AuditSeverity.info,
          entityType: 'goods_receipt',
          entityId: created.id,
          entityCode: created.code,
          entityTitle:
              'سند توريد ${created.code} - ${created.supplierNameSnapshot}',
          summaryAr:
              'إنشاء مسودة سند توريد مخزني للمورد ${created.supplierNameSnapshot}',
        );
    return created;
  }

  /// Posts a manual Goods Receipt Note:
  /// 1. Increments warehouse stock in [ProductsNotifier] by accepted pieces
  ///    (paid + bonus, EXCLUDING rejectedQty) and updates provisional AVCO.
  /// 2. Syncs linked Purchase Orders in [PurchaseOrdersNotifier].
  /// 3. Does NOT change supplier financial balance (waits for Purchase Invoice).
  /// 4. Records an append-only event in [AuditLogNotifier].
  GoodsReceiptNote postGrn(GoodsReceiptNote grn) {
    final existing = grn.id.isNotEmpty ? byId(grn.id) : null;
    final actor = _currentActorName();
    final now = DateTime.now();
    final seq = existing != null ? existing.sequenceNumber : _nextSequence++;

    final posted = grn.copyWith(
      id: grn.id.isEmpty ? 'grn_$seq' : grn.id,
      sequenceNumber: seq,
      origin: GoodsReceiptOrigin.manualGrn,
      status: GoodsReceiptStatus.posted,
      postedBy: actor,
      postedAt: now,
      createdBy: existing?.createdBy ?? actor,
    );

    if (existing != null) {
      state = [
        for (final g in state)
          if (g.id == posted.id) posted else g,
      ];
    } else {
      state = [posted, ...state];
    }

    // 1. Update warehouse stock & provisional AVCO (accepted only; never rejected)
    final productsNotifier = ref.read(productsProvider.notifier);
    for (final line in posted.lines) {
      if (line.totalAcceptedBasePieces <= 0) continue;
      productsNotifier.applyPurchaseReceipt(
        productId: line.productId,
        warehouseId: posted.warehouseId,
        incomingBasePieces: line.totalAcceptedBasePieces,
        incomingTotalNetCost: line.provisionalLineTotal,
      );
    }

    // 2. Sync linked Purchase Orders
    ref.read(purchaseOrdersProvider.notifier).applyGrnReceipt(posted);

    // 3. Audit log
    final rejectedNote = posted.hasRejectedItems
        ? ' • مرفوض بالباب: ${posted.totalRejectedUnits.toStringAsFixed(0)} وحدة'
        : '';
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.approved,
          severity: posted.hasRejectedItems
              ? AuditSeverity.warning
              : AuditSeverity.info,
          entityType: 'goods_receipt',
          entityId: posted.id,
          entityCode: posted.code,
          entityTitle:
              'سند توريد ${posted.code} - ${posted.supplierNameSnapshot}',
          summaryAr:
              'اعتماد سند توريد مخزني (${posted.warehouseNameSnapshot}) • مقبول: ${posted.totalAcceptedUnits.toStringAsFixed(0)} وحدة$rejectedNote',
        );

    return posted;
  }

  /// Automatically registers an `autoFromInvoice` GRN entry when a Purchase
  /// Invoice posts directly without a pre-existing manual GRN.
  GoodsReceiptNote registerAutoGrnFromInvoice(PurchaseInvoice postedInvoice) {
    final grnCode = postedInvoice.autoGrnCode;
    final seqMatch = grnCode != null
        ? int.tryParse(grnCode.replaceFirst('GRN', ''))
        : null;
    final seq = seqMatch ?? _nextSequence++;
    if (seq >= _nextSequence) _nextSequence = seq + 1;

    final lines = [
      for (final l in postedInvoice.lines)
        GoodsReceiptLine(
          lineId: 'grnl_auto_${postedInvoice.sequenceNumber}_${l.lineId}',
          productId: l.productId,
          productCode: l.productCode,
          productName: l.productName,
          primaryBarcode: l.primaryBarcode,
          unitId: l.unitId,
          unitName: l.unitName,
          conversionFactor: l.conversionFactor,
          receivedQty: l.receivedQty,
          bonusQty: l.bonusQty,
          invoicedQty: l.receivedQty,
          invoicedBonusQty: l.bonusQty,
          provisionalUnitCost: l.unitNetCost,
          expiryDate: l.expiryDate,
          batchNumber: l.batchNumber,
          lineNote: l.lineNote,
          sourcePurchaseOrderId: l.sourcePurchaseOrderId,
          sourcePurchaseOrderCode: l.sourcePurchaseOrderCode,
          sourcePurchaseOrderLineId: l.sourcePurchaseOrderLineId,
        ),
    ];

    final autoGrn = GoodsReceiptNote(
      id: 'grn_auto_${postedInvoice.id}',
      sequenceNumber: seq,
      origin: GoodsReceiptOrigin.autoFromInvoice,
      status: GoodsReceiptStatus.invoiced,
      supplierId: postedInvoice.supplierId,
      supplierCodeSnapshot: postedInvoice.supplierCodeSnapshot,
      supplierNameSnapshot: postedInvoice.supplierNameSnapshot,
      warehouseId: postedInvoice.warehouseId,
      warehouseNameSnapshot: postedInvoice.warehouseNameSnapshot,
      receiptDate: postedInvoice.invoiceDate,
      deliveryNoteNumber: postedInvoice.supplierInvoiceNumber,
      linkedPurchaseOrderIds: postedInvoice.linkedPurchaseOrderIds,
      linkedPurchaseOrderCodes: postedInvoice.linkedPurchaseOrderCodes,
      linkedInvoiceIds: [postedInvoice.id],
      linkedInvoiceCodes: [postedInvoice.code],
      notes: 'توريد مخزني تلقائي من فاتورة الشراء ${postedInvoice.code}',
      lines: lines,
      createdBy: postedInvoice.postedBy ?? postedInvoice.createdBy,
      postedBy: postedInvoice.postedBy ?? postedInvoice.createdBy,
      postedAt: postedInvoice.postedAt ?? DateTime.now(),
    );

    state = [autoGrn, ...state];
    return autoGrn;
  }

  /// Updates billed quantities and status on GRNs when a Purchase Invoice bills
  /// against them.
  void applyInvoiceBilling({
    required String invoiceId,
    required String invoiceCode,
    required Map<String, ({double billedQty, double billedBonus})>
        grnLineBilling,
  }) {
    if (grnLineBilling.isEmpty) return;
    final updatedList = <GoodsReceiptNote>[];

    for (final grn in state) {
      var touched = false;
      final nextLines = [
        for (final line in grn.lines)
          () {
            final bill = grnLineBilling[line.lineId];
            if (bill == null) return line;
            touched = true;
            return line.copyWith(
              invoicedQty: (line.invoicedQty + bill.billedQty)
                  .clamp(0.0, line.receivedQty),
              invoicedBonusQty: (line.invoicedBonusQty + bill.billedBonus)
                  .clamp(0.0, line.bonusQty),
            );
          }(),
      ];

      if (!touched) {
        updatedList.add(grn);
        continue;
      }

      final allDone = nextLines.every((l) => l.isFullyInvoiced);
      final nextStatus = allDone
          ? GoodsReceiptStatus.invoiced
          : GoodsReceiptStatus.partiallyInvoiced;
      final invIds = grn.linkedInvoiceIds.contains(invoiceId)
          ? grn.linkedInvoiceIds
          : [...grn.linkedInvoiceIds, invoiceId];
      final invCodes = grn.linkedInvoiceCodes.contains(invoiceCode)
          ? grn.linkedInvoiceCodes
          : [...grn.linkedInvoiceCodes, invoiceCode];

      updatedList.add(
        grn.copyWith(
          lines: nextLines,
          status: nextStatus,
          linkedInvoiceIds: invIds,
          linkedInvoiceCodes: invCodes,
        ),
      );

      ref.read(auditLogProvider.notifier).record(
            module: AuditModule.inventory,
            action: AuditAction.statusChanged,
            severity: AuditSeverity.info,
            entityType: 'goods_receipt',
            entityId: grn.id,
            entityCode: grn.code,
            entityTitle:
                'سند توريد ${grn.code} - ${grn.supplierNameSnapshot}',
            summaryAr:
                'ربط سند التوريد بفاتورة الشراء $invoiceCode (${nextStatus.labelAr})',
          );
    }

    state = updatedList;
  }

  String? cancelGrn(String grnId, String reason) {
    final target = byId(grnId);
    if (target == null) return 'السند غير موجود.';
    if (target.status == GoodsReceiptStatus.invoiced ||
        target.status == GoodsReceiptStatus.partiallyInvoiced) {
      return 'لا يمكن إلغاء سند توريد تم ربطه بفاتورة شراء.';
    }
    if (target.status == GoodsReceiptStatus.cancelled) return null;

    final updated = target.copyWith(
      status: GoodsReceiptStatus.cancelled,
      cancellationReason: reason.trim(),
    );
    state = [
      for (final g in state)
        if (g.id == grnId) updated else g,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.cancelled,
          severity: AuditSeverity.critical,
          entityType: 'goods_receipt',
          entityId: updated.id,
          entityCode: updated.code,
          entityTitle:
              'سند توريد ${updated.code} - ${updated.supplierNameSnapshot}',
          summaryAr: 'إلغاء سند التوريد المخزني ${updated.code}',
          note: reason.trim(),
        );
    return null;
  }

  bool deleteDraft(String grnId) {
    final target = byId(grnId);
    if (target == null || target.status != GoodsReceiptStatus.draft) {
      return false;
    }
    state = state.where((g) => g.id != grnId).toList(growable: false);
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.deleted,
          severity: AuditSeverity.critical,
          entityType: 'goods_receipt',
          entityId: target.id,
          entityCode: target.code,
          entityTitle:
              'سند توريد ${target.code} - ${target.supplierNameSnapshot}',
          summaryAr: 'حذف مسودة سند التوريد ${target.code}',
        );
    return true;
  }

  List<GoodsReceiptNote> _buildSeedGrns() {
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

    GoodsReceiptLine lineFromProd(
      String id,
      WatadProduct p, {
      required double qty,
      double? orderedSnapshot,
      double bonus = 0,
      double rejected = 0,
      String? rejectionReason,
      double invoiced = 0,
      double invoicedBonus = 0,
      DateTime? expiryDate,
      String? batchNumber,
      PurchaseOrder? po,
    }) {
      final purUnit = p.units.firstWhere(
        (u) => u.isDefaultPurchase,
        orElse: () => p.baseUnit,
      );
      final uName = unitNames[purUnit.unitId] ?? 'وحدة';
      final factor = purUnit.conversionFactor;
      final label = factor > 1 ? '$uName × ${factor.toInt()}' : uName;
      final cost =
          (p.lastNetCost > 0 ? p.lastNetCost : p.averageCost) * factor;

      return GoodsReceiptLine(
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
        orderedQtySnapshot: orderedSnapshot,
        receivedQty: qty,
        bonusQty: bonus,
        rejectedQty: rejected,
        rejectionReason: rejectionReason,
        invoicedQty: invoiced,
        invoicedBonusQty: invoicedBonus,
        provisionalUnitCost: cost > 0 ? cost : 100,
        expiryDate: expiryDate,
        batchNumber: batchNumber,
        sourcePurchaseOrderId: po?.id,
        sourcePurchaseOrderCode: po?.code,
        sourcePurchaseOrderLineId:
            po != null && po.lines.isNotEmpty ? po.lines.first.lineId : null,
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
    final po3 = poBySeq(3);
    final po10 = poBySeq(10);

    final p1 = prodAt(0);
    final p2 = prodAt(1);
    final p3 = prodAt(2);
    final p4 = prodAt(3);
    final p5 = prodAt(4);
    final p6 = prodAt(5);

    return <GoodsReceiptNote>[
      // 1. Auto-GRN from PI000000001
      GoodsReceiptNote(
        id: 'grn_1',
        sequenceNumber: 1,
        origin: GoodsReceiptOrigin.autoFromInvoice,
        status: GoodsReceiptStatus.invoiced,
        supplierId: s1.id,
        supplierCodeSnapshot: s1.code,
        supplierNameSnapshot: s1.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        receiptDate: today.subtract(const Duration(days: 1)),
        deliveryNoteNumber: 'INV-88412',
        linkedPurchaseOrderIds: po10 != null ? [po10.id] : const [],
        linkedPurchaseOrderCodes: po10 != null ? [po10.code] : const [],
        linkedInvoiceIds: const ['pi_1'],
        linkedInvoiceCodes: const ['PI000000001'],
        notes: 'توريد تلقائي من فاتورة الشراء PI000000001',
        lines: [
          lineFromProd('grnl_1_1', p1, qty: 24, bonus: 2, invoiced: 24, invoicedBonus: 2, po: po10),
          lineFromProd('grnl_1_2', p2, qty: 18, invoiced: 18, expiryDate: today.add(const Duration(days: 45))),
        ],
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 1)),
      ),
      // 2. Auto-GRN from PI000000002
      GoodsReceiptNote(
        id: 'grn_2',
        sequenceNumber: 2,
        origin: GoodsReceiptOrigin.autoFromInvoice,
        status: GoodsReceiptStatus.invoiced,
        supplierId: s3.id,
        supplierCodeSnapshot: s3.code,
        supplierNameSnapshot: s3.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        receiptDate: today.subtract(const Duration(days: 2)),
        deliveryNoteNumber: 'SH-2026-441',
        linkedPurchaseOrderIds: po2 != null ? [po2.id] : const [],
        linkedPurchaseOrderCodes: po2 != null ? [po2.code] : const [],
        linkedInvoiceIds: const ['pi_2'],
        linkedInvoiceCodes: const ['PI000000002'],
        notes: 'توريد تلقائي من فاتورة الشراء PI000000002',
        lines: [
          lineFromProd('grnl_2_1', p3, qty: 30, bonus: 3, invoiced: 30, invoicedBonus: 3, po: po2),
          lineFromProd('grnl_2_2', p4, qty: 15, invoiced: 15),
        ],
        postedBy: 'كريم مصطفى',
        postedAt: now.subtract(const Duration(days: 2)),
      ),
      // 3. Auto-GRN from PI000000004
      GoodsReceiptNote(
        id: 'grn_4',
        sequenceNumber: 4,
        origin: GoodsReceiptOrigin.autoFromInvoice,
        status: GoodsReceiptStatus.invoiced,
        supplierId: s1.id,
        supplierCodeSnapshot: s1.code,
        supplierNameSnapshot: s1.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        receiptDate: today.subtract(const Duration(days: 7)),
        deliveryNoteNumber: 'JH-90211',
        linkedPurchaseOrderIds: po1 != null ? [po1.id] : const [],
        linkedPurchaseOrderCodes: po1 != null ? [po1.code] : const [],
        linkedInvoiceIds: const ['pi_4'],
        linkedInvoiceCodes: const ['PI000000004'],
        notes: 'توريد تلقائي من فاتورة الشراء PI000000004',
        lines: [
          lineFromProd('grnl_4_1', p1, qty: 40, bonus: 4, invoiced: 40, invoicedBonus: 4, po: po1),
        ],
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 7)),
      ),
      // 4. Manual GRN - Posted (Awaiting Invoice) with REJECTED items at door & expiry
      GoodsReceiptNote(
        id: 'grn_5',
        sequenceNumber: 5,
        origin: GoodsReceiptOrigin.manualGrn,
        status: GoodsReceiptStatus.posted,
        supplierId: s2.id,
        supplierCodeSnapshot: s2.code,
        supplierNameSnapshot: s2.nameAr,
        warehouseId: whCold.id,
        warehouseNameSnapshot: whCold.name,
        receiptDate: today,
        deliveryNoteNumber: 'DN-44901',
        driverOrVehicleNote: 'سيارة ثلاجة رقم 4821 - سائق محمود حسن',
        linkedPurchaseOrderIds: po3 != null ? [po3.id] : const [],
        linkedPurchaseOrderCodes: po3 != null ? [po3.code] : const [],
        notes: 'تم فحص الصلاحية بالباب ورفض 3 كراتين تالفة.',
        lines: [
          lineFromProd(
            'grnl_5_1',
            p2,
            orderedSnapshot: 35,
            qty: 32,
            bonus: 3,
            rejected: 3,
            rejectionReason: 'كراتين تالفة ورطوبة أثناء النقل',
            expiryDate: today.add(const Duration(days: 18)),
            batchNumber: 'B-2026-12A',
            po: po3,
          ),
        ],
        createdBy: 'مصطفى عادل',
        postedBy: 'مصطفى عادل',
        postedAt: now.subtract(const Duration(hours: 2)),
      ),
      // 5. Manual GRN - Posted (Awaiting Invoice)
      GoodsReceiptNote(
        id: 'grn_6',
        sequenceNumber: 6,
        origin: GoodsReceiptOrigin.manualGrn,
        status: GoodsReceiptStatus.posted,
        supplierId: s4.id,
        supplierCodeSnapshot: s4.code,
        supplierNameSnapshot: s4.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        receiptDate: today,
        deliveryNoteNumber: 'DLV-7802',
        driverOrVehicleNote: 'مندوب إسلام فوزي',
        notes: 'استلام فعلي بالمخزن الجاف بانتظار وصول أصل الفاتورة.',
        lines: [
          lineFromProd('grnl_6_1', p4, qty: 20, bonus: 2),
          lineFromProd('grnl_6_2', p5, qty: 14),
        ],
        createdBy: 'مصطفى عادل',
        postedBy: 'مصطفى عادل',
        postedAt: now.subtract(const Duration(hours: 4)),
      ),
      // 6. Manual GRN - Posted (Awaiting Invoice)
      GoodsReceiptNote(
        id: 'grn_7',
        sequenceNumber: 7,
        origin: GoodsReceiptOrigin.manualGrn,
        status: GoodsReceiptStatus.posted,
        supplierId: s1.id,
        supplierCodeSnapshot: s1.code,
        supplierNameSnapshot: s1.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        receiptDate: today.subtract(const Duration(days: 1)),
        deliveryNoteNumber: 'JH-DLV-309',
        lines: [
          lineFromProd(
            'grnl_7_1',
            p1,
            qty: 15,
            expiryDate: today.add(const Duration(days: 60)),
            batchNumber: 'JH-120',
          ),
        ],
        createdBy: 'طارق إبراهيم',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 1)),
      ),
      // 7. Manual GRN - Partially Invoiced
      GoodsReceiptNote(
        id: 'grn_3',
        sequenceNumber: 3,
        origin: GoodsReceiptOrigin.manualGrn,
        status: GoodsReceiptStatus.partiallyInvoiced,
        supplierId: s3.id,
        supplierCodeSnapshot: s3.code,
        supplierNameSnapshot: s3.nameAr,
        warehouseId: whMain.id,
        warehouseNameSnapshot: whMain.name,
        receiptDate: today.subtract(const Duration(days: 3)),
        deliveryNoteNumber: 'MR-9012',
        linkedInvoiceIds: const ['pi_6'],
        linkedInvoiceCodes: const ['PI000000006'],
        lines: [
          lineFromProd('grnl_3_1', p5, qty: 30, bonus: 2, invoiced: 20, invoicedBonus: 2),
          lineFromProd('grnl_3_2', p6, qty: 20, invoiced: 10),
        ],
        postedBy: 'كريم مصطفى',
        postedAt: now.subtract(const Duration(days: 3)),
      ),
      // 8. Manual GRN - Draft (in counting)
      GoodsReceiptNote(
        id: 'grn_8',
        sequenceNumber: 8,
        origin: GoodsReceiptOrigin.manualGrn,
        status: GoodsReceiptStatus.draft,
        supplierId: s2.id,
        supplierCodeSnapshot: s2.code,
        supplierNameSnapshot: s2.nameAr,
        warehouseId: whCold.id,
        warehouseNameSnapshot: whCold.name,
        receiptDate: today,
        deliveryNoteNumber: 'TMP-004',
        notes: 'جاري العد والفحص على رصيف الاستلام.',
        lines: [
          lineFromProd('grnl_8_1', p2, qty: 10),
        ],
      ),
    ];
  }
}

final goodsReceiptsProvider =
    NotifierProvider<GoodsReceiptsNotifier, List<GoodsReceiptNote>>(
  GoodsReceiptsNotifier.new,
);

final goodsReceiptsFilterProvider =
    NotifierProvider<GoodsReceiptsFilterNotifier, GoodsReceiptsFilterState>(
  GoodsReceiptsFilterNotifier.new,
);

final filteredGoodsReceiptsProvider = Provider<List<GoodsReceiptNote>>((ref) {
  final list = ref.watch(goodsReceiptsProvider);
  final filter = ref.watch(goodsReceiptsFilterProvider);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final weekStart = today.subtract(const Duration(days: 7));
  final monthStart = DateTime(now.year, now.month, 1);

  final filtered = list.where((grn) {
    switch (filter.tab) {
      case GoodsReceiptFilterTab.all:
        break;
      case GoodsReceiptFilterTab.awaitingInvoice:
        if (grn.status != GoodsReceiptStatus.posted) return false;
      case GoodsReceiptFilterTab.partiallyInvoiced:
        if (grn.status != GoodsReceiptStatus.partiallyInvoiced) return false;
      case GoodsReceiptFilterTab.invoiced:
        if (grn.status != GoodsReceiptStatus.invoiced) return false;
      case GoodsReceiptFilterTab.draft:
        if (grn.status != GoodsReceiptStatus.draft) return false;
      case GoodsReceiptFilterTab.autoFromInvoice:
        if (grn.origin != GoodsReceiptOrigin.autoFromInvoice) return false;
      case GoodsReceiptFilterTab.withRejections:
        if (!grn.hasRejectedItems) return false;
      case GoodsReceiptFilterTab.cancelled:
        if (grn.status != GoodsReceiptStatus.cancelled) return false;
    }

    if (filter.supplierIdFilter != null &&
        grn.supplierId != filter.supplierIdFilter) {
      return false;
    }
    if (filter.warehouseIdFilter != null &&
        grn.warehouseId != filter.warehouseIdFilter) {
      return false;
    }

    final day = DateTime(
      grn.receiptDate.year,
      grn.receiptDate.month,
      grn.receiptDate.day,
    );
    switch (filter.datePreset) {
      case GoodsReceiptDatePreset.all:
        break;
      case GoodsReceiptDatePreset.today:
        if (day != today) return false;
      case GoodsReceiptDatePreset.last7Days:
        if (day.isBefore(weekStart)) return false;
      case GoodsReceiptDatePreset.thisMonth:
        if (day.isBefore(monthStart)) return false;
      case GoodsReceiptDatePreset.custom:
        final r = filter.customDateRange;
        if (r != null) {
          final start = DateTime(r.start.year, r.start.month, r.start.day);
          final end = DateTime(r.end.year, r.end.month, r.end.day);
          if (day.isBefore(start) || day.isAfter(end)) return false;
        }
    }

    if (!GoodsReceiptSearchMatcher.matches(grn, filter.searchQuery)) {
      return false;
    }
    return true;
  }).toList();

  filtered.sort((a, b) {
    return switch (filter.sortOption) {
      GoodsReceiptSortOption.newest =>
        b.sequenceNumber.compareTo(a.sequenceNumber),
      GoodsReceiptSortOption.highestUnits =>
        b.totalAcceptedUnits.compareTo(a.totalAcceptedUnits),
      GoodsReceiptSortOption.highestProvisional =>
        b.provisionalNetTotal.compareTo(a.provisionalNetTotal),
    };
  });

  return List<GoodsReceiptNote>.unmodifiable(filtered);
});

final goodsReceiptsKpiProvider = Provider<GoodsReceiptsKpis>((ref) {
  final list = ref.watch(goodsReceiptsProvider);
  var awaitingCount = 0;
  var awaitingVal = 0.0;
  var invoicedOrPartial = 0;
  var progressSum = 0.0;
  var rejectedCount = 0;
  var draftsCount = 0;
  var autoCount = 0;

  for (final g in list) {
    if (g.origin == GoodsReceiptOrigin.autoFromInvoice) autoCount++;
    if (g.hasRejectedItems) rejectedCount++;
    if (g.status == GoodsReceiptStatus.draft) {
      draftsCount++;
    } else if (g.status == GoodsReceiptStatus.posted) {
      awaitingCount++;
      awaitingVal += g.provisionalNetTotal;
    } else if (g.status == GoodsReceiptStatus.partiallyInvoiced ||
        g.status == GoodsReceiptStatus.invoiced) {
      invoicedOrPartial++;
      progressSum += g.invoicingProgress;
    }
  }

  return GoodsReceiptsKpis(
    awaitingInvoiceCount: awaitingCount,
    awaitingInvoiceProvisionalValue: awaitingVal,
    invoicedOrPartialCount: invoicedOrPartial,
    avgInvoicingProgress:
        invoicedOrPartial == 0 ? 0.0 : progressSum / invoicedOrPartial,
    rejectedItemsGrnCount: rejectedCount,
    draftsCount: draftsCount,
    autoGrnCount: autoCount,
  );
});
