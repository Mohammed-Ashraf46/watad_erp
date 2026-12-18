import '../../master_data/models/master_data_models.dart';
import '../../products/models/product_models.dart';
import '../models/purchase_invoice_models.dart';
import '../models/purchase_return_models.dart';
import 'purchase_invoice_engine.dart';

/// Pure validation, invoice-pull conversion, and WhatsApp slip formatting
/// for Supplier Purchase Returns (`مرتجعات الموردين`).
abstract final class PurchaseReturnEngine {
  /// Converts remaining returnable lines from [invoice] into pre-filled
  /// [PurchaseReturnLine] entries carrying pro-rata net unit cost.
  static List<PurchaseReturnLine> buildDraftLinesFromInvoice(
    PurchaseInvoice invoice, {
    PurchaseReturnReason defaultReason = PurchaseReturnReason.nearExpiry,
  }) {
    final result = <PurchaseReturnLine>[];
    var seq = 1;

    for (final line in invoice.lines) {
      final remQty = line.remainingReturnableQty;
      final remBonus = line.remainingReturnableBonus;
      if (remQty <= 0.001 && remBonus <= 0.001) continue;

      final proRataTotal =
          PurchaseInvoiceEngine.computeProRataLineNetTotal(invoice, line);
      final netUnitCost =
          line.receivedQty > 0 ? proRataTotal / line.receivedQty : line.unitNetCost;

      result.add(
        PurchaseReturnLine(
          lineId: 'prl_pi_${invoice.sequenceNumber}_${seq++}',
          productId: line.productId,
          productCode: line.productCode,
          productName: line.productName,
          primaryBarcode: line.primaryBarcode,
          unitId: line.unitId,
          unitName: line.unitName,
          conversionFactor: line.conversionFactor,
          returnQty: remQty,
          returnBonusQty: remBonus,
          maxReturnableQtySnapshot: remQty,
          maxReturnableBonusSnapshot: remBonus,
          unitNetCost: netUnitCost,
          reason: defaultReason,
          expiryDate: line.expiryDate,
          lineNote: line.lineNote,
          sourceInvoiceId: invoice.id,
          sourceInvoiceCode: invoice.code,
          sourceInvoiceLineId: line.lineId,
        ),
      );
    }

    return result;
  }

  /// Validates a [PurchaseReturn] before posting:
  /// - Supplier, warehouse, and at least one positive-qty line required.
  /// - Enforces anti-over-return against [sourceInvoice] live remaining quantities.
  /// - Enforces warehouse stock check when warehouse `allowNegativeStock == false`.
  static String? validateBeforePost({
    required PurchaseReturn doc,
    required List<WatadProduct> products,
    required List<WatadWarehouse> warehouses,
    PurchaseInvoice? sourceInvoice,
  }) {
    if (doc.supplierId.trim().isEmpty) {
      return 'يرجى اختيار المورد أولاً.';
    }
    if (doc.warehouseId.trim().isEmpty) {
      return 'يرجى اختيار المخزن المسحوب منه.';
    }
    if (doc.lines.isEmpty) {
      return 'يرجى إضافة صنف واحد على الأقل لمرتجع المورد.';
    }

    final warehouse = warehouses.cast<WatadWarehouse?>().firstWhere(
          (w) => w?.id == doc.warehouseId,
          orElse: () => null,
        );
    final allowNegative = warehouse?.allowNegativeStock ?? false;
    final productById = {for (final p in products) p.id: p};
    final invLineById = sourceInvoice == null
        ? const <String, PurchaseInvoiceLine>{}
        : {for (final l in sourceInvoice.lines) l.lineId: l};

    // Aggregate requested base pieces per productId so split lines don't bypass stock check
    final requestedPiecesByProduct = <String, double>{};

    for (final line in doc.lines) {
      if (line.totalReturnedUnits <= 0.0001) {
        return 'الكمية المرتجعة للصنف "${line.productName}" يجب أن تكون أكبر من صفر.';
      }
      if (line.unitNetCost < 0) {
        return 'التكلفة الصافية للصنف "${line.productName}" لا يمكن أن تكون سالبة.';
      }

      // 1. Strict Anti-Over-Return against linked invoice
      if (line.sourceInvoiceLineId != null && sourceInvoice != null) {
        final invLine = invLineById[line.sourceInvoiceLineId!];
        if (invLine == null) {
          return 'البند "${line.productName}" غير موجود في الفاتورة المرجعية ${sourceInvoice.code}.';
        }
        if (line.returnQty > invLine.remainingReturnableQty + 0.001) {
          return 'تجاوز الحد المسموح للإرجاع للصنف "${line.productName}": المتاح ${invLine.remainingReturnableQty.toStringAsFixed(2)}، والمطلوب ${line.returnQty.toStringAsFixed(2)}.';
        }
        if (line.returnBonusQty > invLine.remainingReturnableBonus + 0.001) {
          return 'تجاوز الحد المسموح لإرجاع البونص للصنف "${line.productName}": المتاح ${invLine.remainingReturnableBonus.toStringAsFixed(2)}.';
        }
      } else if (line.exceedsInvoiceLimit) {
        return 'تجاوز الحد المسموح للإرجاع للصنف "${line.productName}".';
      }

      requestedPiecesByProduct[line.productId] =
          (requestedPiecesByProduct[line.productId] ?? 0.0) +
              line.totalBasePieces;
    }

    // 2. Warehouse Stock Check
    if (!allowNegative) {
      for (final entry in requestedPiecesByProduct.entries) {
        final prod = productById[entry.key];
        if (prod == null || prod.type == WatadProductType.service) continue;
        final whStock = prod.warehouseStocks
            .where((w) => w.warehouseId == doc.warehouseId)
            .fold(0.0, (sum, w) => sum + w.currentQty);
        if (entry.value > whStock + 0.001) {
          return 'الرصيد المتاح في المخزن للصنف "${prod.nameAr}" (${whStock.toStringAsFixed(2)} قطعة) أقل من الكمية المطلوب إرجاعها (${entry.value.toStringAsFixed(2)} قطعة).';
        }
      }
    }

    return null;
  }
}

