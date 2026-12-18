import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_controller.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../../purchasing/models/goods_receipt_models.dart';
import '../../purchasing/models/purchase_order_models.dart';
import '../../purchasing/providers/goods_receipts_provider.dart';
import '../../purchasing/providers/purchase_orders_provider.dart';
import '../engine/inventory_ops_engine.dart';
import '../models/inventory_alert_models.dart';
import '../models/inventory_ops_models.dart';
import 'inventory_ops_providers.dart';

/// Filter & lookahead settings for [AlertsCenterScreen].
@immutable
class AlertsCenterFilterState {
  const AlertsCenterFilterState({
    this.searchQuery = '',
    this.alertType,
    this.severity,
    this.warehouseId,
    this.supplierId,
    this.merchandiseFilter = const MerchandiseFilterSelection(),
    this.expiryWindowDays = 30,
  });

  final String searchQuery;
  final InventoryAlertType? alertType;
  final InventoryAlertSeverity? severity;
  final String? warehouseId;
  final String? supplierId;
  final MerchandiseFilterSelection merchandiseFilter;
  final int expiryWindowDays;

  bool get hasActiveFilters =>
      searchQuery.trim().isNotEmpty ||
      alertType != null ||
      severity != null ||
      warehouseId != null ||
      supplierId != null ||
      !merchandiseFilter.isEmpty ||
      expiryWindowDays != 30;

  AlertsCenterFilterState copyWith({
    String? searchQuery,
    InventoryAlertType? alertType,
    bool clearAlertType = false,
    InventoryAlertSeverity? severity,
    bool clearSeverity = false,
    String? warehouseId,
    bool clearWarehouse = false,
    String? supplierId,
    bool clearSupplier = false,
    MerchandiseFilterSelection? merchandiseFilter,
    int? expiryWindowDays,
  }) {
    return AlertsCenterFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      alertType: clearAlertType ? null : (alertType ?? this.alertType),
      severity: clearSeverity ? null : (severity ?? this.severity),
      warehouseId: clearWarehouse ? null : (warehouseId ?? this.warehouseId),
      supplierId: clearSupplier ? null : (supplierId ?? this.supplierId),
      merchandiseFilter: merchandiseFilter ?? this.merchandiseFilter,
      expiryWindowDays: expiryWindowDays ?? this.expiryWindowDays,
    );
  }
}

class AlertsCenterFilterNotifier extends Notifier<AlertsCenterFilterState> {
  @override
  AlertsCenterFilterState build() => const AlertsCenterFilterState();

  void setSearchQuery(String value) => state = state.copyWith(searchQuery: value);

  void toggleAlertType(InventoryAlertType? type) {
    if (type == null || state.alertType == type) {
      state = state.copyWith(clearAlertType: true);
    } else {
      state = state.copyWith(alertType: type);
    }
  }

  void setAlertType(InventoryAlertType? type) {
    if (type == null) {
      state = state.copyWith(clearAlertType: true);
    } else {
      state = state.copyWith(alertType: type);
    }
  }

  void setSeverity(InventoryAlertSeverity? severity) {
    if (severity == null) {
      state = state.copyWith(clearSeverity: true);
    } else {
      state = state.copyWith(severity: severity);
    }
  }

  void setWarehouse(String? warehouseId) {
    if (warehouseId == null) {
      state = state.copyWith(clearWarehouse: true);
    } else {
      state = state.copyWith(warehouseId: warehouseId);
    }
  }

  void setSupplier(String? supplierId) {
    if (supplierId == null) {
      state = state.copyWith(clearSupplier: true);
    } else {
      state = state.copyWith(supplierId: supplierId);
    }
  }

  void setMerchandiseFilter(MerchandiseFilterSelection sel) {
    state = state.copyWith(merchandiseFilter: sel);
  }

  void setExpiryWindowDays(int days) {
    final safe = days.clamp(1, 365);
    state = state.copyWith(expiryWindowDays: safe);
  }

