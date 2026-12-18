import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import '../../products/models/product_models.dart';
import '../models/purchase_order_models.dart';

/// Result of resolving a barcode or numeric item code against the catalog.
@immutable
class ProductQueryMatch {
  const ProductQueryMatch({
    required this.product,
    this.matchedUnit,
    this.matchedFlavorLabel,
    this.matchedBarcode,
  });

  final WatadProduct product;
  final ProductUnitConfig? matchedUnit;
  final String? matchedFlavorLabel;
  final String? matchedBarcode;
}

/// Exact O(1) barcode match entry stored inside [ProductFastIndex].
@immutable
class BarcodeMatch {
  const BarcodeMatch({
    required this.product,
    required this.unit,
    required this.barcode,
    this.flavorLabel,
  });

  final WatadProduct product;
  final ProductUnitConfig unit;
  final String barcode;
  final String? flavorLabel;
}

/// Lightweight O(1) hash-indexed product lookup engine built for 1,000,000+
/// SKU scalability without scanning lists on every keystroke.
class ProductFastIndex {
  ProductFastIndex.fromProducts(List<WatadProduct> products) {
    for (final product in products) {
      if (!product.isActive) continue;
      _activeProducts.add(product);

      final codeKey = product.itemCode.trim().toLowerCase();
      if (codeKey.isNotEmpty) {
        byNumericCode.putIfAbsent(codeKey, () => product);
      }

      for (final unit in product.units) {
        for (final entry in unit.barcodes) {
          final bKey = entry.barcode.trim().toLowerCase();
          if (bKey.isEmpty) continue;
          byBarcode.putIfAbsent(
            bKey,
            () => BarcodeMatch(
              product: product,
              unit: unit,
              barcode: entry.barcode,
              flavorLabel: entry.variantLabel,
            ),
          );
        }
      }
    }
  }

  final List<WatadProduct> _activeProducts = [];
  final Map<String, WatadProduct> byNumericCode = {};
  final Map<String, BarcodeMatch> byBarcode = {};

  /// O(1) lookup by exact barcode (primary, UOM, or multi-flavor alias).
  BarcodeMatch? lookupBarcode(String barcode) {
    final key = barcode.trim().toLowerCase();
    if (key.isEmpty) return null;
    return byBarcode[key];
  }

  /// O(1) lookup by exact numeric product code.
  WatadProduct? lookupCode(String code) {
    final key = code.trim().toLowerCase();
    if (key.isEmpty) return null;
    return byNumericCode[key];
  }

  /// O(1) exact match: checks barcode index first, then numeric code index.
  ProductQueryMatch? lookupExact(String input) {
    final q = input.trim();
    if (q.isEmpty) return null;

    final bMatch = lookupBarcode(q);
    if (bMatch != null) {
      return ProductQueryMatch(
        product: bMatch.product,
        matchedUnit: bMatch.unit,
        matchedFlavorLabel: bMatch.flavorLabel,
        matchedBarcode: bMatch.barcode,
      );
    }

    final cMatch = lookupCode(q);
    if (cMatch != null) {
      return ProductQueryMatch(product: cMatch);
    }

    return null;
  }

  /// Controlled name search: only runs when input has at least 2 non-numeric
  /// characters, ranks prefix matches before contains matches, and caps at
  /// [limit] (default 8) so huge catalogs stay 120fps smooth.
  List<WatadProduct> searchByName(String query, {int limit = 8}) {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return const [];
    if (RegExp(r'^\d+$').hasMatch(q)) return const [];

    final prefix = <WatadProduct>[];
    final contains = <WatadProduct>[];

    for (final p in _activeProducts) {
      final nameAr = p.nameAr.toLowerCase();
      final nameEn = p.nameEn.toLowerCase();
      if (nameAr.startsWith(q) || nameEn.startsWith(q)) {
        prefix.add(p);
      } else if (nameAr.contains(q) || nameEn.contains(q)) {
        contains.add(p);
      }
      if (prefix.length >= limit) {
        return prefix.take(limit).toList(growable: false);
      }
    }

    final combined = <WatadProduct>[...prefix];
    for (final p in contains) {
      if (combined.length >= limit) break;
      combined.add(p);
    }
    return combined;
  }
}

