import '../../products/models/product_models.dart';
import '../models/purchase_order_models.dart';

/// Formats a [PurchaseOrder] into a clean RTL-ready Arabic WhatsApp message.
abstract final class PurchaseOrderShareFormatter {
  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String formatForWhatsApp(
    PurchaseOrder po, {
    required bool includePrices,
    String storeName = 'مول البركة',
  }) {
    final buf = StringBuffer();
    buf.writeln('📋 *أمر شراء — $storeName*');
    buf.writeln('رقم الأمر: ${po.code}');
    buf.writeln('المورد: ${po.supplierNameSnapshot}');
    buf.writeln('تاريخ الأمر: ${_fmtDate(po.orderDate)}');
    if (po.expectedDeliveryDate != null) {
      buf.writeln('موعد التسليم المتوقع: ${_fmtDate(po.expectedDeliveryDate!)}');
    }
    buf.writeln('مخزن الاستلام: ${po.warehouseNameSnapshot}');
    buf.writeln('────────────────────');
    buf.writeln('*الأصناف المطلوبة:*');

    for (final line in po.lines) {
      final qtyStr = WatadProduct.formatNumber(
        line.orderedQty,
        decimals: line.orderedQty % 1 == 0 ? 0 : 2,
      );
      final bonusStr = line.bonusQty > 0
          ? ' + ${WatadProduct.formatNumber(line.bonusQty, decimals: line.bonusQty % 1 == 0 ? 0 : 2)} مجاني'
          : '';
      if (includePrices) {
        final unitPriceStr = WatadProduct.formatNumber(line.unitCost);
        final lineNetStr = WatadProduct.formatNumber(line.netTotal);
        buf.writeln(
          '• ${line.productName} (${line.unitName}) — الكمية: $qtyStr$bonusStr | السعر: $unitPriceStr ج.م | الإجمالي: $lineNetStr ج.م',
        );
      } else {
        buf.writeln(
          '• ${line.productName} (${line.unitName}) — الكمية: $qtyStr$bonusStr',
        );
      }
    }

    if (po.notes.trim().isNotEmpty) {
      buf.writeln('────────────────────');
      buf.writeln('ملاحظات: ${po.notes.trim()}');
    }

    if (includePrices) {
      buf.writeln('────────────────────');
      buf.writeln(
        '*الإجمالي الصافي:* ${WatadProduct.formatNumber(po.netTotal)} ج.م',
      );
    }

    return buf.toString().trimRight();
  }
}

/// Pure search matcher supporting PO code, bare numeric Numpad shortcut (`1`,
/// `001`), supplier/rep/warehouse fields, and deep line product/barcode search.
abstract final class PurchaseOrderSearchMatcher {
  static bool matches(PurchaseOrder po, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;

    // 1. Exact/partial PO code (e.g., PO000000001)
    if (po.code.toLowerCase().contains(q)) return true;

    // 2. Bare numeric Numpad shortcut (e.g., '1', '001', '12' -> sequenceNumber)
    if (RegExp(r'^\d+$').hasMatch(q)) {
      final parsed = int.tryParse(q);
      if (parsed != null && po.sequenceNumber == parsed) return true;
    }

    // 3. Supplier, rep, warehouse, notes
    if (po.supplierNameSnapshot.toLowerCase().contains(q) ||
        po.supplierCodeSnapshot.toLowerCase().contains(q) ||
        po.repNameSnapshot.toLowerCase().contains(q) ||
        po.repPhoneSnapshot.toLowerCase().contains(q) ||
        po.warehouseNameSnapshot.toLowerCase().contains(q) ||
        po.notes.toLowerCase().contains(q)) {
      return true;
    }

    // 4. Deep line search (product name, numeric product code, primary barcode)
    return po.lines.any(
      (line) =>
          line.productName.toLowerCase().contains(q) ||
          line.productCode.toLowerCase().contains(q) ||
          (line.primaryBarcode?.toLowerCase().contains(q) ?? false),
    );
  }
}
