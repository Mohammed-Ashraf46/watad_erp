import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../products/models/product_models.dart';
import '../models/goods_receipt_models.dart';
import '../models/purchase_invoice_models.dart';
import '../models/purchase_order_models.dart';

enum ThreeWayMatchSeverity {
  matched('مطابق'),
  warning('تنبيه فرق سعر/كمية'),
  blocked('مرفوض — تجاوز الكمية المستلمة');

  const ThreeWayMatchSeverity(this.labelAr);
  final String labelAr;
}

@immutable
class ThreeWayMatchIssue {
  const ThreeWayMatchIssue({
    required this.lineId,
    required this.productName,
    required this.severity,
    required this.titleAr,
    required this.detailsAr,
  });

  final String lineId;
  final String productName;
  final ThreeWayMatchSeverity severity;
  final String titleAr;
  final String detailsAr;
}

@immutable
class ThreeWayMatchReport {
  const ThreeWayMatchReport({
    required this.overallSeverity,
    required this.issues,
  });

  final ThreeWayMatchSeverity overallSeverity;
  final List<ThreeWayMatchIssue> issues;

  bool get isBlocked => overallSeverity == ThreeWayMatchSeverity.blocked;
  bool get hasWarnings =>
      issues.any((i) => i.severity == ThreeWayMatchSeverity.warning);
}

/// Pure domain services for Goods Receipt Note conversion, 3-Way Matching
/// (`PO` vs `GRN` vs `PI`), and SAP/Odoo AVCO Revaluation.
abstract final class GoodsReceiptEngine {
  /// Converts remaining open PO lines into [GoodsReceiptLine] entries.
  static List<GoodsReceiptLine> buildDraftLinesFromPurchaseOrder(
    PurchaseOrder po,
    List<WatadProduct> products,
  ) {
    final productById = {for (final p in products) p.id: p};
    final result = <GoodsReceiptLine>[];
    var seq = 1;

    for (final poLine in po.lines) {
      final paidRemaining =
          math.max(0.0, poLine.orderedQty - poLine.receivedQty);
      final bonusRemaining =
          math.max(0.0, poLine.bonusQty - poLine.receivedBonusQty);
      if (paidRemaining <= 0.0001 && bonusRemaining <= 0.0001) continue;

      final prod = productById[poLine.productId];
      final poNetUnit = poLine.orderedQty > 0
          ? poLine.netTotal / poLine.orderedQty
          : poLine.unitCost;
      final fallbackCost =
          prod != null ? prod.lastNetCost * poLine.conversionFactor : 0.0;

      result.add(
        GoodsReceiptLine(
          lineId: 'grnl_po_${po.sequenceNumber}_${seq++}',
          productId: poLine.productId,
          productCode: poLine.productCode,
          productName: poLine.productName,
          primaryBarcode: poLine.primaryBarcode,
          unitId: poLine.unitId,
          unitName: poLine.unitName,
          conversionFactor: poLine.conversionFactor,
          orderedQtySnapshot: paidRemaining,
          receivedQty: paidRemaining,
          bonusQty: bonusRemaining,
          provisionalUnitCost: poNetUnit > 0 ? poNetUnit : fallbackCost,
          lineNote: poLine.lineNote,
          sourcePurchaseOrderId: po.id,
          sourcePurchaseOrderCode: po.code,
          sourcePurchaseOrderLineId: poLine.lineId,
        ),
      );
    }
    return result;
  }

