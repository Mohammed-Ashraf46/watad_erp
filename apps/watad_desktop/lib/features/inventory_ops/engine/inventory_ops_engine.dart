import 'dart:math' as math;

import '../../master_data/models/master_data_models.dart';
import '../../products/models/product_models.dart';
import '../models/inventory_ops_models.dart';

/// Pure validation & replenishment engine for Inter-Warehouse Transfers and
/// Waste/Damage Adjustments.
abstract final class InventoryOpsEngine {
  static double liveWarehouseStock(WatadProduct product, String warehouseId) {
    var qty = 0.0;
    for (final ws in product.warehouseStocks) {
      if (ws.warehouseId == warehouseId) qty += ws.currentQty;
    }
    return qty;
  }

  static String _fmtNum(double v) => v % 1 == 0
      ? WatadProduct.formatNumber(v, decimals: 0)
      : WatadProduct.formatNumber(v, decimals: 2);

  /// Validates an inter-warehouse transfer before posting.
  static ({String? error, bool crossesNegativeStock})
      validateTransferForPosting({
    required WarehouseTransfer transfer,
    required List<WatadProduct> products,
    required List<WatadWarehouse> warehouses,
  }) {
    if (transfer.sourceWarehouseId == transfer.destinationWarehouseId) {
      return (
        error: 'لا يمكن التحويل لنفس المخزن.',
        crossesNegativeStock: false,
      );
    }
    if (transfer.lines.isEmpty) {
      return (
        error: 'يرجى إضافة صنف واحد على الأقل قبل الاعتماد والترحيل.',
        crossesNegativeStock: false,
      );
    }
    for (final l in transfer.lines) {
      if (l.quantity <= 0) {
        return (
          error: 'الكمية المحولة للصنف "${l.productName}" يجب أن تكون أكبر من صفر.',
          crossesNegativeStock: false,
        );
      }
    }

    WatadWarehouse? sourceWh;
    for (final w in warehouses) {
      if (w.id == transfer.sourceWarehouseId) {
        sourceWh = w;
        break;
      }
    }
    if (sourceWh == null) {
      return (
        error: 'المخزن المرسل غير موجود.',
        crossesNegativeStock: false,
      );
    }

    final prodById = {for (final p in products) p.id: p};
    final requestedByProd = <String, ({String name, double qty})>{};
    for (final l in transfer.lines) {
      final prev = requestedByProd[l.productId];
      requestedByProd[l.productId] = (
        name: l.productName,
        qty: (prev?.qty ?? 0.0) + l.quantity,
      );
    }

    final shortfalls = <String>[];
    var crossedNegative = false;
    for (final entry in requestedByProd.entries) {
      final p = prodById[entry.key];
      if (p == null || p.type == WatadProductType.service) continue;
      final live = liveWarehouseStock(p, transfer.sourceWarehouseId);
      if (live + 0.0001 < entry.value.qty) {
        crossedNegative = true;
        final shortage = entry.value.qty - live;
        shortfalls.add(
          '• ${entry.value.name}: المتاح ${_fmtNum(live)} والمطلوب ${_fmtNum(entry.value.qty)} (عجز ${_fmtNum(shortage)})',
        );
      }
    }

    if (shortfalls.isNotEmpty && !sourceWh.allowNegativeStock) {
      return (
        error:
            'رصيد المخزن المرسل (${sourceWh.name}) غير كافي ولا يسمح بالرصيد السالب:\n${shortfalls.join('\n')}',
        crossesNegativeStock: true,
      );
    }

    return (error: null, crossesNegativeStock: crossedNegative);
  }