/// Crisp RTL WhatsApp return slip formatter for Purchase Returns.
abstract final class PurchaseReturnShareFormatter {
  static String formatForWhatsApp(
    PurchaseReturn pr, {
    required bool includePrices,
    String storeName = 'مول البركة',
  }) {
    final buf = StringBuffer();
    buf.writeln('📦 *إشعار مرتجع للمورد - $storeName*');
    buf.writeln('رقم المرتجع: *${pr.code}*');
    if (pr.linkedInvoiceCode != null) {
      buf.writeln('مرجع الفاتورة: ${pr.linkedInvoiceCode}');
    }
    buf.writeln('المورد: *${pr.supplierNameSnapshot}*');
    buf.writeln('المخزن: ${pr.warehouseNameSnapshot}');
    buf.writeln(
      'التاريخ: ${pr.returnDate.year}-${pr.returnDate.month.toString().padLeft(2, '0')}-${pr.returnDate.day.toString().padLeft(2, '0')}',
    );
    buf.writeln('────────────────────');
    for (var i = 0; i < pr.lines.length; i++) {
      final l = pr.lines[i];
      final bonusPart = l.returnBonusQty > 0
          ? ' (+${l.returnBonusQty.toStringAsFixed(0)} بونص)'
          : '';
      buf.write(
        '${i + 1}. ${l.productName} — *${l.returnQty.toStringAsFixed(l.returnQty % 1 == 0 ? 0 : 2)} ${l.unitName}*$bonusPart [${l.reason.labelAr}]',
      );
      if (includePrices) {
        buf.write(' = ${WatadProduct.formatNumber(l.lineNetTotal)} ج.م');
      }
      buf.writeln();
    }
    if (includePrices) {
      buf.writeln('────────────────────');
      buf.writeln(
        '💰 *صافي قيمة المرتجع: ${WatadProduct.formatNumber(pr.netTotal)} ج.م*',
      );
      buf.writeln('التسوية: ${pr.settlementMethod.labelAr}');
    }
    return buf.toString().trim();
  }
}

/// Multi-field matcher for Purchase Returns register search.
abstract final class PurchaseReturnSearchMatcher {
  static bool matches(PurchaseReturn pr, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;

    final digitsOnly = int.tryParse(q);
    if (digitsOnly != null && pr.sequenceNumber == digitsOnly) {
      return true;
    }

    if (pr.code.toLowerCase().contains(q)) return true;
    if ((pr.supplierCreditNoteNumber ?? '').toLowerCase().contains(q)) {
      return true;
    }
    if ((pr.linkedInvoiceCode ?? '').toLowerCase().contains(q)) return true;
    if (pr.supplierNameSnapshot.toLowerCase().contains(q)) return true;
    if (pr.supplierCodeSnapshot.toLowerCase().contains(q)) return true;
    if (pr.warehouseNameSnapshot.toLowerCase().contains(q)) return true;
    if (pr.notes.toLowerCase().contains(q)) return true;

    for (final l in pr.lines) {
      if (l.productName.toLowerCase().contains(q) ||
          l.productCode.toLowerCase().contains(q) ||
          (l.primaryBarcode ?? '').toLowerCase().contains(q)) {
        return true;
      }
    }

    return false;
  }
}