  void resetFilters() => state = const AlertsCenterFilterState();
}

final alertsCenterFilterProvider =
    NotifierProvider<AlertsCenterFilterNotifier, AlertsCenterFilterState>(
  AlertsCenterFilterNotifier.new,
);

@immutable
class AlertsCenterKpis {
  const AlertsCenterKpis({
    this.outOfStockCount = 0,
    this.lowStockCount = 0,
    this.expiredCount = 0,
    this.expiringSoonCount = 0,
    this.offerEndingSoonCount = 0,
  });

  final int outOfStockCount;
  final int lowStockCount;
  final int expiredCount;
  final int expiringSoonCount;
  final int offerEndingSoonCount;

  int get totalCount =>
      outOfStockCount +
      lowStockCount +
      expiredCount +
      expiringSoonCount +
      offerEndingSoonCount;
}

WatadPartner? _matchSupplierByName(
  String? supplierName,
  List<WatadPartner> partners,
) {
  if (supplierName == null || supplierName.trim().isEmpty) return null;
  final normalized = supplierName.trim().toLowerCase();
  for (final p in partners) {
    if (p.role == PartnerRole.customer) continue;
    final pName = p.nameAr.trim().toLowerCase();
    if (pName == normalized) return p;
  }
  for (final p in partners) {
    if (p.role == PartnerRole.customer) continue;
    final pName = p.nameAr.trim().toLowerCase();
    if (pName.contains(normalized) || normalized.contains(pName)) return p;
  }
  return null;
}

