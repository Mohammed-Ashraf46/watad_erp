import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../inventory_ops/models/inventory_ops_models.dart';
import '../../inventory_ops/models/stocktake_models.dart';
import '../../master_data/models/master_data_models.dart';
import '../../pos/models/pos_models.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/models/goods_receipt_models.dart';
import '../../purchasing/models/purchase_invoice_models.dart';
import '../../purchasing/models/purchase_return_models.dart';
import '../../purchasing/utils/purchase_invoice_engine.dart';

/// Granular operational movement categories for the Stock Movement Ledger.
enum StockMovementType {
  goodsReceipt('توريد مشتريات (GRN)', true, MasterSemanticColor.emerald),
  directPurchaseInvoice('شراء مباشر (PI)', true, MasterSemanticColor.teal),
  purchaseReturn('مرتجع مشتريات (PR)', false, MasterSemanticColor.rose),
  posSale('بيع كاشير (POS)', false, MasterSemanticColor.blue),
  posReturn('مرتجع مبيعات (POS)', true, MasterSemanticColor.amber),
  transferIn('تحويل وارد', true, MasterSemanticColor.indigo),
  transferOut('تحويل صادر', false, MasterSemanticColor.indigo),
  wasteAdjustment('تسوية هالك / تالف', false, MasterSemanticColor.rose),
  stocktakeAdjustment('تسوية جردية', true, MasterSemanticColor.teal);

  const StockMovementType(this.labelAr, this.isInboundDefault, this.colorKey);
  final String labelAr;
  final bool isInboundDefault;
  final MasterSemanticColor colorKey;
}

/// Source document family used for opening Quick Peek drawers on row tap.
enum StockMovementSourceKind {
  grn,
  purchaseInvoice,
  purchaseReturn,
  posTransaction,
  warehouseTransfer,
  wasteAdjustment,
  stocktake,
  adjustment,
}

/// Immutable, JSON-ready chronological stock movement record normalized to base pieces.
@immutable
class StockMovementEntry {
  const StockMovementEntry({
    required this.id,
    required this.timestamp,
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.warehouseId,
    required this.warehouseName,
    required this.type,
    required this.directionLabel,
    required this.sourceKind,
    required this.docId,
    required this.docCode,
    required this.counterpartyName,
    required this.unitName,
    required this.qtyIn,
    required this.qtyOut,
    required this.unitCostOrPrice,
    required this.movementValue,
    this.balanceBefore = 0.0,
    this.balanceAfter = 0.0,
    this.notes = '',
    this.batchOrRef = '',
  });

  final String id;
  final DateTime timestamp;
  final String productId;
  final String productCode;
  final String productName;
  final String warehouseId;
  final String warehouseName;
  final StockMovementType type;
  final String directionLabel; // 'وارد' or 'منصرف'
  final StockMovementSourceKind sourceKind;
  final String docId;
  final String docCode;
  final String counterpartyName;
  final String unitName;
  final double qtyIn;
  final double qtyOut;
  final double unitCostOrPrice;
  final double movementValue;
  final double balanceBefore;
  final double balanceAfter;
  final String notes;
  final String batchOrRef;

  bool get isInbound => qtyIn > 0 && qtyOut <= 0;
  double get signedQtyDelta => qtyIn - qtyOut;