/// Pure factory for creating and rescaling [PurchaseOrderLine] instances from
/// [WatadProduct] definitions.
abstract final class PurchaseOrderLineFactory {
  /// Matches an exact barcode (primary, UOM, or multi-flavor alias) across all
  /// products, OR an exact numeric product [itemCode].
  static ProductQueryMatch? resolveQueryMatch(
    String input,
    List<WatadProduct> products,
  ) {
    final q = input.trim();
    if (q.isEmpty) return null;
    final qLower = q.toLowerCase();

    // 1. Exact barcode match across any UOM and any flavor alias barcode
    for (final product in products) {
      if (!product.isActive) continue;
      for (final unit in product.units) {
        for (final entry in unit.barcodes) {
          if (entry.barcode.trim().toLowerCase() == qLower) {
            return ProductQueryMatch(
              product: product,
              matchedUnit: unit,
              matchedFlavorLabel: entry.variantLabel,
              matchedBarcode: entry.barcode,
            );
          }
        }
      }
    }

    // 2. Exact numeric product code match
    if (RegExp(r'^\d+$').hasMatch(q)) {
      for (final product in products) {
        if (!product.isActive) continue;
        if (product.itemCode.trim().toLowerCase() == qLower) {
          return ProductQueryMatch(product: product);
        }
      }
    }

    return null;
  }

  /// Selects the product's largest purchasing unit (highest conversionFactor),
  /// preferring `isDefaultPurchase` on ties and falling back to `baseUnit`.
  static ProductUnitConfig selectDefaultPurchaseUnit(WatadProduct product) {
    if (product.units.isEmpty) return product.baseUnit;
    var best = product.units.first;
    for (final u in product.units.skip(1)) {
      if (u.conversionFactor > best.conversionFactor) {
        best = u;
      } else if (u.conversionFactor == best.conversionFactor &&
          u.isDefaultPurchase &&
          !best.isDefaultPurchase) {
        best = u;
      }
    }
    return best;
  }

  /// Formats a human-readable Arabic UOM label (e.g. `كرتونة × 24` or `قطعة`).
  static String formatUnitLabel(
    ProductUnitConfig unit, {
    Map<String, String>? unitNamesById,
  }) {
    final resolvedName = unitNamesById?[unit.unitId];
    final factorStr = unit.conversionFactor % 1 == 0
        ? unit.conversionFactor.toStringAsFixed(0)
        : unit.conversionFactor.toStringAsFixed(2);
    if (resolvedName != null && resolvedName.trim().isNotEmpty) {
      return unit.conversionFactor > 1
          ? '$resolvedName × $factorStr'
          : resolvedName;
    }
    return unit.conversionFactor > 1 ? 'كرتونة × $factorStr' : 'قطعة';
  }

  /// Creates a [PurchaseOrderLine] from [product], defaulting to its largest
  /// purchasing unit (or [preferredUom] if provided) and scaling cost/snapshot.
  static PurchaseOrderLine createLineFromProduct(
    WatadProduct product, {
    ProductUnitConfig? preferredUom,
    double orderedQty = 1,
    double bonusQty = 0,
    String? matchedFlavorNote,
    String? lineId,
    Map<String, String>? unitNamesById,
  }) {
    final unit = preferredUom ?? selectDefaultPurchaseUnit(product);
    final factor = unit.conversionFactor <= 0 ? 1.0 : unit.conversionFactor;

    final baseOrderCost = product.lastOrderCost > 0
        ? product.lastOrderCost
        : (product.lastNetCost > 0
            ? product.lastNetCost
            : (product.averageCost > 0
                ? product.averageCost
                : product.standardCost));
    final baseLastNet = product.lastNetCost > 0
        ? product.lastNetCost
        : product.averageCost;
    final baseSellingPrice = product.baseUnit.salePrice;

    final primaryBarcode = unit.barcodes.isNotEmpty
        ? unit.barcodes.first.barcode
        : (product.baseUnit.barcodes.isNotEmpty
            ? product.baseUnit.barcodes.first.barcode
            : null);

    return PurchaseOrderLine(
      lineId: lineId ??
          'pol_${product.id}_${DateTime.now().microsecondsSinceEpoch}',
      productId: product.id,
      productCode: product.itemCode,
      productName: product.nameAr,
      primaryBarcode: primaryBarcode,
      unitId: unit.unitId,
      unitName: formatUnitLabel(unit, unitNamesById: unitNamesById),
      conversionFactor: factor,
      orderedQty: orderedQty,
      bonusQty: bonusQty,
      unitCost: double.parse((baseOrderCost * factor).toStringAsFixed(2)),
      lastNetCostSnapshot:
          double.parse((baseLastNet * factor).toStringAsFixed(2)),
      sellingPrice: baseSellingPrice,
      catalogSellingPriceSnapshot: baseSellingPrice,
      taxPercent: product.vatPercent > 0 ? product.vatPercent : 0,
      lineNote: matchedFlavorNote != null && matchedFlavorNote.trim().isNotEmpty
          ? 'نكهة/متغير: ${matchedFlavorNote.trim()}'
          : null,
    );
  }