String _fmtShortDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Aggregates ALL live operational alerts across Products (out/low stock),
/// Goods Receipt batches (expired / expiring within [expiryWindowDays]),
/// and Active Promotions (ending within 3 days).
final alertsCenterAllProvider = Provider<List<InventoryAlertItem>>((ref) {
  final filterState = ref.watch(alertsCenterFilterProvider);
  final products = ref.watch(productsProvider).products;
  final warehouses = ref.watch(warehousesProvider);
  final units = ref.watch(unitsProvider);
  final partners = ref.watch(partnersProvider);
  final grns = ref.watch(goodsReceiptsProvider);
  final activeOffers = ref.watch(activeProductOffersProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);

  final whById = {for (final w in warehouses) w.id: w};
  final unitNames = {for (final u in units) u.id: u.nameAr};
  final productById = {for (final p in products) p.id: p};
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final windowDays = filterState.expiryWindowDays.clamp(1, 365);

  final alerts = <InventoryAlertItem>[];

  // 1) Stock shortages (Out of Stock & Low Stock per warehouse)
  for (final product in products) {
    if (!product.isActive) continue;
    if (product.type == WatadProductType.service) continue;

    final base = product.baseUnit;
    final barcode = base.barcodes.isNotEmpty ? base.barcodes.first.barcode : '';
    final unitName = unitNames[base.unitId] ?? base.unitId;
    final path = resolver.resolvePath(product.categoryId).fullBreadcrumb;
    final supName = product.primarySupplierName;
    final matchedSup = _matchSupplierByName(supName, partners);
    final cost = product.lastNetCost > 0
        ? product.lastNetCost
        : product.averageCost;

    for (final ws in product.warehouseStocks) {
      final whName = whById[ws.warehouseId]?.name ?? ws.warehouseId;
      final threshold = math.max(ws.minStock, ws.criticalStock);
      final targetLevel =
          ws.maxStock > threshold ? ws.maxStock : (threshold > 0 ? threshold * 2 : 10.0);
      final baseReorder = ws.reorderQty > 0
          ? ws.reorderQty
          : math.max(1.0, targetLevel - math.max(0.0, ws.currentQty));

      if (ws.currentQty <= 0.0001) {
        alerts.add(
          InventoryAlertItem(
            id: 'alt_oos_${product.id}_${ws.warehouseId}',
            alertType: InventoryAlertType.outOfStock,
            severity: InventoryAlertSeverity.critical,
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            barcode: barcode,
            unitName: unitName,
            categoryId: product.categoryId,
            merchandisePath: path,
            warehouseId: ws.warehouseId,
            warehouseName: whName,
            currentStock: ws.currentQty,
            minOrReorderThreshold: threshold,
            suggestedReorderQty: baseReorder,
            lastCost: cost,
            averageCost: product.averageCost,
            supplierId: matchedSup?.id,
            supplierCode: matchedSup?.code,
            supplierName: matchedSup?.nameAr ?? supName,
            messageAr: 'الرصيد صفر في $whName — يُنصح بطلب ${WatadProduct.formatNumber(baseReorder, decimals: 0)} $unitName',
          ),
        );
      } else if (threshold > 0 && ws.currentQty <= threshold) {
        final isCrit = ws.criticalStock > 0 && ws.currentQty <= ws.criticalStock;
        alerts.add(
          InventoryAlertItem(
            id: 'alt_low_${product.id}_${ws.warehouseId}',
            alertType: InventoryAlertType.lowStock,
            severity: isCrit
                ? InventoryAlertSeverity.critical
                : InventoryAlertSeverity.warning,
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            barcode: barcode,
            unitName: unitName,
            categoryId: product.categoryId,
            merchandisePath: path,
            warehouseId: ws.warehouseId,
            warehouseName: whName,
            currentStock: ws.currentQty,
            minOrReorderThreshold: threshold,
            suggestedReorderQty: baseReorder,
            lastCost: cost,
            averageCost: product.averageCost,
            supplierId: matchedSup?.id,
            supplierCode: matchedSup?.code,
            supplierName: matchedSup?.nameAr ?? supName,
            messageAr:
                'الرصيد (${WatadProduct.formatNumber(ws.currentQty, decimals: 0)}) أقل من حد الأمان (${WatadProduct.formatNumber(threshold, decimals: 0)})',
          ),
        );
      }
    }
  }

  // 2) Batch Expiry Alerts from Posted / Invoiced GRNs (keeping latest distinct product+wh+batch)
  final seenBatches = <String>{};
  for (final grn in grns) {
    if (grn.status == GoodsReceiptStatus.draft ||
        grn.status == GoodsReceiptStatus.cancelled) {
      continue;
    }
    for (final line in grn.lines) {
      final exp = line.expiryDate;
      if (exp == null || line.totalAcceptedUnits <= 0) continue;
      final product = productById[line.productId];
      if (product == null || !product.isActive) continue;

      final liveStock = InventoryOpsEngine.liveWarehouseStock(
        product,
        grn.warehouseId,
      );
      if (liveStock <= 0.0001) continue;

      final batchKey =
          '${line.productId}_${grn.warehouseId}_${line.batchNumber ?? ''}_${_fmtShortDate(exp)}';
      if (!seenBatches.add(batchKey)) continue;

      final expDay = DateTime(exp.year, exp.month, exp.day);
      final diffDays = expDay.difference(today).inDays;
      final effectiveWindow = product.expiryAlertDays > 0
          ? math.max(windowDays, product.expiryAlertDays)
          : windowDays;

      if (diffDays > effectiveWindow) continue;

      final base = product.baseUnit;
      final barcode =
          line.primaryBarcode ??
          (base.barcodes.isNotEmpty ? base.barcodes.first.barcode : '');
      final unitName = unitNames[base.unitId] ?? line.unitName;
      final path = resolver.resolvePath(product.categoryId).fullBreadcrumb;
      final isExpired = diffDays < 0;

      alerts.add(
        InventoryAlertItem(
          id: 'alt_exp_${grn.id}_${line.lineId}',
          alertType: isExpired
              ? InventoryAlertType.batchExpired
              : InventoryAlertType.batchExpiringSoon,
          severity: isExpired || diffDays <= 7
              ? InventoryAlertSeverity.critical
              : InventoryAlertSeverity.warning,
          productId: product.id,
          productCode: product.itemCode,
          productName: product.nameAr,
          barcode: barcode,
          unitName: unitName,
          categoryId: product.categoryId,
          merchandisePath: path,
          warehouseId: grn.warehouseId,
          warehouseName: grn.warehouseNameSnapshot,
          currentStock: liveStock,
          minOrReorderThreshold: effectiveWindow.toDouble(),
          suggestedReorderQty: 0,
          lastCost: product.lastNetCost > 0
              ? product.lastNetCost
              : line.provisionalUnitCost,
          averageCost: product.averageCost,
          batchNumber: line.batchNumber,
          expiryDate: expDay,
          daysToExpiryOrEnd: diffDays,
          sourceDocCode: grn.code,
          supplierId: grn.supplierId,
          supplierCode: grn.supplierCodeSnapshot,
          supplierName: grn.supplierNameSnapshot,
          messageAr: isExpired
              ? 'منتهي الصلاحية منذ ${diffDays.abs()} يوم (${_fmtShortDate(expDay)})'
              : (diffDays == 0
                  ? 'ينتهي اليوم (${_fmtShortDate(expDay)})'
                  : 'ينتهي خلال $diffDays يوم (${_fmtShortDate(expDay)})'),
        ),
      );
    }
  }

  // 3) Active Promotion Offers Ending Soon (<= 3 days remaining)
  for (final offer in activeOffers.values) {
    final endDay = DateTime(
      offer.farthestActiveEndDate.year,
      offer.farthestActiveEndDate.month,
      offer.farthestActiveEndDate.day,
    );
    final diffDays = endDay.difference(today).inDays;
    if (diffDays > 3) continue;

    final product = productById[offer.productId];
    if (product == null || !product.isActive) continue;

    final base = product.baseUnit;
    final barcode = base.barcodes.isNotEmpty ? base.barcodes.first.barcode : '';
    final unitName = unitNames[base.unitId] ?? base.unitId;
    final path = resolver.resolvePath(product.categoryId).fullBreadcrumb;
    final supName = product.primarySupplierName;
    final matchedSup = _matchSupplierByName(supName, partners);
    final firstWhId = warehouses.isNotEmpty ? warehouses.first.id : 'wh_1';
    final firstWhName = warehouses.isNotEmpty ? warehouses.first.name : 'المخزن الرئيسي';

    alerts.add(
      InventoryAlertItem(
        id: 'alt_promo_${offer.productId}_${offer.campaignId}',
        alertType: InventoryAlertType.offerEndingSoon,
        severity: diffDays <= 1
            ? InventoryAlertSeverity.warning
            : InventoryAlertSeverity.info,
        productId: product.id,
        productCode: product.itemCode,
        productName: product.nameAr,
        barcode: barcode,
        unitName: unitName,
        categoryId: product.categoryId,
        merchandisePath: path,
        warehouseId: firstWhId,
        warehouseName: firstWhName,
        currentStock: product.totalStock,
        minOrReorderThreshold: 0,
        suggestedReorderQty: 0,
        lastCost: product.lastNetCost > 0
            ? product.lastNetCost
            : product.averageCost,
        averageCost: product.averageCost,
        expiryDate: endDay,
        daysToExpiryOrEnd: diffDays,
        sourceDocCode: offer.campaignCode,
        campaignName: offer.campaignName,
        supplierId: matchedSup?.id,
        supplierCode: matchedSup?.code,
        supplierName: matchedSup?.nameAr ?? supName,
        messageAr: diffDays <= 0
            ? 'عرض "${offer.campaignName}" ينتهي اليوم (${_fmtShortDate(endDay)})'
            : 'عرض "${offer.campaignName}" ينتهي خلال $diffDays يوم (${_fmtShortDate(endDay)})',
      ),
    );
  }

  // Sort: Critical first -> Warning -> Info, then earliest expiry/lowest stock
  alerts.sort((a, b) {
    final sevCmp = a.severity.index.compareTo(b.severity.index);
    if (sevCmp != 0) return sevCmp;
    final typeCmp = a.alertType.index.compareTo(b.alertType.index);
    if (typeCmp != 0) return typeCmp;
    return a.productCode.compareTo(b.productCode);
  });

  return alerts;
});