  StockMovementEntry copyWith({
    double? balanceBefore,
    double? balanceAfter,
  }) {
    return StockMovementEntry(
      id: id,
      timestamp: timestamp,
      productId: productId,
      productCode: productCode,
      productName: productName,
      warehouseId: warehouseId,
      warehouseName: warehouseName,
      type: type,
      directionLabel: directionLabel,
      sourceKind: sourceKind,
      docId: docId,
      docCode: docCode,
      counterpartyName: counterpartyName,
      unitName: unitName,
      qtyIn: qtyIn,
      qtyOut: qtyOut,
      unitCostOrPrice: unitCostOrPrice,
      movementValue: movementValue,
      balanceBefore: balanceBefore ?? this.balanceBefore,
      balanceAfter: balanceAfter ?? this.balanceAfter,
      notes: notes,
      batchOrRef: batchOrRef,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'productId': productId,
        'productCode': productCode,
        'productName': productName,
        'warehouseId': warehouseId,
        'warehouseName': warehouseName,
        'type': type.name,
        'directionLabel': directionLabel,
        'sourceKind': sourceKind.name,
        'docId': docId,
        'docCode': docCode,
        'counterpartyName': counterpartyName,
        'unitName': unitName,
        'qtyIn': qtyIn,
        'qtyOut': qtyOut,
        'unitCostOrPrice': unitCostOrPrice,
        'movementValue': movementValue,
        'balanceBefore': balanceBefore,
        'balanceAfter': balanceAfter,
        'notes': notes,
        'batchOrRef': batchOrRef,
      };

  factory StockMovementEntry.fromJson(Map<String, dynamic> json) {
    return StockMovementEntry(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      productId: json['productId'] as String,
      productCode: json['productCode'] as String,
      productName: json['productName'] as String,
      warehouseId: json['warehouseId'] as String,
      warehouseName: json['warehouseName'] as String,
      type: StockMovementType.values.byName(json['type'] as String),
      directionLabel: json['directionLabel'] as String,
      sourceKind:
          StockMovementSourceKind.values.byName(json['sourceKind'] as String),
      docId: json['docId'] as String,
      docCode: json['docCode'] as String,
      counterpartyName: json['counterpartyName'] as String,
      unitName: json['unitName'] as String,
      qtyIn: (json['qtyIn'] as num).toDouble(),
      qtyOut: (json['qtyOut'] as num).toDouble(),
      unitCostOrPrice: (json['unitCostOrPrice'] as num).toDouble(),
      movementValue: (json['movementValue'] as num).toDouble(),
      balanceBefore: (json['balanceBefore'] as num?)?.toDouble() ?? 0.0,
      balanceAfter: (json['balanceAfter'] as num?)?.toDouble() ?? 0.0,
      notes: json['notes'] as String? ?? '',
      batchOrRef: json['batchOrRef'] as String? ?? '',
    );
  }
}

/// Complete reconciled ledger card output for a single product & warehouse slice.
@immutable
class ItemMovementCardResult {
  const ItemMovementCardResult({
    required this.product,
    required this.openingBalance,
    required this.totalIn,
    required this.totalOut,
    required this.closingBalance,
    required this.currentLiveStock,
    required this.closingCostValue,
    required this.entries,
  });

  final WatadProduct product;
  final double openingBalance;
  final double totalIn;
  final double totalOut;
  final double closingBalance;
  final double currentLiveStock;
  final double closingCostValue;
  final List<StockMovementEntry> entries;