  /// Proportionally rescales [existingLine]'s `unitCost` and
  /// `lastNetCostSnapshot` to [newUom] without losing quantities, discounts,
  /// tax, or notes.
  static PurchaseOrderLine recalculateForUomChange(
    PurchaseOrderLine existingLine,
    WatadProduct product,
    ProductUnitConfig newUom, {
    Map<String, String>? unitNamesById,
  }) {
    final oldFactor =
        existingLine.conversionFactor <= 0 ? 1.0 : existingLine.conversionFactor;
    final newFactor = newUom.conversionFactor <= 0 ? 1.0 : newUom.conversionFactor;
    final ratio = newFactor / oldFactor;

    final scaledCost =
        double.parse((existingLine.unitCost * ratio).toStringAsFixed(2));
    final scaledSnapshot = existingLine.lastNetCostSnapshot > 0
        ? double.parse(
            (existingLine.lastNetCostSnapshot * ratio).toStringAsFixed(2),
          )
        : double.parse(
            ((product.lastNetCost > 0
                        ? product.lastNetCost
                        : product.averageCost) *
                    newFactor)
                .toStringAsFixed(2),
          );

    final newBarcode = newUom.barcodes.isNotEmpty
        ? newUom.barcodes.first.barcode
        : existingLine.primaryBarcode;

    return existingLine.copyWith(
      unitId: newUom.unitId,
      unitName: formatUnitLabel(newUom, unitNamesById: unitNamesById),
      conversionFactor: newFactor,
      primaryBarcode: newBarcode,
      unitCost: scaledCost,
      lastNetCostSnapshot: scaledSnapshot,
    );
  }
}

/// Suggestion item returned by [PurchaseOrderShortageCalculator].
@immutable
class SupplierShortageSuggestion {
  const SupplierShortageSuggestion({
    required this.product,
    required this.currentStockBase,
    required this.minStockBase,
    required this.maxStockBase,
    required this.isCritical,
    required this.preferredUom,
    required this.suggestedOrderUnits,
  });

  final WatadProduct product;
  final double currentStockBase;
  final double minStockBase;
  final double maxStockBase;
  final bool isCritical;
  final ProductUnitConfig preferredUom;
  final int suggestedOrderUnits;
}

/// Pure calculator for detecting low/critical stock items for a supplier in a
/// specific warehouse and computing rounded-up carton order quantities.
abstract final class PurchaseOrderShortageCalculator {
  static List<SupplierShortageSuggestion> calculateSupplierShortages({
    required String supplierId,
    String? supplierName,
    required String warehouseId,
    required List<WatadProduct> allProducts,
    required Set<String> existingProductIdsInOrder,
  }) {
    final results = <SupplierShortageSuggestion>[];

    for (final product in allProducts) {
      if (!product.isActive) continue;
      if (existingProductIdsInOrder.contains(product.id)) continue;

      final belongsToSupplier = product.suppliers.any(
        (s) =>
            s.supplierName == supplierId ||
            (supplierName != null && s.supplierName == supplierName) ||
            s.supplierItemCode == supplierId,
      );
      if (!belongsToSupplier) continue;

      ProductWarehouseStock? whStock;
      for (final ws in product.warehouseStocks) {
        if (ws.warehouseId == warehouseId) {
          whStock = ws;
          break;
        }
      }
      if (whStock == null) continue;

      final threshold = math.max(whStock.minStock, whStock.criticalStock);
      if (threshold <= 0) continue;
      if (whStock.currentQty > threshold) continue;

      final isCritical =
          whStock.currentQty <= whStock.criticalStock || whStock.currentQty <= 0;
      final preferredUom =
          PurchaseOrderLineFactory.selectDefaultPurchaseUnit(product);
      final factor =
          preferredUom.conversionFactor <= 0 ? 1.0 : preferredUom.conversionFactor;

      final targetMax = whStock.maxStock > 0
          ? whStock.maxStock
          : (whStock.minStock > 0
              ? whStock.minStock * 2
              : whStock.criticalStock * 2);
      final neededBase = math.max(1.0, targetMax - whStock.currentQty);
      final suggestedUnits = (neededBase / factor).ceil();

      results.add(
        SupplierShortageSuggestion(
          product: product,
          currentStockBase: whStock.currentQty,
          minStockBase: whStock.minStock,
          maxStockBase: whStock.maxStock,
          isCritical: isCritical,
          preferredUom: preferredUom,
          suggestedOrderUnits: suggestedUnits,
        ),
      );
    }

    results.sort((a, b) {
      if (a.isCritical != b.isCritical) {
        return a.isCritical ? -1 : 1;
      }
      return a.currentStockBase.compareTo(b.currentStockBase);
    });

    return results;
  }
}