  /// Validates a waste / shrinkage adjustment before posting.
  static ({String? error, bool crossesNegativeStock}) validateWasteForPosting({
    required WasteAdjustment adjustment,
    required List<WatadProduct> products,
    required List<WatadWarehouse> warehouses,
  }) {
    if (adjustment.lines.isEmpty) {
      return (
        error: 'يرجى إضافة صنف واحد على الأقل قبل الاعتماد والخصم.',
        crossesNegativeStock: false,
      );
    }
    for (final l in adjustment.lines) {
      if (l.quantity <= 0) {
        return (
          error: 'الكمية التالفة للصنف "${l.productName}" يجب أن تكون أكبر من صفر.',
          crossesNegativeStock: false,
        );
      }
    }

    WatadWarehouse? targetWh;
    for (final w in warehouses) {
      if (w.id == adjustment.warehouseId) {
        targetWh = w;
        break;
      }
    }
    if (targetWh == null) {
      return (
        error: 'المخزن المحدد غير موجود.',
        crossesNegativeStock: false,
      );
    }

    final prodById = {for (final p in products) p.id: p};
    final requestedByProd = <String, ({String name, double qty})>{};
    for (final l in adjustment.lines) {
      final prev = requestedByProd[l.productId];
      requestedByProd[l.productId] = (
        name: l.productName,
        qty: (prev?.qty ?? 0.0) + l.quantity,
      );
    }

    final shortfalls = <String>[];
    var crossedNegative = false;
    for (final entry in requestedByProd.entries) {
      final p = prodById[entry.key];
      if (p == null || p.type == WatadProductType.service) continue;
      final live = liveWarehouseStock(p, adjustment.warehouseId);
      if (live + 0.0001 < entry.value.qty) {
        crossedNegative = true;
        final shortage = entry.value.qty - live;
        shortfalls.add(
          '• ${entry.value.name}: المتاح ${_fmtNum(live)} والمطلوب ${_fmtNum(entry.value.qty)} (عجز ${_fmtNum(shortage)})',
        );
      }
    }

    if (shortfalls.isNotEmpty && !targetWh.allowNegativeStock) {
      return (
        error:
            'رصيد المخزن (${targetWh.name}) غير كافي للخصم ولا يسمح بالرصيد السالب:\n${shortfalls.join('\n')}',
        crossesNegativeStock: true,
      );
    }

    return (error: null, crossesNegativeStock: crossedNegative);
  }

  /// Pulls items where [destinationWarehouseId] stock is zero or at/below its
  /// `minStock` threshold while [sourceWarehouseId] holds positive stock.
  static List<({WatadProduct product, double sourceQty, double destQty, double suggestedQty})>
      findLowStockTransferCandidates({
    required List<WatadProduct> products,
    required String sourceWarehouseId,
    required String destinationWarehouseId,
  }) {
    if (sourceWarehouseId == destinationWarehouseId) return const [];
    final out = <({
      WatadProduct product,
      double sourceQty,
      double destQty,
      double suggestedQty,
    })>[];

    for (final p in products) {
      if (!p.isActive || p.type == WatadProductType.service) continue;
      final sourceQty = liveWarehouseStock(p, sourceWarehouseId);
      if (sourceQty <= 0.001) continue;

      ProductWarehouseStock? destStock;
      for (final ws in p.warehouseStocks) {
        if (ws.warehouseId == destinationWarehouseId) {
          destStock = ws;
          break;
        }
      }
      final destQty = destStock?.currentQty ?? 0.0;
      final minThreshold = destStock?.minStock ?? 0.0;
      final isLow = destQty <= 0.0 || (minThreshold > 0 && destQty <= minThreshold);
      if (!isLow) continue;

      final targetMax = destStock?.maxStock ?? 0.0;
      final desired = targetMax > destQty
          ? (targetMax - destQty)
          : (minThreshold > 0 ? math.max(1.0, (minThreshold * 2) - destQty) : math.min(sourceQty, 10.0));
      final suggested = math.min(sourceQty, math.max(1.0, desired.floorToDouble()));

      out.add((
        product: p,
        sourceQty: sourceQty,
        destQty: destQty,
        suggestedQty: suggested,
      ));
    }
    return out;
  }

  /// Parses `N*barcodeOrCode` rapid scanner multiplier syntax (e.g., `5*10001`).
  static ({double qty, String query}) parseRapidEntry(String raw) {
    final trimmed = raw.trim();
    final m = RegExp(r'^(\d+(?:\.\d+)?)\s*\*\s*(.+)$').firstMatch(trimmed);
    if (m != null) {
      final qty = double.tryParse(m.group(1)!) ?? 1.0;
      return (qty: math.max(0.01, qty), query: m.group(2)!.trim());
    }
    return (qty: 1.0, query: trimmed);
  }
}