/// Aggregated KPI counts across ALL current operational alerts (unfiltered by alertType tab).
final alertsCenterKpisProvider = Provider<AlertsCenterKpis>((ref) {
  final all = ref.watch(alertsCenterAllProvider);
  var oos = 0;
  var low = 0;
  var exp = 0;
  var expSoon = 0;
  var offer = 0;
  for (final a in all) {
    switch (a.alertType) {
      case InventoryAlertType.outOfStock:
        oos++;
      case InventoryAlertType.lowStock:
        low++;
      case InventoryAlertType.batchExpired:
        exp++;
      case InventoryAlertType.batchExpiringSoon:
        expSoon++;
      case InventoryAlertType.offerEndingSoon:
        offer++;
    }
  }
  return AlertsCenterKpis(
    outOfStockCount: oos,
    lowStockCount: low,
    expiredCount: exp,
    expiringSoonCount: expSoon,
    offerEndingSoonCount: offer,
  );
});

/// Filtered operational alerts honoring search, type, severity, warehouse, supplier & merchandise hierarchy.
final alertsCenterFilteredProvider = Provider<List<InventoryAlertItem>>((ref) {
  final all = ref.watch(alertsCenterAllProvider);
  final filter = ref.watch(alertsCenterFilterProvider);
  final resolver = ref.watch(merchandiseHierarchyProvider);

  final q = filter.searchQuery.trim().toLowerCase();

  return all.where((item) {
    if (filter.alertType != null && item.alertType != filter.alertType) {
      return false;
    }
    if (filter.severity != null && item.severity != filter.severity) {
      return false;
    }
    if (filter.warehouseId != null && item.warehouseId != filter.warehouseId) {
      return false;
    }
    if (filter.supplierId != null && item.supplierId != filter.supplierId) {
      return false;
    }
    if (!filter.merchandiseFilter.isEmpty &&
        !resolver.matchesFilter(
          productCategoryId: item.categoryId,
          sectorId: filter.merchandiseFilter.sectorId,
          departmentId: filter.merchandiseFilter.departmentId,
          groupId: filter.merchandiseFilter.groupId,
        )) {
      return false;
    }
    if (q.isNotEmpty) {
      final hit = item.productName.toLowerCase().contains(q) ||
          item.productCode.toLowerCase().contains(q) ||
          item.barcode.toLowerCase().contains(q) ||
          item.supplierName.toLowerCase().contains(q) ||
          (item.batchNumber?.toLowerCase().contains(q) ?? false) ||
          (item.sourceDocCode?.toLowerCase().contains(q) ?? false) ||
          item.messageAr.toLowerCase().contains(q);
      if (!hit) return false;
    }
    return true;
  }).toList();
});

