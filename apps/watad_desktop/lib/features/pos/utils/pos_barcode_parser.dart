import 'package:flutter/foundation.dart';

import '../../products/models/product_models.dart';
import '../../purchasing/utils/purchase_order_line_factory.dart';

@immutable
class PosParsedScan {
  const PosParsedScan({
    this.explicitQty,
    required this.lookupCode,
    this.scaleWeightKg,
    this.scalePriceEgp,
  });

  final double? explicitQty;
  final String lookupCode;
  final double? scaleWeightKg;
  final double? scalePriceEgp;
}

@immutable
class PosResolvedScan {
  const PosResolvedScan({
    required this.product,
    required this.unit,
    this.flavorLabel,
    this.barcodeScanned,
    required this.qty,
    this.overrideUnitPrice,
    required this.isScaleItem,
  });

  final WatadProduct product;
  final ProductUnitConfig unit;
  final String? flavorLabel;
  final String? barcodeScanned;
  final double qty;
  final double? overrideUnitPrice;
  final bool isScaleItem;
}

/// Pure, unit-testable parser & catalog resolver for POS scanner/keyboard input.
///
/// Supports:
/// - Multiplier prefixes: `5*6221234567890`, `3*10001`, `1.5*10002`, `2×10001`
/// - 13-digit supermarket scale EAN-13 barcodes (`20`, `21` weight-embedded;
///   `22` price-embedded)
/// - Exact O(1) lookup via [ProductFastIndex] (multi-flavor/multi-UOM barcodes
///   & numeric product codes).
abstract final class PosBarcodeParser {
  static final RegExp _multiplierPattern = RegExp(
    r'^(\d+(?:\.\d+)?)\s*[\*×x]\s*(.+)$',
  );
  static final RegExp _digitsOnly = RegExp(r'^\d+$');

  /// Parses raw scanner/keyboard input into multiplier qty, lookup code,
  /// and optional scale weight/price payloads.
  static PosParsedScan parse(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return const PosParsedScan(lookupCode: '');
    }

    double? explicitQty;
    var codePart = trimmed;

    final multMatch = _multiplierPattern.firstMatch(trimmed);
    if (multMatch != null) {
      final qtyVal = double.tryParse(multMatch.group(1)!);
      final rest = multMatch.group(2)!.trim();
      if (qtyVal != null && qtyVal > 0 && rest.isNotEmpty) {
        explicitQty = qtyVal;
        codePart = rest;
      }
    }

    // 13-digit supermarket scale barcode: 20 / 21 (weight), 22 (price)
    if (codePart.length == 13 && _digitsOnly.hasMatch(codePart)) {
      final prefix = codePart.substring(0, 2);
      if (prefix == '20' || prefix == '21') {
        final itemCode = codePart.substring(2, 7);
        final rawWeightGrams = int.tryParse(codePart.substring(7, 12)) ?? 0;
        final weightKg = rawWeightGrams / 1000.0;
        return PosParsedScan(
          explicitQty: explicitQty,
          lookupCode: itemCode,
          scaleWeightKg: weightKg > 0 ? weightKg : null,
        );
      }
      if (prefix == '22') {
        final itemCode = codePart.substring(2, 7);
        final rawPiasters = int.tryParse(codePart.substring(7, 12)) ?? 0;
        final priceEgp = rawPiasters / 100.0;
        return PosParsedScan(
          explicitQty: explicitQty,
          lookupCode: itemCode,
          scalePriceEgp: priceEgp > 0 ? priceEgp : null,
        );
      }
    }

    return PosParsedScan(
      explicitQty: explicitQty,
      lookupCode: codePart,
    );
  }

  /// Resolves [rawInput] against [index] and returns a ready-to-insert
  /// [PosResolvedScan], or `null` if no product matches.
  static PosResolvedScan? resolve(
    String rawInput, {
    required ProductFastIndex index,
  }) {
    final parsed = parse(rawInput);
    if (parsed.lookupCode.isEmpty) return null;

    var match = index.lookupExact(parsed.lookupCode);
    // Fallback for scale barcodes with leading zeros (e.g., `00105` -> `105`).
    if (match == null &&
        (parsed.scaleWeightKg != null || parsed.scalePriceEgp != null)) {
      final stripped = parsed.lookupCode.replaceFirst(RegExp(r'^0+'), '');
      if (stripped.isNotEmpty) {
        match = index.lookupExact(stripped);
      }
    }
    if (match == null) return null;

    final product = match.product;
    final unit = match.matchedUnit ?? product.baseUnit;
    final isWeightScale = parsed.scaleWeightKg != null;
    final isPriceScale = parsed.scalePriceEgp != null;
    final isScale = isWeightScale || isPriceScale;

    final qty = isWeightScale
        ? (parsed.explicitQty ?? 1.0) * parsed.scaleWeightKg!
        : (parsed.explicitQty ?? 1.0);

    return PosResolvedScan(
      product: product,
      unit: unit,
      flavorLabel: match.matchedFlavorLabel,
      barcodeScanned: match.matchedBarcode ??
          (isScale ? rawInput.trim() : null),
      qty: qty,
      overrideUnitPrice: isPriceScale ? parsed.scalePriceEgp : null,
      isScaleItem: isScale,
    );
  }
}
