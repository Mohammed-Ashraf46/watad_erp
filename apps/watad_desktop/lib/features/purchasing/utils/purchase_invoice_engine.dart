import 'dart:math' as math;

import '../../products/models/product_models.dart';
import '../models/purchase_invoice_models.dart';
import '../models/purchase_order_models.dart';

/// Pure domain services for Purchase Invoice accounting, AVCO cost updates,
/// duplicate supplier paper-invoice guarding, and PO-to-Invoice conversion.
abstract final class PurchaseInvoiceEngine {
  /// Allocates invoice-level [headerDiscountAmount] proportionally across
  /// lines so each product's AVCO and `lastNetCost` reflect real net cost.
  static double computeProRataLineNetTotal(
    PurchaseInvoice invoice,
    PurchaseInvoiceLine line,
  ) {
    final subtotal = invoice.linesSubtotal;
    if (subtotal <= 0 || line.lineNetTotal <= 0) return line.lineNetTotal;
    final discountShare =
        invoice.headerDiscountAmount * (line.lineNetTotal / subtotal);
    return math.max(0.0, line.lineNetTotal - discountShare);
  }

  /// Pure Weighted Average Cost (AVCO) formula per base piece.
  static double computeWeightedAverageCost({
    required double currentStockBase,
    required double currentAverageCost,
    required double incomingBasePieces,
    required double incomingTotalNetCost,
  }) {
    if (incomingBasePieces <= 0) return currentAverageCost;
    final incomingPerPiece = incomingTotalNetCost / incomingBasePieces;
    if (currentStockBase <= 0) return incomingPerPiece;
    final totalValue =
        (currentStockBase * currentAverageCost) + incomingTotalNetCost;
    final totalQty = currentStockBase + incomingBasePieces;
    if (totalQty <= 0) return incomingPerPiece;
    return math.max(0.0, totalValue / totalQty);
  }

  /// Guards against posting a duplicate supplier paper invoice number for the
  /// same supplier (ignores empty/null numbers and cancelled invoices).
  static PurchaseInvoice? findDuplicateSupplierInvoice({
    required List<PurchaseInvoice> existingInvoices,
    required String supplierId,
    required String? supplierInvoiceNumber,
    String? excludeInvoiceId,
  }) {
    final normalized = (supplierInvoiceNumber ?? '').trim().toLowerCase();
    if (normalized.isEmpty) return null;

    for (final inv in existingInvoices) {
      if (excludeInvoiceId != null && inv.id == excludeInvoiceId) continue;
      if (inv.status == PurchaseInvoiceStatus.cancelled) continue;
      if (inv.supplierId != supplierId) continue;
      final existingNum = (inv.supplierInvoiceNumber ?? '').trim().toLowerCase();
      if (existingNum == normalized) return inv;
    }
    return null;
  }

  /// Converts only unreceived open quantities from [po] into pre-filled
  /// [PurchaseInvoiceLine] items.
  static List<PurchaseInvoiceLine> buildDraftLinesFromPurchaseOrder(
    PurchaseOrder po,
    List<WatadProduct> products,
  ) {
    final productById = {for (final p in products) p.id: p};
    final result = <PurchaseInvoiceLine>[];
    var seq = 1;

    for (final poLine in po.lines) {
      final paidRemaining =
          math.max(0.0, poLine.orderedQty - poLine.receivedQty);
      final bonusRemaining =
          math.max(0.0, poLine.bonusQty - poLine.receivedBonusQty);
      if (paidRemaining <= 0.0001 && bonusRemaining <= 0.0001) continue;

      final prod = productById[poLine.productId];
      final netPaidUnitCost = poLine.orderedQty > 0
          ? poLine.netTotal / poLine.orderedQty
          : poLine.unitCost;
      final catalogPrice = prod != null
          ? prod.effectiveSalePrice(prod.baseUnit)
          : poLine.catalogSellingPriceSnapshot;

      result.add(
        PurchaseInvoiceLine(
          lineId: 'pil_po_${po.sequenceNumber}_${seq++}',
          productId: poLine.productId,
          productCode: poLine.productCode,
          productName: poLine.productName,
          primaryBarcode: poLine.primaryBarcode,
          unitId: poLine.unitId,
          unitName: poLine.unitName,
          conversionFactor: poLine.conversionFactor,
          receivedQty: paidRemaining,
          bonusQty: bonusRemaining,
          unitNetCost: netPaidUnitCost,
          lastNetCostSnapshot: poLine.lastNetCostSnapshot > 0
              ? poLine.lastNetCostSnapshot
              : (prod != null ? prod.lastNetCost * poLine.conversionFactor : 0),
          sellingPrice:
              poLine.sellingPrice > 0 ? poLine.sellingPrice : catalogPrice,
          catalogSellingPriceSnapshot: catalogPrice,
          lineNote: poLine.lineNote,
          sourcePurchaseOrderId: po.id,
          sourcePurchaseOrderCode: po.code,
          sourcePurchaseOrderLineId: poLine.lineId,
        ),
      );
    }

    return result;
  }
}

/// Fast multi-field matcher supporting `PI000000001`, bare numeric Numpad
/// shortcuts (`1`, `004`), supplier paper invoice numbers, Auto-GRN, PO codes,
/// supplier, warehouse, notes, and deep line product/barcode search.
abstract final class PurchaseInvoiceSearchMatcher {
  static bool matches(PurchaseInvoice inv, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;

    // Bare numeric shortcut (e.g. "4" -> sequenceNumber 4 or paper number)
    final digitsOnly = int.tryParse(q);
    if (digitsOnly != null && inv.sequenceNumber == digitsOnly) {
      return true;
    }

    if (inv.code.toLowerCase().contains(q)) return true;
    if ((inv.supplierInvoiceNumber ?? '').toLowerCase().contains(q)) {
      return true;
    }
    if ((inv.autoGrnCode ?? '').toLowerCase().contains(q)) return true;
    if (inv.linkedPurchaseOrderCodes.any((c) => c.toLowerCase().contains(q))) {
      return true;
    }
    if (inv.linkedGrnCodes.any((c) => c.toLowerCase().contains(q))) {
      return true;
    }
    if (inv.supplierNameSnapshot.toLowerCase().contains(q)) return true;
    if (inv.supplierCodeSnapshot.toLowerCase().contains(q)) return true;
    if (inv.warehouseNameSnapshot.toLowerCase().contains(q)) return true;
    if (inv.notes.toLowerCase().contains(q)) return true;

    for (final line in inv.lines) {
      if (line.productName.toLowerCase().contains(q) ||
          line.productCode.toLowerCase().contains(q) ||
          (line.primaryBarcode ?? '').toLowerCase().contains(q)) {
        return true;
      }
    }

    return false;
  }
}