/// Pure workflow service executing 1-click PO Draft & Waste Draft creation from selected alerts.
class AlertsActionService {
  const AlertsActionService._();

  /// Groups [selectedAlerts] by (`supplierId`, `warehouseId`) and creates Draft Purchase Orders
  /// with `PurchaseOrderSource.autoShortages`, returning created POs.
  static List<PurchaseOrder> createDraftPurchaseOrdersFromAlerts(
    RefOrWidgetRef ref,
    List<InventoryAlertItem> selectedAlerts,
  ) {
    if (selectedAlerts.isEmpty) return const [];
    final products = ref.read(productsProvider).products;
    final partners = ref.read(partnersProvider);
    final warehouses = ref.read(warehousesProvider);
    final units = ref.read(unitsProvider);
    final poNotifier = ref.read(purchaseOrdersProvider.notifier);
    final actor = ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';

    final prodMap = {for (final p in products) p.id: p};
    final whMap = {for (final w in warehouses) w.id: w};
    final unitMap = {for (final u in units) u.id: u.nameAr};
    final supList = partners.where((p) => p.role != PartnerRole.customer).toList();
    final fallbackSup = supList.isNotEmpty ? supList.first : null;

    // Group by (resolvedSupplierId, warehouseId), deduplicating product within group
    final grouped = <String, List<InventoryAlertItem>>{};
    for (final alert in selectedAlerts) {
      final supId = (alert.supplierId != null && alert.supplierId!.isNotEmpty)
          ? alert.supplierId!
          : (fallbackSup?.id ?? '');
      final key = '$supId::${alert.warehouseId}';
      grouped.putIfAbsent(key, () => []).add(alert);
    }

    final created = <PurchaseOrder>[];
    var seqOffset = 0;
    final now = DateTime.now();

    for (final entry in grouped.entries) {
      final parts = entry.key.split('::');
      final supId = parts[0];
      final whId = parts[1];

      WatadPartner? sup;
      for (final p in supList) {
        if (p.id == supId) {
          sup = p;
          break;
        }
      }
      final wh = whMap[whId] ?? (warehouses.isNotEmpty ? warehouses.first : null);
      if (wh == null) continue;

      final lines = <PurchaseOrderLine>[];
      final seenProdIds = <String>{};
      for (final alert in entry.value) {
        if (!seenProdIds.add(alert.productId)) continue;
        final product = prodMap[alert.productId];
        if (product == null) continue;
        final base = product.baseUnit;
        final bc = base.barcodes.isNotEmpty ? base.barcodes.first.barcode : null;
        final qty = alert.suggestedReorderQty > 0
            ? alert.suggestedReorderQty
            : 10.0;
        final cost = product.lastNetCost > 0
            ? product.lastNetCost
            : (product.averageCost > 0 ? product.averageCost : alert.lastCost);

        lines.add(
          PurchaseOrderLine(
            lineId: 'pol_alt_${now.microsecondsSinceEpoch}_${seqOffset++}',
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            primaryBarcode: bc,
            unitId: base.unitId,
            unitName: unitMap[base.unitId] ?? alert.unitName,
            conversionFactor: base.conversionFactor,
            orderedQty: qty,
            unitCost: cost,
            lastNetCostSnapshot: product.lastNetCost,
            sellingPrice: base.salePrice,
            catalogSellingPriceSnapshot: base.salePrice,
            taxPercent: product.vatPercent,
            lineNote: 'توليد تلقائي من مركز التنبيهات (${alert.alertType.labelAr})',
          ),
        );
      }
      if (lines.isEmpty) continue;

      final po = PurchaseOrder(
        id: 'po_alt_${now.microsecondsSinceEpoch}_${seqOffset++}',
        sequenceNumber: poNotifier.generateNextSequenceNumber() + seqOffset,
        supplierId: sup?.id ?? supId,
        supplierCodeSnapshot: sup?.code ?? '',
        supplierNameSnapshot: sup?.nameAr ?? entry.value.first.supplierName,
        repNameSnapshot: sup?.primaryContact?.name ?? '',
        repPhoneSnapshot: sup?.primaryContact?.phone ?? sup?.phone ?? '',
        warehouseId: wh.id,
        warehouseNameSnapshot: wh.name,
        orderDate: now,
        expectedDeliveryDate: now.add(const Duration(days: 2)),
        status: PurchaseOrderStatus.draft,
        priority: entry.value.any((a) => a.severity == InventoryAlertSeverity.critical)
            ? PurchaseOrderPriority.urgent
            : PurchaseOrderPriority.normal,
        source: PurchaseOrderSource.autoShortages,
        notes: 'تم إنشاؤه تلقائياً من مركز تنبيهات الصلاحية والنواقص (${lines.length} صنف)',
        lines: lines,
        createdBy: actor,
      );
      final savedPo = poNotifier.createOrder(po);
      created.add(savedPo);
    }

    return created;
  }

