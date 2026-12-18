import '../../master_data/models/master_data_models.dart';
import '../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../products/models/product_models.dart';
import '../models/stocktake_models.dart';
import 'inventory_ops_engine.dart';

/// Pure snapshotting, barcode scanning, and posting validation engine for
/// Physical Barcode Stocktaking Sessions (`STK...`).
abstract final class StocktakeEngine {
  static String _unitNameFor(WatadProduct p, Map<String, String> unitNames) =>
      unitNames[p.baseUnit.unitId] ?? 'قطعة';

  static String _primaryBarcodeFor(WatadProduct p) =>
      p.baseUnit.barcodes.isNotEmpty
          ? p.baseUnit.barcodes.first.barcode
          : (p.pluCode ?? '');

  /// Builds initial [StocktakeLine] snapshots from [products] for [warehouseId]
  /// and [scopeType].
  static List<StocktakeLine> buildLinesFromScope({
    required List<WatadProduct> products,
    required String warehouseId,
    required StocktakeScopeType scopeType,
    required MerchandiseHierarchyResolver resolver,
    required List<WatadUnit> units,
    required String Function() idGenerator,
    String? sectorId,
    String? departmentId,
    String? groupId,
  }) {
    if (scopeType == StocktakeScopeType.manualSelection) {
      return const [];
    }

    final unitNames = {for (final u in units) u.id: u.nameAr};
    final out = <StocktakeLine>[];

    for (final p in products) {
      if (!p.isActive || p.type == WatadProductType.service) continue;
      if (scopeType == StocktakeScopeType.merchandiseHierarchy &&
          !resolver.matchesFilter(
            productCategoryId: p.categoryId,
            sectorId: sectorId,
            departmentId: departmentId,
            groupId: groupId,
          )) {
        continue;
      }
      final path = resolver.resolvePath(p.categoryId);
      final sysQty = InventoryOpsEngine.liveWarehouseStock(p, warehouseId);
      out.add(
        StocktakeLine(
          id: idGenerator(),
          productId: p.id,
          productCode: p.itemCode,
          productName: p.nameAr,
          barcode: _primaryBarcodeFor(p),
          unitName: _unitNameFor(p, unitNames),
          merchandisePath:
              path.fullBreadcrumb.isEmpty ? 'غير مصنف' : path.fullBreadcrumb,
          systemQtySnapshot: sysQty,
          countedQty: 0.0,
          isCounted: false,
          unitCostSnapshot: p.averageCost,
        ),
      );
    }
    return out;
  }

  /// Applies a scanned or manually entered barcode/product to [lines] in either
  /// `cumulative` (`+qty`) or `overwrite` (`=qty`) mode, adding unexpected SKUs
  /// cleanly if not already in scope.
  static ({
    List<StocktakeLine> lines,
    int targetIndex,
    bool wasUnexpectedAdded,
  }) applyBarcodeScanToLines({
    required List<StocktakeLine> lines,
    required WatadProduct product,
    required double qty,
    required bool cumulative,
    required String warehouseId,
    required MerchandiseHierarchyResolver resolver,
    required List<WatadUnit> units,
    required String Function() idGenerator,
  }) {
    final unitNames = {for (final u in units) u.id: u.nameAr};
    final updated = List<StocktakeLine>.of(lines);
    final idx = updated.indexWhere((l) => l.productId == product.id);

    if (idx >= 0) {
      final existing = updated[idx];
      final nextQty =
          cumulative && existing.isCounted ? (existing.countedQty + qty) : qty;
      updated[idx] = existing.copyWith(
        countedQty: nextQty,
        isCounted: true,
      );
      return (lines: updated, targetIndex: idx, wasUnexpectedAdded: false);
    }

    final path = resolver.resolvePath(product.categoryId);
    final sysQty = InventoryOpsEngine.liveWarehouseStock(product, warehouseId);
    updated.insert(
      0,
      StocktakeLine(
        id: idGenerator(),
        productId: product.id,
        productCode: product.itemCode,
        productName: product.nameAr,
        barcode: _primaryBarcodeFor(product),
        unitName: _unitNameFor(product, unitNames),
        merchandisePath:
            path.fullBreadcrumb.isEmpty ? 'غير مصنف' : path.fullBreadcrumb,
        systemQtySnapshot: sysQty,
        countedQty: qty,
        isCounted: true,
        unitCostSnapshot: product.averageCost,
        lineNotes: 'صنف غير مدرج بنطاق الجرد المبدئي',
      ),
    );
    return (lines: updated, targetIndex: 0, wasUnexpectedAdded: true);
  }

  /// Marks all remaining uncounted rows as `isCounted: true, countedQty: 0.0`.
  static List<StocktakeLine> markUncountedAsZero(List<StocktakeLine> lines) {
    return [
      for (final l in lines)
        l.isCounted ? l : l.copyWith(isCounted: true, countedQty: 0.0),
    ];
  }

  /// Validates a [StocktakeSession] before delta-posting to inventory.
  static String? validateForPosting(StocktakeSession session) {
    if (session.lines.isEmpty) {
      return 'لا توجد أصناف داخل جلسة الجرد.';
    }
    if (session.countedLines == 0) {
      return 'يجب عدّ صنف واحد على الأقل قبل اعتماد وترحيل الجرد.';
    }
    for (final l in session.lines) {
      if (l.isCounted && l.countedQty < 0) {
        return 'الكمية المعدودة للصنف "${l.productName}" لا يمكن أن تكون سالبة.';
      }
    }
    return null;
  }
}