  /// Converts unbilled quantities from [grn] into [PurchaseInvoiceLine] items.
  static List<PurchaseInvoiceLine> buildInvoiceLinesFromGrn(
    GoodsReceiptNote grn,
    List<WatadProduct> products,
  ) {
    final productById = {for (final p in products) p.id: p};
    final result = <PurchaseInvoiceLine>[];
    var seq = 1;

    for (final grnLine in grn.lines) {
      final remQty = grnLine.remainingToInvoiceQty;
      final remBonus = grnLine.remainingToInvoiceBonus;
      if (remQty <= 0.001 && remBonus <= 0.001) continue;

      final prod = productById[grnLine.productId];
      final catalogPrice =
          prod != null ? prod.effectiveSalePrice(prod.baseUnit) : 0.0;
      final lastSnapshot = prod != null
          ? prod.lastNetCost * grnLine.conversionFactor
          : grnLine.provisionalUnitCost;

      result.add(
        PurchaseInvoiceLine(
          lineId: 'pil_grn_${grn.sequenceNumber}_${seq++}',
          productId: grnLine.productId,
          productCode: grnLine.productCode,
          productName: grnLine.productName,
          primaryBarcode: grnLine.primaryBarcode,
          unitId: grnLine.unitId,
          unitName: grnLine.unitName,
          conversionFactor: grnLine.conversionFactor,
          receivedQty: remQty,
          bonusQty: remBonus,
          unitNetCost: grnLine.provisionalUnitCost,
          lastNetCostSnapshot: lastSnapshot,
          sellingPrice: catalogPrice,
          catalogSellingPriceSnapshot: catalogPrice,
          expiryDate: grnLine.expiryDate,
          batchNumber: grnLine.batchNumber,
          lineNote: grnLine.lineNote,
          sourcePurchaseOrderId: grnLine.sourcePurchaseOrderId,
          sourcePurchaseOrderCode: grnLine.sourcePurchaseOrderCode,
          sourcePurchaseOrderLineId: grnLine.sourcePurchaseOrderLineId,
          sourceGrnId: grn.id,
          sourceGrnCode: grn.code,
          sourceGrnLineId: grnLine.lineId,
          provisionalUnitCostSnapshot: grnLine.provisionalUnitCost,
        ),
      );
    }
    return result;
  }

  /// Evaluates 3-Way Matching (`PO` vs `GRN` vs `PI`).
  static ThreeWayMatchReport evaluateThreeWayMatch({
    required PurchaseInvoice invoice,
    required List<GoodsReceiptNote> linkedGrns,
    required List<PurchaseOrder> linkedPos,
    required PurchasingControlSettings settings,
  }) {
    final issues = <ThreeWayMatchIssue>[];

    // Aggregate physically received (and unbilled) GRN qty per line & product+unit
    final grnRemainingByLineId = <String, double>{};
    final grnUnitCostByLineId = <String, double>{};
    final grnRemainingByKey = <String, double>{};
    final grnUnitCostByKey = <String, double>{};
    for (final grn in linkedGrns) {
      for (final gl in grn.lines) {
        grnRemainingByLineId[gl.lineId] = gl.remainingToInvoiceQty;
        grnUnitCostByLineId[gl.lineId] = gl.provisionalUnitCost;
        final key = '${gl.productId}::${gl.unitId}';
        grnRemainingByKey[key] =
            (grnRemainingByKey[key] ?? 0.0) + gl.remainingToInvoiceQty;
        grnUnitCostByKey.putIfAbsent(key, () => gl.provisionalUnitCost);
      }
    }

    // Aggregate PO agreed unit cost per product+unit
    final poUnitCostByKey = <String, double>{};
    for (final po in linkedPos) {
      for (final pl in po.lines) {
        final key = '${pl.productId}::${pl.unitId}';
        final poNetUnit =
            pl.orderedQty > 0 ? pl.netTotal / pl.orderedQty : pl.unitCost;
        poUnitCostByKey.putIfAbsent(key, () => poNetUnit);
      }
    }

    for (final invLine in invoice.lines) {
      final key = '${invLine.productId}::${invLine.unitId}';

      if (linkedGrns.isNotEmpty) {
        final maxGrnQty = invLine.sourceGrnLineId != null &&
                grnRemainingByLineId.containsKey(invLine.sourceGrnLineId)
            ? grnRemainingByLineId[invLine.sourceGrnLineId!]!
            : (grnRemainingByKey[key] ?? 0.0);
        if (invLine.receivedQty > maxGrnQty + 0.001) {
          final sev = settings.blockOverInvoicingBeyondGrn
              ? ThreeWayMatchSeverity.blocked
              : ThreeWayMatchSeverity.warning;
          issues.add(
            ThreeWayMatchIssue(
              lineId: invLine.lineId,
              productName: invLine.productName,
              severity: sev,
              titleAr: 'الكمية المفوترة تتجاوز المستلم فعلياً في سند التوريد',
              detailsAr:
                  'الفاتورة: ${invLine.receivedQty.toStringAsFixed(2)} • المتاح في GRN: ${maxGrnQty.toStringAsFixed(2)}',
            ),
          );
        }
      }

      final baselineCost = poUnitCostByKey[key] ??
          (invLine.sourceGrnLineId != null
              ? grnUnitCostByLineId[invLine.sourceGrnLineId!]
              : null) ??
          grnUnitCostByKey[key];
      if (baselineCost != null && baselineCost > 0) {
        final diffPct =
            ((invLine.unitNetCost - baselineCost) / baselineCost) * 100;
        if (diffPct.abs() > settings.priceVarianceTolerancePercent) {
          issues.add(
            ThreeWayMatchIssue(
              lineId: invLine.lineId,
              productName: invLine.productName,
              severity: ThreeWayMatchSeverity.warning,
              titleAr: 'تجاوز حد السماح لفرق السعر (${diffPct.toStringAsFixed(1)}%)',
              detailsAr:
                  'سعر الفاتورة: ${invLine.unitNetCost.toStringAsFixed(2)} ج.م • السعر المرجعي: ${baselineCost.toStringAsFixed(2)} ج.م',
            ),
          );
        }
      }
    }

    var overall = ThreeWayMatchSeverity.matched;
    for (final i in issues) {
      if (i.severity == ThreeWayMatchSeverity.blocked) {
        overall = ThreeWayMatchSeverity.blocked;
        break;
      }
      if (i.severity == ThreeWayMatchSeverity.warning) {
        overall = ThreeWayMatchSeverity.warning;
      }
    }

    return ThreeWayMatchReport(overallSeverity: overall, issues: issues);
  }