  double get netChange => totalIn - totalOut;
}

/// Pure chronological Stock Movement Ledger Engine unifying GRNs, Direct PIs,
/// Purchase Returns, POS Sales, POS Returns, and future Phase 7 adjustments with
/// strict zero-double-counting and live-balance mathematical reconciliation.
abstract final class StockLedgerEngine {
  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static ItemMovementCardResult buildItemMovementCard({
    required WatadProduct product,
    required List<GoodsReceiptNote> goodsReceipts,
    required List<PurchaseInvoice> purchaseInvoices,
    required List<PurchaseReturn> purchaseReturns,
    required List<PosTransaction> posTransactions,
    required List<WatadWarehouse> warehouses,
    required List<WatadUnit> units,
    List<WarehouseTransfer> warehouseTransfers = const [],
    List<WasteAdjustment> wasteAdjustments = const [],
    List<StocktakeSession> stocktakes = const [],
    String? warehouseId,
    DateTime? startDate,
    DateTime? endDate,
    List<StockMovementEntry> extraMovements = const [],
  }) {
    final whNameById = {for (final w in warehouses) w.id: w.name};
    final unitNameById = {for (final u in units) u.id: u.nameAr};
    final baseUnitName = unitNameById[product.baseUnit.unitId] ?? 'قطعة';

    final rawEntries = <StockMovementEntry>[];

    // Index all non-draft, non-cancelled GRNs first so direct PIs never double-count.
    final grnCodes = <String>{};
    final grnLineIds = <String>{};
    final coveredInvoiceIds = <String>{};
    final coveredInvoiceCodes = <String>{};

    for (final grn in goodsReceipts) {
      if (grn.status == GoodsReceiptStatus.draft ||
          grn.status == GoodsReceiptStatus.cancelled) {
        continue;
      }
      grnCodes.add(grn.code);
      coveredInvoiceIds.addAll(grn.linkedInvoiceIds);
      coveredInvoiceCodes.addAll(grn.linkedInvoiceCodes);
      for (final l in grn.lines) {
        grnLineIds.add(l.lineId);
      }

      if (warehouseId != null && grn.warehouseId != warehouseId) continue;
      final whName = whNameById[grn.warehouseId] ?? grn.warehouseNameSnapshot;
      final ts = grn.postedAt ?? grn.receiptDate;

      for (final line in grn.lines) {
        if (line.productId != product.id) continue;
        final acceptedPieces = line.totalAcceptedBasePieces;
        if (acceptedPieces <= 0.0001) continue;

        final lineTotal = line.provisionalLineTotal;
        final pieceCost = acceptedPieces > 0 ? (lineTotal / acceptedPieces) : 0.0;

        final refParts = <String>[
          if (grn.deliveryNoteNumber != null &&
              grn.deliveryNoteNumber!.trim().isNotEmpty)
            grn.deliveryNoteNumber!.trim(),
          if (line.batchNumber != null && line.batchNumber!.trim().isNotEmpty)
            'تشغيلة ${line.batchNumber!.trim()}',
          if (line.expiryDate != null) 'صلاحية ${_fmtDate(line.expiryDate!)}',
        ];
        final noteParts = <String>[
          if (line.conversionFactor > 1) 'وحدة التوريد: ${line.unitName}',
          if (line.bonusQty > 0)
            'شامل بونص ${line.bonusQty % 1 == 0 ? line.bonusQty.toInt() : line.bonusQty}',
          if (line.rejectedQty > 0)
            'مستبعد مرفوض: ${line.rejectedQty % 1 == 0 ? line.rejectedQty.toInt() : line.rejectedQty}',
          if (line.lineNote != null && line.lineNote!.trim().isNotEmpty)
            line.lineNote!.trim(),
          if (noteHasValue(grn.notes)) grn.notes.trim(),
        ];

        rawEntries.add(
          StockMovementEntry(
            id: 'mov_grn_${grn.id}_${line.lineId}',
            timestamp: ts,
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            warehouseId: grn.warehouseId,
            warehouseName: whName,
            type: StockMovementType.goodsReceipt,
            directionLabel: 'وارد',
            sourceKind: StockMovementSourceKind.grn,
            docId: grn.id,
            docCode: grn.code,
            counterpartyName: grn.supplierNameSnapshot,
            unitName: baseUnitName,
            qtyIn: acceptedPieces,
            qtyOut: 0.0,
            unitCostOrPrice: pieceCost,
            movementValue: lineTotal,
            notes: noteParts.join(' • '),
            batchOrRef: refParts.join(' | '),
          ),
        );
      }
    }

    // 2. Direct Purchase Invoices ONLY (exclude GRN-covered invoices & lines)
    for (final inv in purchaseInvoices) {
      if (inv.status != PurchaseInvoiceStatus.posted) continue;
      if (coveredInvoiceIds.contains(inv.id) ||
          coveredInvoiceCodes.contains(inv.code) ||
          (inv.autoGrnCode != null && grnCodes.contains(inv.autoGrnCode))) {
        continue;
      }
      if (warehouseId != null && inv.warehouseId != warehouseId) continue;

      final whName = whNameById[inv.warehouseId] ?? inv.warehouseNameSnapshot;
      final ts = inv.postedAt ?? inv.invoiceDate;

      for (final line in inv.lines) {
        if (line.productId != product.id) continue;
        if (line.isBackedByGrn) continue;
        if (line.sourceGrnLineId != null &&
            grnLineIds.contains(line.sourceGrnLineId)) {
          continue;
        }
        final basePieces = line.totalBasePieces;
        if (basePieces <= 0.0001) continue;

        final netTotal =
            PurchaseInvoiceEngine.computeProRataLineNetTotal(inv, line);
        final pieceCost = basePieces > 0 ? (netTotal / basePieces) : 0.0;

        final refParts = <String>[
          if (inv.supplierInvoiceNumber != null &&
              inv.supplierInvoiceNumber!.trim().isNotEmpty)
            'ورقية ${inv.supplierInvoiceNumber!.trim()}',
          if (inv.autoGrnCode != null && inv.autoGrnCode!.isNotEmpty)
            inv.autoGrnCode!,
          if (line.expiryDate != null) 'صلاحية ${_fmtDate(line.expiryDate!)}',
        ];
        final noteParts = <String>[
          if (line.conversionFactor > 1) 'وحدة الشراء: ${line.unitName}',
          if (line.bonusQty > 0)
            'شامل بونص ${line.bonusQty % 1 == 0 ? line.bonusQty.toInt() : line.bonusQty}',
          if (noteHasValue(inv.notes)) inv.notes.trim(),
        ];

        rawEntries.add(
          StockMovementEntry(
            id: 'mov_pi_${inv.id}_${line.lineId}',
            timestamp: ts,
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            warehouseId: inv.warehouseId,
            warehouseName: whName,
            type: StockMovementType.directPurchaseInvoice,
            directionLabel: 'وارد',
            sourceKind: StockMovementSourceKind.purchaseInvoice,
            docId: inv.id,
            docCode: inv.code,
            counterpartyName: inv.supplierNameSnapshot,
            unitName: baseUnitName,
            qtyIn: basePieces,
            qtyOut: 0.0,
            unitCostOrPrice: pieceCost,
            movementValue: netTotal,
            notes: noteParts.join(' • '),
            batchOrRef: refParts.join(' | '),
          ),
        );
      }
    }

    // 3. Posted Supplier Purchase Returns (OUT)
    for (final ret in purchaseReturns) {
      if (ret.status != PurchaseReturnStatus.posted) continue;
      if (warehouseId != null && ret.warehouseId != warehouseId) continue;

      final whName = whNameById[ret.warehouseId] ?? ret.warehouseNameSnapshot;
      final ts = ret.postedAt ?? ret.returnDate;

      for (final line in ret.lines) {
        if (line.productId != product.id) continue;
        final outPieces = line.totalBasePieces;
        if (outPieces <= 0.0001) continue;

        final lineNet = line.lineNetTotal;
        final pieceCost = outPieces > 0 ? (lineNet / outPieces) : 0.0;

        final refParts = <String>[
          if (ret.linkedInvoiceCode != null &&
              ret.linkedInvoiceCode!.trim().isNotEmpty)
            'عن فاتورة ${ret.linkedInvoiceCode!.trim()}',
          if (ret.supplierCreditNoteNumber != null &&
              ret.supplierCreditNoteNumber!.trim().isNotEmpty)
            'إشعار ${ret.supplierCreditNoteNumber!.trim()}',
        ];
        final noteParts = <String>[
          line.reason.labelAr,
          if (line.conversionFactor > 1) 'وحدة الإرجاع: ${line.unitName}',
          if (noteHasValue(ret.notes)) ret.notes.trim(),
        ];

        rawEntries.add(
          StockMovementEntry(
            id: 'mov_pr_${ret.id}_${line.lineId}',
            timestamp: ts,
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            warehouseId: ret.warehouseId,
            warehouseName: whName,
            type: StockMovementType.purchaseReturn,
            directionLabel: 'منصرف',
            sourceKind: StockMovementSourceKind.purchaseReturn,
            docId: ret.id,
            docCode: ret.code,
            counterpartyName: ret.supplierNameSnapshot,
            unitName: baseUnitName,
            qtyIn: 0.0,
            qtyOut: outPieces,
            unitCostOrPrice: pieceCost,
            movementValue: lineNet,
            notes: noteParts.join(' • '),
            batchOrRef: refParts.join(' | '),
          ),
        );
      }
    }

    // 4. POS Sales (OUT) & POS Returns (IN)
    for (final tx in posTransactions) {
      if (warehouseId != null && tx.warehouseId != warehouseId) continue;
      final whName = whNameById[tx.warehouseId] ?? tx.warehouseId;
      final isSale = tx.mode == PosMode.sale;

      for (final line in tx.lines) {
        if (line.productId != product.id) continue;
        final basePieces = line.qty * line.conversionFactor;
        if (basePieces <= 0.0001) continue;

        final lineTotal = line.netLineTotal;
        final piecePrice = basePieces > 0 ? (lineTotal / basePieces) : 0.0;
        final counterparty = tx.customerName.trim().isNotEmpty
            ? '${tx.customerName.trim()} (${tx.cashierName})'
            : tx.cashierName;

        final refParts = <String>[
          if (tx.linkedSaleReceiptCode != null &&
              tx.linkedSaleReceiptCode!.trim().isNotEmpty)
            'مرجع ${tx.linkedSaleReceiptCode!.trim()}',
          tx.paymentMethod.labelAr,
        ];
        final noteParts = <String>[
          if (line.conversionFactor > 1) 'وحدة الكاشير: ${line.unitName}',
          if (line.promoCampaignCode != null) 'عرض ${line.promoCampaignCode}',
          if (tx.returnReason != null && tx.returnReason!.trim().isNotEmpty)
            tx.returnReason!.trim(),
        ];

        rawEntries.add(
          StockMovementEntry(
            id: 'mov_pos_${tx.id}_${line.lineId}',
            timestamp: tx.timestamp,
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            warehouseId: tx.warehouseId,
            warehouseName: whName,
            type: isSale
                ? StockMovementType.posSale
                : StockMovementType.posReturn,
            directionLabel: isSale ? 'منصرف' : 'وارد',
            sourceKind: StockMovementSourceKind.posTransaction,
            docId: tx.id,
            docCode: tx.code,
            counterpartyName: counterparty,
            unitName: baseUnitName,
            qtyIn: isSale ? 0.0 : basePieces,
            qtyOut: isSale ? basePieces : 0.0,
            unitCostOrPrice: piecePrice,
            movementValue: lineTotal,
            notes: noteParts.join(' • '),
            batchOrRef: refParts.join(' | '),
          ),
        );
      }
    }

    // 5. Posted Inter-Warehouse Transfers (Out from source / In to destination)
    for (final trn in warehouseTransfers) {
      if (trn.status != WarehouseTransferStatus.posted) continue;
      final ts = trn.postedAt ?? trn.transferDate;
      final srcWhName =
          whNameById[trn.sourceWarehouseId] ?? trn.sourceWarehouseName;
      final dstWhName =
          whNameById[trn.destinationWarehouseId] ?? trn.destinationWarehouseName;

      for (final line in trn.lines) {
        if (line.productId != product.id || line.quantity <= 0.0001) continue;
        final unitCost = line.unitCostSnapshot;
        final lineVal = line.lineCostTotal;
        final refStr = trn.referenceNumber ?? '';
        final noteStr = [
          if (line.lineNotes != null && line.lineNotes!.trim().isNotEmpty)
            line.lineNotes!.trim(),
          if (noteHasValue(trn.notes)) trn.notes!.trim(),
        ].join(' • ');

        if (warehouseId == null || trn.sourceWarehouseId == warehouseId) {
          rawEntries.add(
            StockMovementEntry(
              id: 'mov_trn_out_${trn.id}_${line.id}',
              timestamp: ts,
              productId: product.id,
              productCode: product.itemCode,
              productName: product.nameAr,
              warehouseId: trn.sourceWarehouseId,
              warehouseName: srcWhName,
              type: StockMovementType.transferOut,
              directionLabel: 'منصرف',
              sourceKind: StockMovementSourceKind.warehouseTransfer,
              docId: trn.id,
              docCode: trn.code,
              counterpartyName: 'إلى: $dstWhName',
              unitName: baseUnitName,
              qtyIn: 0.0,
              qtyOut: line.quantity,
              unitCostOrPrice: unitCost,
              movementValue: lineVal,
              notes: noteStr,
              batchOrRef: refStr,
            ),
          );
        }

        if (warehouseId == null || trn.destinationWarehouseId == warehouseId) {
          rawEntries.add(
            StockMovementEntry(
              id: 'mov_trn_in_${trn.id}_${line.id}',
              timestamp: ts,
              productId: product.id,
              productCode: product.itemCode,
              productName: product.nameAr,
              warehouseId: trn.destinationWarehouseId,
              warehouseName: dstWhName,
              type: StockMovementType.transferIn,
              directionLabel: 'وارد',
              sourceKind: StockMovementSourceKind.warehouseTransfer,
              docId: trn.id,
              docCode: trn.code,
              counterpartyName: 'من: $srcWhName',
              unitName: baseUnitName,
              qtyIn: line.quantity,
              qtyOut: 0.0,
              unitCostOrPrice: unitCost,
              movementValue: lineVal,
              notes: noteStr,
              batchOrRef: refStr,
            ),
          );
        }
      }
    }

    // 6. Posted Waste / Damage Adjustments (OUT)
    for (final wst in wasteAdjustments) {
      if (wst.status != WasteAdjustmentStatus.posted) continue;
      if (warehouseId != null && wst.warehouseId != warehouseId) continue;
      final ts = wst.postedAt ?? wst.adjustmentDate;
      final whName = whNameById[wst.warehouseId] ?? wst.warehouseName;

      for (final line in wst.lines) {
        if (line.productId != product.id || line.quantity <= 0.0001) continue;
        final refParts = <String>[
          if (line.batchNumber != null && line.batchNumber!.trim().isNotEmpty)
            'تشغيلة ${line.batchNumber!.trim()}',
          if (line.expiryDate != null) 'صلاحية ${_fmtDate(line.expiryDate!)}',
        ];
        final noteStr = [
          if (line.lineNotes != null && line.lineNotes!.trim().isNotEmpty)
            line.lineNotes!.trim(),
          if (noteHasValue(wst.notes)) wst.notes!.trim(),
        ].join(' • ');

        rawEntries.add(
          StockMovementEntry(
            id: 'mov_wst_${wst.id}_${line.id}',
            timestamp: ts,
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            warehouseId: wst.warehouseId,
            warehouseName: whName,
            type: StockMovementType.wasteAdjustment,
            directionLabel: 'منصرف',
            sourceKind: StockMovementSourceKind.wasteAdjustment,
            docId: wst.id,
            docCode: wst.code,
            counterpartyName: line.reason.arabicLabel,
            unitName: baseUnitName,
            qtyIn: 0.0,
            qtyOut: line.quantity,
            unitCostOrPrice: line.unitCostSnapshot,
            movementValue: line.lineCostTotal,
            notes: noteStr,
            batchOrRef: refParts.join(' | '),
          ),
        );
      }
    }

    // 7. Posted Stocktake Adjustments (Surplus IN / Shortage OUT)
    for (final stk in stocktakes) {
      if (stk.status != StocktakeStatus.posted) continue;
      if (warehouseId != null && stk.warehouseId != warehouseId) continue;
      final ts = stk.postedAt ?? stk.sessionDate;
      final whName = whNameById[stk.warehouseId] ?? stk.warehouseName;

      for (final line in stk.lines) {
        if (line.productId != product.id || !line.isCounted) continue;
        final v = line.varianceQty;
        if (v.abs() <= 0.0001) continue;
        final isSurplus = v > 0;
        final noteStr = [
          'دفتري: ${line.systemQtySnapshot % 1 == 0 ? line.systemQtySnapshot.toInt() : line.systemQtySnapshot} • فعلي: ${line.countedQty % 1 == 0 ? line.countedQty.toInt() : line.countedQty}',
          if (line.lineNotes != null && line.lineNotes!.trim().isNotEmpty)
            line.lineNotes!.trim(),
          if (noteHasValue(stk.notes)) stk.notes!.trim(),
        ].join(' • ');

        rawEntries.add(
          StockMovementEntry(
            id: 'mov_stk_${stk.id}_${line.id}',
            timestamp: ts,
            productId: product.id,
            productCode: product.itemCode,
            productName: product.nameAr,
            warehouseId: stk.warehouseId,
            warehouseName: whName,
            type: StockMovementType.stocktakeAdjustment,
            directionLabel: isSurplus ? 'وارد' : 'منصرف',
            sourceKind: StockMovementSourceKind.stocktake,
            docId: stk.id,
            docCode: stk.code,
            counterpartyName:
                isSurplus ? 'تسوية جرد — زيادة' : 'تسوية جرد — عجز',
            unitName: baseUnitName,
            qtyIn: isSurplus ? v : 0.0,
            qtyOut: isSurplus ? 0.0 : v.abs(),
            unitCostOrPrice: line.unitCostSnapshot,
            movementValue: line.varianceCostValue.abs(),
            notes: noteStr,
            batchOrRef: stk.scopeLabel,
          ),
        );
      }
    }

    // 8. Extensible adjustments hook
    for (final ext in extraMovements) {
      if (ext.productId != product.id) continue;
      if (warehouseId != null && ext.warehouseId != warehouseId) continue;
      rawEntries.add(ext);
    }

    // Deterministic chronological sort
    rawEntries.sort((a, b) {
      final tCmp = a.timestamp.compareTo(b.timestamp);
      if (tCmp != 0) return tCmp;
      final cCmp = a.docCode.compareTo(b.docCode);
      if (cCmp != 0) return cCmp;
      return a.id.compareTo(b.id);
    });

    // Live stock calculation for the selected scope (single warehouse or consolidated)
    final double currentLiveStock;
    if (warehouseId != null) {
      var whQty = 0.0;
      for (final ws in product.warehouseStocks) {
        if (ws.warehouseId == warehouseId) {
          whQty += ws.currentQty;
        }
      }
      currentLiveStock = whQty;
    } else {
      currentLiveStock = product.totalStock;
    }

    final totalRecordedNet = rawEntries.fold<double>(
      0.0,
      (s, e) => s + e.signedQtyDelta,
    );
    final baseStock = currentLiveStock - totalRecordedNet;

    // Walk chronologically to assign exact running balances before & after each move
    final withBalances = <StockMovementEntry>[];
    var running = baseStock;
    for (final e in rawEntries) {
      final before = running;
      final after = before + e.signedQtyDelta;
      withBalances.add(e.copyWith(balanceBefore: before, balanceAfter: after));
      running = after;
    }

    // Slice to [startDate, endDate] while deriving exact openingBalance at startDate
    final startDay = startDate != null
        ? DateTime(startDate.year, startDate.month, startDate.day)
        : null;
    final endCutoff = endDate != null
        ? DateTime(
            endDate.year,
            endDate.month,
            endDate.day,
            23,
            59,
            59,
            999,
          )
        : null;

    var openingBalance = baseStock;
    final filtered = <StockMovementEntry>[];
    var totalIn = 0.0;
    var totalOut = 0.0;

    for (final e in withBalances) {
      if (startDay != null && e.timestamp.isBefore(startDay)) {
        openingBalance += e.signedQtyDelta;
        continue;
      }
      if (endCutoff != null && e.timestamp.isAfter(endCutoff)) {
        continue;
      }
      filtered.add(e);
      totalIn += e.qtyIn;
      totalOut += e.qtyOut;
    }

    final closingBalance = openingBalance + totalIn - totalOut;
    final closingCostValue =
        math.max(0.0, closingBalance) * product.averageCost;

    return ItemMovementCardResult(
      product: product,
      openingBalance: openingBalance,
      totalIn: totalIn,
      totalOut: totalOut,
      closingBalance: closingBalance,
      currentLiveStock: currentLiveStock,
      closingCostValue: closingCostValue,
      entries: List.unmodifiable(filtered),
    );
  }

  static bool noteHasValue(String? n) => n != null && n.trim().isNotEmpty;
}