  /// Creates draft Waste Adjustments grouped by `warehouseId` for expired/expiring stock alerts.
  static List<WasteAdjustment> createDraftWasteAdjustmentsFromAlerts(
    RefOrWidgetRef ref,
    List<InventoryAlertItem> selectedAlerts,
  ) {
    final eligible = selectedAlerts.where((a) => a.canWriteOffWaste).toList();
    if (eligible.isEmpty) return const [];

    final products = ref.read(productsProvider).products;
    final prodMap = {for (final p in products) p.id: p};
    final wasteNotifier = ref.read(wasteAdjustmentsProvider.notifier);
    final actor = ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';
    final now = DateTime.now();

    final byWh = <String, List<InventoryAlertItem>>{};
    for (final a in eligible) {
      byWh.putIfAbsent(a.warehouseId, () => []).add(a);
    }

    final created = <WasteAdjustment>[];
    for (final entry in byWh.entries) {
      final whId = entry.key;
      final whName = entry.value.first.warehouseName;
      final lines = <WasteAdjustmentLine>[];
      final seen = <String>{};

      for (final a in entry.value) {
        final dedupKey = '${a.productId}_${a.batchNumber ?? ''}';
        if (!seen.add(dedupKey)) continue;
        final product = prodMap[a.productId];
        final liveStock = product != null
            ? InventoryOpsEngine.liveWarehouseStock(product, whId)
            : a.currentStock;
        if (liveStock <= 0.0001) continue;

        lines.add(
          WasteAdjustmentLine(
            id: wasteNotifier.nextLineId(),
            productId: a.productId,
            productCode: a.productCode,
            productName: a.productName,
            barcode: a.barcode,
            unitName: a.unitName,
            availableStockAtEntry: liveStock,
            quantity: math.min(liveStock, a.currentStock > 0 ? a.currentStock : liveStock),
            unitCostSnapshot: product?.averageCost ?? a.averageCost,
            reason: a.isExpiryAlert ? WasteReason.expired : WasteReason.damaged,
            batchNumber: a.batchNumber,
            expiryDate: a.expiryDate,
            lineNotes: 'تحويل تلقائي من مركز التنبيهات (${a.messageAr})',
          ),
        );
      }
      if (lines.isEmpty) continue;

      final draft = wasteNotifier.saveDraft(
        WasteAdjustment(
          id: '',
          code: '',
          adjustmentDate: now,
          warehouseId: whId,
          warehouseName: whName,
          defaultReason: entry.value.any((a) => a.isExpiryAlert)
              ? WasteReason.expired
              : WasteReason.damaged,
          status: WasteAdjustmentStatus.draft,
          notes: 'مسودة هالك مُولّدة من مركز تنبيهات الصلاحية والنواقص (${lines.length} صنف)',
          lines: lines,
          createdBy: actor,
          createdAt: now,
          updatedAt: now,
        ),
      );
      created.add(draft);
    }
    return created;
  }
}

/// Helper abstraction allowing both `WidgetRef` and `Ref`/`ProviderContainer` (for tests)
/// to invoke [AlertsActionService] cleanly without duplicating logic.
abstract interface class RefOrWidgetRef {
  T read<T>(ProviderListenable<T> provider);
}

class WidgetRefAdapter implements RefOrWidgetRef {
  const WidgetRefAdapter(this._ref);
  final WidgetRef _ref;
  @override
  T read<T>(ProviderListenable<T> provider) => _ref.read(provider);
}

class ContainerRefAdapter implements RefOrWidgetRef {
  const ContainerRefAdapter(this._container);
  final ProviderContainer _container;
  @override
  T read<T>(ProviderListenable<T> provider) => _container.read(provider);
}