  /// Pure SAP/Odoo AVCO Revaluation when final invoice cost differs from
  /// provisional GRN cost, splitting COGS variance for already-sold units.
  static ({double newAverageCost, double cogsVarianceForAlreadySoldPieces})
      computeCostRevaluationAdjustment({
    required double currentStockBase,
    required double currentAverageCost,
    required double receivedBasePieces,
    required double provisionalTotalCost,
    required double finalInvoiceTotalCost,
  }) {
    final costDelta = finalInvoiceTotalCost - provisionalTotalCost;
    if (receivedBasePieces <= 0 || costDelta.abs() < 0.0001) {
      return (
        newAverageCost: currentAverageCost,
        cogsVarianceForAlreadySoldPieces: 0.0,
      );
    }

    final remainingRatio = currentStockBase <= 0
        ? 0.0
        : (currentStockBase / receivedBasePieces).clamp(0.0, 1.0);
    final inventoryDelta = costDelta * remainingRatio;
    final cogsVariance = costDelta - inventoryDelta;

    final newAvg = currentStockBase <= 0
        ? math.max(0.0, finalInvoiceTotalCost / receivedBasePieces)
        : math.max(
            0.0,
            currentAverageCost + (inventoryDelta / currentStockBase),
          );

    return (
      newAverageCost: newAvg,
      cogsVarianceForAlreadySoldPieces: cogsVariance,
    );
  }
}

/// Fast multi-field search matcher for Goods Receipt Notes.
abstract final class GoodsReceiptSearchMatcher {
  static bool matches(GoodsReceiptNote grn, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;

    final digitsOnly = int.tryParse(q);
    if (digitsOnly != null && grn.sequenceNumber == digitsOnly) {
      return true;
    }

    if (grn.code.toLowerCase().contains(q)) return true;
    if ((grn.deliveryNoteNumber ?? '').toLowerCase().contains(q)) return true;
    if ((grn.driverOrVehicleNote ?? '').toLowerCase().contains(q)) return true;
    if (grn.linkedPurchaseOrderCodes.any((c) => c.toLowerCase().contains(q))) {
      return true;
    }
    if (grn.linkedInvoiceCodes.any((c) => c.toLowerCase().contains(q))) {
      return true;
    }
    if (grn.supplierNameSnapshot.toLowerCase().contains(q)) return true;
    if (grn.supplierCodeSnapshot.toLowerCase().contains(q)) return true;
    if (grn.warehouseNameSnapshot.toLowerCase().contains(q)) return true;
    if (grn.notes.toLowerCase().contains(q)) return true;

    for (final line in grn.lines) {
      if (line.productName.toLowerCase().contains(q) ||
          line.productCode.toLowerCase().contains(q) ||
          (line.primaryBarcode ?? '').toLowerCase().contains(q)) {
        return true;
      }
    }

    return false;
  }
}
