import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../auth/state/auth_controller.dart';
import '../../master_data/providers/units_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../promotions/engine/promotion_pricing_engine.dart';
import '../../promotions/models/promotion_models.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../models/pos_models.dart';
import '../theme/pos_theme_presets.dart';

class PosThemePresetNotifier extends Notifier<PosThemePreset> {
  @override
  PosThemePreset build() => PosThemePreset.watadBlue;

  void setPreset(PosThemePreset preset) => state = preset;
}

final posThemePresetProvider =
    NotifierProvider<PosThemePresetNotifier, PosThemePreset>(
  PosThemePresetNotifier.new,
);

class PosShiftsNotifier extends Notifier<List<PosShift>> {
  int _nextShiftNumber = 2;

  @override
  List<PosShift> build() {
    final now = DateTime.now();
    final todayMorning = DateTime(now.year, now.month, now.day, 8, 30);
    final shiftStart = todayMorning.isBefore(now)
        ? todayMorning
        : now.subtract(const Duration(hours: 6));
    final shiftEnd = shiftStart.add(const Duration(hours: 5));
    return [
      PosShift(
        id: 'shift_seed_1',
        shiftNumber: 1,
        cashierUserId: 'u_cashier_1',
        cashierName: 'محمود حسن',
        terminalName: 'كاشير 1 — الصالة الرئيسية',
        warehouseId: 'wh_1',
        warehouseName: 'صالة العرض الرئيسية',
        openedAt: shiftStart,
        closedAt: shiftEnd.isBefore(now) ? shiftEnd : now,
        status: PosShiftStatus.closed,
        openingFloat: 500.0,
        totalCashSales: 14250.0,
        totalCardSales: 4820.0,
        totalCreditSales: 650.0,
        totalCashReturns: 310.0,
        salesCount: 64,
        returnsCount: 3,
        actualClosingCash: 14440.0,
        closingNotes: 'تقفيل الوردية الصباحية بدون فروقات',
      ),
    ];
  }

  PosShift openShift({
    required double openingFloat,
    required String warehouseId,
    required String warehouseName,
    String? terminalName,
  }) {
    final user = ref.read(authControllerProvider).currentUser;
    final actorId = user?.id ?? 'u_admin';
    final actorName = user?.fullName ?? 'طارق إبراهيم';
    final num = _nextShiftNumber++;
    final shift = PosShift(
      id: 'shift_${DateTime.now().microsecondsSinceEpoch}_$num',
      shiftNumber: num,
      cashierUserId: actorId,
      cashierName: actorName,
      terminalName: (terminalName != null && terminalName.trim().isNotEmpty)
          ? terminalName.trim()
          : 'كاشير 1 — الصالة الرئيسية',
      warehouseId: warehouseId,
      warehouseName: warehouseName,
      openedAt: DateTime.now(),
      status: PosShiftStatus.open,
      openingFloat: math.max(0.0, openingFloat),
    );
    state = [shift, ...state];

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.pos,
          action: AuditAction.created,
          severity: AuditSeverity.info,
          entityType: 'pos_shift',
          entityId: shift.id,
          entityCode: shift.code,
          entityTitle: 'وردية ${shift.code} - $actorName',
          summaryAr:
              'فتح وردية جديدة ${shift.code} بعهدة افتتاحية ${WatadProduct.formatNumber(shift.openingFloat)} ج.م ($warehouseName)',
        );
    return shift;
  }

  PosShift? closeShift({
    required String shiftId,
    required double actualClosingCash,
    String? closingNotes,
  }) {
    final idx = state.indexWhere((s) => s.id == shiftId);
    if (idx < 0) return null;
    final current = state[idx];
    if (current.status == PosShiftStatus.closed) return current;

    final closed = current.copyWith(
      status: PosShiftStatus.closed,
      closedAt: DateTime.now(),
      actualClosingCash: math.max(0.0, actualClosingCash),
      closingNotes:
          closingNotes?.trim().isEmpty ?? true ? null : closingNotes!.trim(),
    );
    state = [
      for (final s in state)
        if (s.id == shiftId) closed else s,
    ];

    final variance = closed.cashVariance ?? 0.0;
    final absVar = variance.abs();
    final severity = absVar > 10.0
        ? AuditSeverity.critical
        : (absVar > 1.0 ? AuditSeverity.warning : AuditSeverity.info);
    final varLabel = absVar <= 0.01
        ? 'مطابق تماماً'
        : (variance > 0
            ? 'زيادة +${WatadProduct.formatNumber(variance)} ج.م'
            : 'عجز ${WatadProduct.formatNumber(variance)} ج.م');

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.pos,
          action: AuditAction.statusChanged,
          severity: severity,
          entityType: 'pos_shift',
          entityId: closed.id,
          entityCode: closed.code,
          entityTitle: 'وردية ${closed.code} - ${closed.cashierName}',
          summaryAr:
              'إغلاق الوردية ${closed.code} • المتوقع ${WatadProduct.formatNumber(closed.expectedDrawerCash)} ج.م • الفعلي ${WatadProduct.formatNumber(closed.actualClosingCash!)} ج.م ($varLabel)',
          note: closed.closingNotes,
        );
    return closed;
  }

  void recordTransactionImpact({
    required String shiftId,
    required PosTransaction tx,
  }) {
    state = [
      for (final s in state)
        if (s.id == shiftId)
          tx.mode == PosMode.sale
              ? s.copyWith(
                  salesCount: s.salesCount + 1,
                  totalCashSales: s.totalCashSales + tx.cashAmount,
                  totalCardSales: s.totalCardSales + tx.cardAmount,
                  totalCreditSales: s.totalCreditSales + tx.creditAmount,
                )
              : s.copyWith(
                  returnsCount: s.returnsCount + 1,
                  totalCashReturns: tx.paymentMethod == PosPaymentMethod.credit
                      ? s.totalCashReturns
                      : s.totalCashReturns + tx.cashAmount,
                )
        else
          s,
    ];
  }
}

final posShiftsProvider = NotifierProvider<PosShiftsNotifier, List<PosShift>>(
  PosShiftsNotifier.new,
);

final activeShiftProvider = Provider<PosShift?>((ref) {
  final shifts = ref.watch(posShiftsProvider);
  for (final s in shifts) {
    if (s.status == PosShiftStatus.open) return s;
  }
  return null;
});

class PosTransactionsNotifier extends Notifier<List<PosTransaction>> {
  int _saleSeq = 7;
  int _returnSeq = 2;

  @override
  List<PosTransaction> build() {
    final products = ref.read(productsProvider).products;
    final partners = ref.read(partnersProvider);
    final units = ref.read(unitsProvider);

    if (products.isEmpty) {
      _saleSeq = 1;
      _returnSeq = 1;
      return const [];
    }

    String unitNameFor(String unitId) {
      for (final u in units) {
        if (u.id == unitId) return u.nameAr;
      }
      return unitId;
    }

    PosCartLine makeLine(int idx, double qty, String lineId) {
      final p = products[idx % products.length];
      final u = p.baseUnit;
      final price = p.effectiveSalePrice(u);
      return PosCartLine(
        lineId: lineId,
        productId: p.id,
        productCode: p.itemCode,
        productName: p.nameAr,
        barcodeScanned:
            u.barcodes.isNotEmpty ? u.barcodes.first.barcode : p.itemCode,
        unitId: u.unitId,
        unitName: unitNameFor(u.unitId),
        conversionFactor: u.conversionFactor,
        qty: qty,
        unitPrice: price,
        originalCatalogPrice: price,
        costSnapshot: p.lastNetCost > 0 ? p.lastNetCost : p.averageCost,
      );
    }

    final customers = partners.where((p) => p.isCustomer).toList();
    final cust1 = customers.isNotEmpty ? customers[0] : null;
    final cust2 = customers.length > 1 ? customers[1] : cust1;

    final now = DateTime.now();

    PosTransaction buildSale({
      required int seq,
      required Duration ago,
      required String cashier,
      required PosPaymentMethod method,
      required List<PosCartLine> lines,
      String? customerId,
      String? customerName,
      double discount = 0,
      double cashPart = 0,
      double cardPart = 0,
      double tenderedOverride = 0,
      Map<String, double> returnedMap = const {},
    }) {
      final sub = lines.fold(0.0, (s, l) => s + l.netLineTotal);
      final net = math.max(0.0, sub - discount);
      final cAmt = method == PosPaymentMethod.cash
          ? net
          : (method == PosPaymentMethod.mixed ? cashPart : 0.0);
      final vAmt = method == PosPaymentMethod.card
          ? net
          : (method == PosPaymentMethod.mixed ? cardPart : 0.0);
      final crAmt = method == PosPaymentMethod.credit ? net : 0.0;
      final tendered = tenderedOverride > 0 ? tenderedOverride : net;
      final todayFloor = DateTime(now.year, now.month, now.day, 0, 1);
      final rawTs = now.subtract(ago);
      final ts = rawTs.isBefore(todayFloor)
          ? todayFloor.add(Duration(minutes: math.max(1, 50 - seq * 6)))
          : rawTs;
      return PosTransaction(
        id: 'postx_seed_$seq',
        sequenceNumber: seq,
        shiftId: 'shift_seed_1',
        mode: PosMode.sale,
        timestamp: ts,
        cashierName: cashier,
        warehouseId: 'wh_1',
        customerId: customerId,
        customerName: customerName ?? 'عميل نقدي (عابر)',
        paymentMethod: method,
        lines: lines,
        subtotal: sub,
        discountAmount: discount,
        netTotal: net,
        amountTendered: tendered,
        changeGiven: math.max(0.0, tendered - net),
        cashAmount: cAmt,
        cardAmount: vAmt,
        creditAmount: crAmt,
        returnedQtyByLineId: returnedMap,
      );
    }

    final sale1 = buildSale(
      seq: 1,
      ago: const Duration(hours: 4, minutes: 20),
      cashier: 'محمود حسن',
      method: PosPaymentMethod.cash,
      lines: [
        makeLine(0, 2, 'seed_l1_1'),
        makeLine(1, 3, 'seed_l1_2'),
      ],
      tenderedOverride: 400,
    );
    final sale2 = buildSale(
      seq: 2,
      ago: const Duration(hours: 3, minutes: 45),
      cashier: 'محمود حسن',
      method: PosPaymentMethod.card,
      lines: [
        makeLine(2, 1, 'seed_l2_1'),
        makeLine(3, 2, 'seed_l2_2'),
        makeLine(4, 2, 'seed_l2_3'),
      ],
    );
    final sale3Lines = [
      makeLine(0, 3, 'seed_l3_1'),
      makeLine(5, 2, 'seed_l3_2'),
    ];
    final sale3Sub = sale3Lines.fold(0.0, (s, l) => s + l.netLineTotal);
    final sale3Cash = (sale3Sub * 0.4).roundToDouble();
    final sale3 = buildSale(
      seq: 3,
      ago: const Duration(hours: 2, minutes: 55),
      cashier: 'محمود حسن',
      method: PosPaymentMethod.mixed,
      lines: sale3Lines,
      cashPart: sale3Cash,
      cardPart: math.max(0.0, sale3Sub - sale3Cash),
      returnedMap: {'seed_l3_2': 1},
    );
    final sale4 = buildSale(
      seq: 4,
      ago: const Duration(hours: 2, minutes: 10),
      cashier: 'طارق إبراهيم',
      method: PosPaymentMethod.credit,
      customerId: cust1?.id,
      customerName: cust1?.nameAr ?? 'سوبر ماركت البركة — عميل آجل',
      lines: [
        makeLine(1, 4, 'seed_l4_1'),
        makeLine(6, 2, 'seed_l4_2'),
      ],
    );
    final sale5 = buildSale(
      seq: 5,
      ago: const Duration(hours: 1, minutes: 35),
      cashier: 'طارق إبراهيم',
      method: PosPaymentMethod.cash,
      lines: [
        makeLine(3, 1, 'seed_l5_1'),
        makeLine(7, 3, 'seed_l5_2'),
      ],
      tenderedOverride: 500,
    );
    final sale6 = buildSale(
      seq: 6,
      ago: const Duration(minutes: 42),
      cashier: 'محمود حسن',
      method: PosPaymentMethod.card,
      customerId: cust2?.id,
      customerName: cust2?.nameAr ?? 'عميل نقدي (عابر)',
      lines: [
        makeLine(2, 2, 'seed_l6_1'),
        makeLine(4, 1, 'seed_l6_2'),
      ],
    );

    final retSeedLine = sale3Lines[1].copyWith(
      lineId: 'seed_ret_l1',
      qty: 1,
      sourceReceiptLineId: 'seed_l3_2',
      maxReturnableQtySnapshot: 2,
    );
    final retRaw = now.subtract(const Duration(hours: 1, minutes: 10));
    final retFloor = DateTime(now.year, now.month, now.day, 0, 1);
    final retTs =
        retRaw.isBefore(retFloor) ? retFloor.add(const Duration(minutes: 20)) : retRaw;
    final ret1 = PosTransaction(
      id: 'postx_seed_ret_1',
      sequenceNumber: 1,
      shiftId: 'shift_seed_1',
      mode: PosMode.returnMode,
      timestamp: retTs,
      cashierName: 'محمود حسن',
      warehouseId: 'wh_1',
      customerName: 'عميل نقدي (عابر)',
      paymentMethod: PosPaymentMethod.cash,
      lines: [retSeedLine],
      subtotal: retSeedLine.netLineTotal,
      discountAmount: 0,
      netTotal: retSeedLine.netLineTotal,
      amountTendered: retSeedLine.netLineTotal,
      changeGiven: 0,
      cashAmount: retSeedLine.netLineTotal,
      returnReason: 'استبدال / تغيير رأي',
      linkedSaleReceiptId: sale3.id,
      linkedSaleReceiptCode: sale3.code,
    );

    return [sale6, ret1, sale5, sale4, sale3, sale2, sale1];
  }

  int nextSequence(PosMode mode) =>
      mode == PosMode.sale ? _saleSeq++ : _returnSeq++;

  void record(PosTransaction tx) {
    state = [tx, ...state];
  }

  void applyReturnQuantities({
    required String saleTxId,
    required List<PosCartLine> returnedLines,
  }) {
    state = [
      for (final tx in state)
        if (tx.id == saleTxId)
          tx.copyWith(
            returnedQtyByLineId: {
              ...tx.returnedQtyByLineId,
              for (final rl in returnedLines)
                if (rl.sourceReceiptLineId != null)
                  rl.sourceReceiptLineId!:
                      (tx.returnedQtyByLineId[rl.sourceReceiptLineId!] ?? 0) +
                          rl.qty,
            },
          )
        else
          tx,
    ];
  }
}

final posTransactionsProvider =
    NotifierProvider<PosTransactionsNotifier, List<PosTransaction>>(
  PosTransactionsNotifier.new,
);

@immutable
class PosSessionState {
  const PosSessionState({
    this.mode = PosMode.sale,
    this.saleCart = const PosActiveCart(),
    this.returnCart = const PosActiveCart(),
    this.autoFocusQtyAfterScan = false,
    this.heldCarts = const [],
    this.amountTendered = 0,
    this.mixedCashAmount = 0,
    this.mixedCardAmount = 0,
    this.paymentMethod = PosPaymentMethod.cash,
    this.lastCompletedTransaction,
  });

  final PosMode mode;
  final PosActiveCart saleCart;
  final PosActiveCart returnCart;
  final bool autoFocusQtyAfterScan;
  final List<PosHeldCart> heldCarts;
  final double amountTendered;
  final double mixedCashAmount;
  final double mixedCardAmount;
  final PosPaymentMethod paymentMethod;
  final PosTransaction? lastCompletedTransaction;

  PosActiveCart get activeCart =>
      mode == PosMode.sale ? saleCart : returnCart;

  double get cashChangeDue {
    final total = activeCart.netTotal;
    if (paymentMethod == PosPaymentMethod.cash) {
      return amountTendered - total;
    }
    if (paymentMethod == PosPaymentMethod.mixed) {
      return (mixedCashAmount + mixedCardAmount) - total;
    }
    return 0;
  }

  PosSessionState copyWith({
    PosMode? mode,
    PosActiveCart? saleCart,
    PosActiveCart? returnCart,
    bool? autoFocusQtyAfterScan,
    List<PosHeldCart>? heldCarts,
    double? amountTendered,
    double? mixedCashAmount,
    double? mixedCardAmount,
    PosPaymentMethod? paymentMethod,
    PosTransaction? lastCompletedTransaction,
    bool clearLastCompleted = false,
  }) {
    return PosSessionState(
      mode: mode ?? this.mode,
      saleCart: saleCart ?? this.saleCart,
      returnCart: returnCart ?? this.returnCart,
      autoFocusQtyAfterScan:
          autoFocusQtyAfterScan ?? this.autoFocusQtyAfterScan,
      heldCarts: heldCarts ?? this.heldCarts,
      amountTendered: amountTendered ?? this.amountTendered,
      mixedCashAmount: mixedCashAmount ?? this.mixedCashAmount,
      mixedCardAmount: mixedCardAmount ?? this.mixedCardAmount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      lastCompletedTransaction: clearLastCompleted
          ? null
          : (lastCompletedTransaction ?? this.lastCompletedTransaction),
    );
  }
}

class PosSessionNotifier extends Notifier<PosSessionState> {
  int _lineSeq = 1;
  int _heldSeq = 1;
  final List<PosActiveCart> _saleUndo = [];
  final List<PosActiveCart> _returnUndo = [];

  @override
  PosSessionState build() {
    ref.listen<Map<String, ActiveProductOffer>>(
      activeProductOffersProvider,
      (_, nextOffers) {
        if (state.saleCart.lines.isEmpty) return;
        final updatedLines = [
          for (final l in state.saleCart.lines)
            _applyPromoToSaleLine(l, nextOffers),
        ];
        state = state.copyWith(
          saleCart: state.saleCart.copyWith(lines: updatedLines),
        );
      },
    );
    return const PosSessionState();
  }

  PosCartLine _applyPromoToSaleLine(
    PosCartLine line,
    Map<String, ActiveProductOffer> offers,
  ) {
    if (line.isScaleItem ||
        line.sourceReceiptLineId != null ||
        (line.conversionFactor - 1.0).abs() > 0.001) {
      return line;
    }
    final offer = offers[line.productId];
    final eval = PromotionPricingEngine.evaluateCartLinePricing(
      regularUnitPrice: line.originalCatalogPrice,
      quantity: line.qty,
      offer: offer,
    );
    return line.copyWith(
      unitPrice: eval.effectiveUnitPrice,
      promoQtyApplied: eval.promoQtyApplied,
      regularQtyApplied: eval.regularQtyApplied,
      promoCampaignName: eval.campaignName,
      promoCampaignCode: eval.campaignCode,
      promoUnitPrice: eval.promoUnitPrice,
      promoSavings: eval.totalSavings,
      promoMinQtyMissing: eval.missingQtyForPromo,
      clearPromo: eval.campaignCode == null,
    );
  }

  List<PosActiveCart> _undoFor(PosMode mode) =>
      mode == PosMode.sale ? _saleUndo : _returnUndo;

  void _pushUndo(PosMode mode, PosActiveCart cart) {
    final stack = _undoFor(mode);
    stack.add(cart);
    if (stack.length > 25) stack.removeAt(0);
  }

  PosSessionState _withActiveCart(PosActiveCart next) {
    if (state.mode == PosMode.sale) {
      return state.copyWith(saleCart: next);
    }
    return state.copyWith(returnCart: next);
  }

  void toggleMode() {
    setMode(state.mode == PosMode.sale ? PosMode.returnMode : PosMode.sale);
  }

  void setMode(PosMode mode) {
    if (state.mode == mode) return;
    final targetCart = mode == PosMode.sale ? state.saleCart : state.returnCart;
    PosPaymentMethod nextPayment = state.paymentMethod;
    if (mode == PosMode.returnMode &&
        nextPayment != PosPaymentMethod.cash &&
        nextPayment != PosPaymentMethod.credit) {
      nextPayment = PosPaymentMethod.cash;
    }
    if (nextPayment == PosPaymentMethod.credit &&
        targetCart.customerId == null) {
      nextPayment = PosPaymentMethod.cash;
    }
    state = state.copyWith(
      mode: mode,
      amountTendered: 0,
      mixedCashAmount: 0,
      mixedCardAmount: 0,
      paymentMethod: nextPayment,
    );
  }

  void toggleAutoQtyAfterScan() {
    state = state.copyWith(
      autoFocusQtyAfterScan: !state.autoFocusQtyAfterScan,
    );
  }

  String _resolveUnitName(String unitId) {
    final units = ref.read(unitsProvider);
    for (final u in units) {
      if (u.id == unitId) return u.nameAr;
    }
    return unitId;
  }

  PosCartLine addOrIncrementProduct({
    required WatadProduct product,
    ProductUnitConfig? matchedUnit,
    String? flavorLabel,
    String? barcodeScanned,
    double qty = 1.0,
    double? overrideUnitPrice,
    bool isScaleItem = false,
  }) {
    final unit = matchedUnit ?? product.baseUnit;
    final activeOffers = state.mode == PosMode.sale
        ? ref.read(activeProductOffersProvider)
        : const <String, ActiveProductOffer>{};
    final hasCampaignOffer = activeOffers.containsKey(product.id) &&
        (unit.conversionFactor - 1.0).abs() <= 0.001;
    final regularPrice =
        hasCampaignOffer ? unit.salePrice : product.effectiveSalePrice(unit);
    final unitPrice = overrideUnitPrice ?? regularPrice;
    final cart = state.activeCart;
    _pushUndo(state.mode, cart);

    if (!isScaleItem && overrideUnitPrice == null) {
      final idx = cart.lines.indexWhere(
        (l) =>
            !l.isScaleItem &&
            l.productId == product.id &&
            l.unitId == unit.unitId &&
            l.flavorLabel == flavorLabel,
      );
      if (idx >= 0) {
        final existing = cart.lines[idx];
        final nextQty = existing.qty + qty;
        if (state.mode == PosMode.returnMode &&
            existing.maxReturnableQtySnapshot != null &&
            nextQty > existing.maxReturnableQtySnapshot! + 0.001) {
          return existing;
        }
        final rawUpdated = existing.copyWith(qty: nextQty);
        final updatedLine = state.mode == PosMode.sale
            ? _applyPromoToSaleLine(rawUpdated, activeOffers)
            : rawUpdated;
        final nextLines = [
          for (var i = 0; i < cart.lines.length; i++)
            if (i == idx) updatedLine else cart.lines[i],
        ];
        state = _withActiveCart(
          cart.copyWith(lines: nextLines, selectedLineId: updatedLine.lineId),
        ).copyWith(amountTendered: 0, mixedCashAmount: 0, mixedCardAmount: 0);
        return updatedLine;
      }
    }

    final costBase =
        product.lastNetCost > 0 ? product.lastNetCost : product.averageCost;
    final primaryBarcode = barcodeScanned ??
        (unit.barcodes.isNotEmpty ? unit.barcodes.first.barcode : null);
    final rawNewLine = PosCartLine(
      lineId: 'posl_${DateTime.now().microsecondsSinceEpoch}_${_lineSeq++}',
      productId: product.id,
      productCode: product.itemCode,
      productName: product.nameAr,
      barcodeScanned: primaryBarcode,
      flavorLabel: flavorLabel,
      unitId: unit.unitId,
      unitName: _resolveUnitName(unit.unitId),
      conversionFactor: unit.conversionFactor,
      qty: qty,
      unitPrice: unitPrice,
      originalCatalogPrice: regularPrice,
      costSnapshot: costBase,
      isScaleItem: isScaleItem,
    );
    final newLine = (state.mode == PosMode.sale && overrideUnitPrice == null)
        ? _applyPromoToSaleLine(rawNewLine, activeOffers)
        : rawNewLine;

    final nextLines = [...cart.lines, newLine];
    state = _withActiveCart(
      cart.copyWith(lines: nextLines, selectedLineId: newLine.lineId),
    ).copyWith(amountTendered: 0);
    return newLine;
  }

  String? updateLineQty(String lineId, double newQty) {
    final cart = state.activeCart;
    if (newQty <= 0.0001) {
      removeLine(lineId);
      return null;
    }
    final idx = cart.lines.indexWhere((l) => l.lineId == lineId);
    if (idx < 0) return null;
    final current = cart.lines[idx];
    if (state.mode == PosMode.returnMode &&
        current.maxReturnableQtySnapshot != null &&
        newQty > current.maxReturnableQtySnapshot! + 0.001) {
      return 'الكمية المرتجعة تتجاوز المتاح من الفاتورة الأصلية (${WatadProduct.formatNumber(current.maxReturnableQtySnapshot!, decimals: current.maxReturnableQtySnapshot! % 1 == 0 ? 0 : 3)})';
    }
    _pushUndo(state.mode, cart);
    final rawUpdated = current.copyWith(qty: newQty);
    final updated = state.mode == PosMode.sale
        ? _applyPromoToSaleLine(rawUpdated, ref.read(activeProductOffersProvider))
        : rawUpdated;
    final nextLines = [
      for (var i = 0; i < cart.lines.length; i++)
        if (i == idx) updated else cart.lines[i],
    ];
    state = _withActiveCart(
      cart.copyWith(lines: nextLines, selectedLineId: lineId),
    ).copyWith(amountTendered: 0, mixedCashAmount: 0, mixedCardAmount: 0);
    return null;
  }

  String? incrementSelectedQty(double delta) {
    final selected = state.activeCart.selectedLine;
    if (selected == null) return null;
    return updateLineQty(selected.lineId, selected.qty + delta);
  }

  void removeLine(String lineId) {
    final cart = state.activeCart;
    final target = cart.lines.cast<PosCartLine?>().firstWhere(
          (l) => l?.lineId == lineId,
          orElse: () => null,
        );
    if (target == null) return;
    _pushUndo(state.mode, cart);
    final remaining = cart.lines.where((l) => l.lineId != lineId).toList();
    final nextSelected = remaining.isEmpty ? null : remaining.last.lineId;
    state = _withActiveCart(
      cart.copyWith(
        lines: remaining,
        selectedLineId: nextSelected,
        clearSelectedLine: remaining.isEmpty,
      ),
    ).copyWith(amountTendered: 0);

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.pos,
          action: AuditAction.deleted,
          severity: AuditSeverity.info,
          entityType: 'pos_cart_line',
          entityId: target.productId,
          entityCode: target.productCode,
          entityTitle: target.productName,
          summaryAr:
              'حذف الصنف "${target.productName}" (الكمية: ${WatadProduct.formatNumber(target.qty)}) من السلة المفتوحة',
        );
  }

  bool undoLastCartAction() {
    final stack = _undoFor(state.mode);
    if (stack.isEmpty) return false;
    final prev = stack.removeLast();
    state = _withActiveCart(prev).copyWith(amountTendered: 0);
    return true;
  }

  void selectLine(String lineId) {
    final cart = state.activeCart;
    if (!cart.lines.any((l) => l.lineId == lineId)) return;
    state = _withActiveCart(cart.copyWith(selectedLineId: lineId));
  }

  void selectNextLine() {
    final lines = state.activeCart.lines;
    if (lines.isEmpty) return;
    final curr = state.activeCart.selectedLineId;
    final idx = lines.indexWhere((l) => l.lineId == curr);
    final nextIdx = idx < 0 ? 0 : (idx + 1) % lines.length;
    state = _withActiveCart(
      state.activeCart.copyWith(selectedLineId: lines[nextIdx].lineId),
    );
  }

  void selectPreviousLine() {
    final lines = state.activeCart.lines;
    if (lines.isEmpty) return;
    final curr = state.activeCart.selectedLineId;
    final idx = lines.indexWhere((l) => l.lineId == curr);
    final prevIdx = idx <= 0 ? lines.length - 1 : idx - 1;
    state = _withActiveCart(
      state.activeCart.copyWith(selectedLineId: lines[prevIdx].lineId),
    );
  }

  void setCustomer(WatadPartner? customer) {
    final cart = state.activeCart;
    if (customer == null) {
      final nextMethod = state.paymentMethod == PosPaymentMethod.credit
          ? PosPaymentMethod.cash
          : state.paymentMethod;
      state = _withActiveCart(cart.copyWith(clearCustomer: true))
          .copyWith(paymentMethod: nextMethod);
    } else {
      state = _withActiveCart(
        cart.copyWith(
          customerId: customer.id,
          customerName: customer.nameAr,
        ),
      );
    }
  }

  void setCartDiscount({required double value, required bool isPercent}) {
    final cart = state.activeCart;
    state = _withActiveCart(
      cart.copyWith(
        discountValue: math.max(0.0, value),
        discountIsPercent: isPercent,
      ),
    ).copyWith(amountTendered: 0);
  }

  void setReturnReason(String reason) {
    if (state.mode != PosMode.returnMode) return;
    state = _withActiveCart(state.returnCart.copyWith(returnReason: reason));
  }

  void clearActiveCart() {
    final cart = state.activeCart;
    if (cart.lines.isEmpty) return;
    _pushUndo(state.mode, cart);
    state = _withActiveCart(
      const PosActiveCart().copyWith(returnReason: cart.returnReason),
    ).copyWith(amountTendered: 0);
  }

  PosHeldCart? holdCurrentCart({String? note}) {
    final cart = state.activeCart;
    if (cart.lines.isEmpty) return null;
    final seq = _heldSeq++;
    final held = PosHeldCart(
      id: 'held_${DateTime.now().microsecondsSinceEpoch}_$seq',
      label: 'فاتورة معلقة #$seq',
      heldAt: DateTime.now(),
      mode: state.mode,
      customerId: cart.customerId,
      customerName: cart.customerName,
      lines: List.of(cart.lines),
      cartDiscountValue: cart.discountValue,
      cartDiscountIsPercent: cart.discountIsPercent,
      note: note,
      linkedSaleReceiptId: cart.linkedSaleReceiptId,
      linkedSaleReceiptCode: cart.linkedSaleReceiptCode,
    );
    state = _withActiveCart(
      const PosActiveCart().copyWith(returnReason: cart.returnReason),
    ).copyWith(
      heldCarts: [held, ...state.heldCarts],
      amountTendered: 0,
    );
    return held;
  }

  void recallHeldCart(String heldCartId) {
    final idx = state.heldCarts.indexWhere((h) => h.id == heldCartId);
    if (idx < 0) return;
    final held = state.heldCarts[idx];
    final nextHeld = [
      for (final h in state.heldCarts)
        if (h.id != heldCartId) h,
    ];
    final restored = PosActiveCart(
      lines: List.of(held.lines),
      selectedLineId: held.lines.isEmpty ? null : held.lines.last.lineId,
      customerId: held.customerId,
      customerName: held.customerName ?? 'عميل نقدي (عابر)',
      discountValue: held.cartDiscountValue,
      discountIsPercent: held.cartDiscountIsPercent,
      linkedSaleReceiptId: held.linkedSaleReceiptId,
      linkedSaleReceiptCode: held.linkedSaleReceiptCode,
    );
    if (held.mode == PosMode.sale) {
      state = state.copyWith(
        mode: PosMode.sale,
        saleCart: restored,
        heldCarts: nextHeld,
        amountTendered: 0,
      );
    } else {
      state = state.copyWith(
        mode: PosMode.returnMode,
        returnCart: restored,
        heldCarts: nextHeld,
        amountTendered: 0,
      );
    }
  }

  void deleteHeldCart(String heldCartId) {
    state = state.copyWith(
      heldCarts: state.heldCarts.where((h) => h.id != heldCartId).toList(),
    );
  }

  void setPaymentMethod(PosPaymentMethod method) {
    if (state.mode == PosMode.returnMode &&
        method != PosPaymentMethod.cash &&
        method != PosPaymentMethod.credit) {
      return;
    }
    if (method == PosPaymentMethod.credit &&
        state.activeCart.customerId == null) {
      return;
    }
    final netTotal = state.activeCart.netTotal;
    state = state.copyWith(
      paymentMethod: method,
      amountTendered: method == PosPaymentMethod.cash
          ? state.amountTendered
          : (method == PosPaymentMethod.mixed ? 0 : netTotal),
      mixedCashAmount:
          method == PosPaymentMethod.mixed ? netTotal : state.mixedCashAmount,
      mixedCardAmount:
          method == PosPaymentMethod.mixed ? 0.0 : state.mixedCardAmount,
    );
  }

  void setAmountTendered(double amount) {
    state = state.copyWith(amountTendered: math.max(0.0, amount));
  }

  void setMixedAmounts({double? cashAmount, double? cardAmount}) {
    final total = state.activeCart.netTotal;
    late final double nextCash;
    late final double nextCard;
    if (cashAmount != null && cardAmount != null) {
      nextCash = math.max(0.0, cashAmount);
      nextCard = cardAmount.clamp(0.0, total);
    } else if (cashAmount != null) {
      nextCash = math.max(0.0, cashAmount);
      nextCard = math.max(0.0, total - nextCash);
    } else if (cardAmount != null) {
      nextCard = cardAmount.clamp(0.0, total);
      nextCash = math.max(0.0, total - nextCard);
    } else {
      return;
    }
    state = state.copyWith(
      mixedCashAmount: nextCash,
      mixedCardAmount: nextCard,
    );
  }

  String? loadSaleReceiptForReturn(PosTransaction saleTx) {
    if (saleTx.mode != PosMode.sale) {
      return 'يمكن استدعاء فواتير المبيعات فقط لإجراء المرتجع.';
    }
    if (!saleTx.hasReturnableItems) {
      return 'تم إرجاع كافة أصناف الفاتورة ${saleTx.code} مسبقاً.';
    }

    final returnLines = <PosCartLine>[];
    for (final line in saleTx.lines) {
      final rem = saleTx.remainingReturnableQtyForLine(line);
      if (rem <= 0.001) continue;
      returnLines.add(
        PosCartLine(
          lineId:
              'posl_${DateTime.now().microsecondsSinceEpoch}_${_lineSeq++}',
          productId: line.productId,
          productCode: line.productCode,
          productName: line.productName,
          barcodeScanned: line.barcodeScanned,
          flavorLabel: line.flavorLabel,
          unitId: line.unitId,
          unitName: line.unitName,
          conversionFactor: line.conversionFactor,
          qty: rem,
          unitPrice: line.unitPrice,
          originalCatalogPrice: line.originalCatalogPrice,
          costSnapshot: line.costSnapshot,
          isScaleItem: line.isScaleItem,
          sourceReceiptLineId: line.lineId,
          maxReturnableQtySnapshot: rem,
        ),
      );
    }
    if (returnLines.isEmpty) {
      return 'لا توجد كميات متبقية قابلة للإرجاع في ${saleTx.code}.';
    }

    _pushUndo(PosMode.returnMode, state.returnCart);
    state = state.copyWith(
      mode: PosMode.returnMode,
      paymentMethod: PosPaymentMethod.cash,
      amountTendered: 0,
      mixedCashAmount: 0,
      mixedCardAmount: 0,
      returnCart: PosActiveCart(
        lines: returnLines,
        selectedLineId: returnLines.last.lineId,
        customerId: saleTx.customerId,
        customerName: saleTx.customerName,
        returnReason: state.returnCart.returnReason,
        linkedSaleReceiptId: saleTx.id,
        linkedSaleReceiptCode: saleTx.code,
      ),
    );
    return null;
  }

  void unlinkSaleReceiptFromReturn() {
    final cart = state.returnCart;
    if (cart.linkedSaleReceiptId == null && cart.linkedSaleReceiptCode == null) {
      return;
    }
    final unlinkedLines = [
      for (final l in cart.lines)
        PosCartLine(
          lineId: l.lineId,
          productId: l.productId,
          productCode: l.productCode,
          productName: l.productName,
          barcodeScanned: l.barcodeScanned,
          flavorLabel: l.flavorLabel,
          unitId: l.unitId,
          unitName: l.unitName,
          conversionFactor: l.conversionFactor,
          qty: l.qty,
          unitPrice: l.unitPrice,
          originalCatalogPrice: l.originalCatalogPrice,
          lineDiscountAmount: l.lineDiscountAmount,
          costSnapshot: l.costSnapshot,
          isScaleItem: l.isScaleItem,
        ),
    ];
    state = state.copyWith(
      returnCart: cart.copyWith(
        lines: unlinkedLines,
        clearLinkedReceipt: true,
      ),
    );
  }

  void dismissLastCompletedTransaction() {
    if (state.lastCompletedTransaction == null) return;
    state = state.copyWith(clearLastCompleted: true);
  }

  ({String? error, PosTransaction? transaction}) completeCurrentTransaction() {
    final shift = ref.read(activeShiftProvider);
    if (shift == null) {
      return (error: 'يجب فتح وردية أولاً قبل إتمام أي عملية.', transaction: null);
    }
    final cart = state.activeCart;
    if (cart.lines.isEmpty) {
      return (error: 'السلة فارغة — أضف صنفاً واحداً على الأقل.', transaction: null);
    }
    if (state.paymentMethod == PosPaymentMethod.credit &&
        cart.customerId == null) {
      return (
        error: 'يرجى اختيار عميل مسجل أولاً (F6) لإتمام عملية الآجل.',
        transaction: null,
      );
    }

    final total = cart.netTotal;
    late final PosPaymentMethod resolvedMethod;
    late final double tendered;
    late final double changeGiven;
    var cashAmt = 0.0;
    var cardAmt = 0.0;
    var creditAmt = 0.0;

    if (state.mode == PosMode.returnMode) {
      for (final l in cart.lines) {
        if (l.exceedsReturnLimit) {
          return (
            error:
                'كمية الصنف "${l.productName}" تتجاوز الحد المسموح بالإرجاع من الفاتورة الأصلية.',
            transaction: null,
          );
        }
      }
      resolvedMethod = (state.paymentMethod == PosPaymentMethod.credit &&
              cart.customerId != null)
          ? PosPaymentMethod.credit
          : PosPaymentMethod.cash;
      tendered = total;
      changeGiven = 0;
      if (resolvedMethod == PosPaymentMethod.credit) {
        creditAmt = total;
      } else {
        cashAmt = total;
      }
    } else {
      resolvedMethod = state.paymentMethod;
      switch (resolvedMethod) {
        case PosPaymentMethod.cash:
          if (state.amountTendered <= 0 || state.amountTendered + 0.01 < total) {
            return (
              error:
                  'يرجى إدخال المبلغ المدفوع من العميل أولاً أو الضغط على «مطابق»',
              transaction: null,
            );
          }
          tendered = state.amountTendered;
          changeGiven = math.max(0.0, tendered - total);
          cashAmt = total;
        case PosPaymentMethod.card:
          tendered = total;
          changeGiven = 0;
          cardAmt = total;
        case PosPaymentMethod.mixed:
          if (state.mixedCardAmount > total + 0.01) {
            return (
              error: 'قيمة الفيزا لا يمكن أن تتجاوز إجمالي الفاتورة.',
              transaction: null,
            );
          }
          final sumPaid = state.mixedCashAmount + state.mixedCardAmount;
          if (sumPaid + 0.01 < total) {
            return (
              error:
                  'يرجى ضبط مبالغ الدفع المختلط (نقدي + فيزا) لتغطية الإجمالي المطلوب.',
              transaction: null,
            );
          }
          cardAmt = state.mixedCardAmount.clamp(0.0, total);
          cashAmt = math.max(0.0, total - cardAmt);
          tendered = sumPaid;
          changeGiven = math.max(0.0, sumPaid - total);
        case PosPaymentMethod.credit:
          tendered = total;
          changeGiven = 0;
          creditAmt = total;
      }
    }

    final user = ref.read(authControllerProvider).currentUser;
    final cashierName = user?.fullName ?? shift.cashierName;
    final seq = ref.read(posTransactionsProvider.notifier).nextSequence(state.mode);

    final tx = PosTransaction(
      id: 'postx_${DateTime.now().microsecondsSinceEpoch}_$seq',
      sequenceNumber: seq,
      shiftId: shift.id,
      mode: state.mode,
      timestamp: DateTime.now(),
      cashierName: cashierName,
      warehouseId: shift.warehouseId,
      customerId: cart.customerId,
      customerName: cart.customerName,
      paymentMethod: resolvedMethod,
      lines: List.of(cart.lines),
      subtotal: cart.subtotal,
      discountAmount: cart.discountAmount,
      netTotal: total,
      amountTendered: tendered,
      changeGiven: changeGiven,
      returnReason: state.mode == PosMode.returnMode ? cart.returnReason : null,
      cashAmount: cashAmt,
      cardAmount: cardAmt,
      creditAmount: creditAmt,
      linkedSaleReceiptId: cart.linkedSaleReceiptId,
      linkedSaleReceiptCode: cart.linkedSaleReceiptCode,
    );

    // 1. Update warehouse stock (+ restore on return, - deduct on sale)
    final productsNotifier = ref.read(productsProvider.notifier);
    for (final line in tx.lines) {
      final delta = tx.mode == PosMode.sale
          ? -line.totalBasePieces
          : line.totalBasePieces;
      productsNotifier.applyPosStockMovement(
        productId: line.productId,
        warehouseId: shift.warehouseId,
        basePiecesDelta: delta,
      );
    }

    // 2. Update registered customer receivable balance if Credit
    if (tx.paymentMethod == PosPaymentMethod.credit && tx.customerId != null) {
      final delta = tx.mode == PosMode.sale ? tx.netTotal : -tx.netTotal;
      ref.read(partnersProvider.notifier).applyPosCreditImpact(
            customerId: tx.customerId!,
            receivableDelta: delta,
            salesAmountDelta: delta,
          );
    }

    // 3. Update active shift, transaction ledger & original sale return tracker
    ref.read(posShiftsProvider.notifier).recordTransactionImpact(
          shiftId: shift.id,
          tx: tx,
        );
    final txNotifier = ref.read(posTransactionsProvider.notifier);
    txNotifier.record(tx);
    if (tx.mode == PosMode.returnMode && tx.linkedSaleReceiptId != null) {
      txNotifier.applyReturnQuantities(
        saleTxId: tx.linkedSaleReceiptId!,
        returnedLines: tx.lines,
      );
    }

    // 4. Audit trail
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.pos,
          action: AuditAction.created,
          severity: tx.mode == PosMode.returnMode
              ? AuditSeverity.warning
              : AuditSeverity.info,
          entityType: tx.mode == PosMode.sale ? 'pos_sale' : 'pos_return',
          entityId: tx.id,
          entityCode: tx.code,
          entityTitle:
              '${tx.mode == PosMode.sale ? "فاتورة كاشير" : "مرتجع كاشير"} ${tx.code} - ${tx.customerName}',
          summaryAr: tx.mode == PosMode.sale
              ? 'إتمام بيع ${tx.code} بقيمة ${WatadProduct.formatNumber(tx.netTotal)} ج.م (${tx.paymentMethod.labelAr}) • ${tx.lines.length} صنف'
              : 'إتمام مرتجع عميل ${tx.code} بقيمة ${WatadProduct.formatNumber(tx.netTotal)} ج.م${tx.linkedSaleReceiptCode != null ? " (مربوط بالفاتورة ${tx.linkedSaleReceiptCode})" : ""} • السبب: ${tx.returnReason ?? "—"}',
        );

    // 5. Reset active cart and store last transaction receipt
    _undoFor(state.mode).clear();
    state = _withActiveCart(
      const PosActiveCart().copyWith(returnReason: cart.returnReason),
    ).copyWith(
      amountTendered: 0,
      mixedCashAmount: 0,
      mixedCardAmount: 0,
      paymentMethod: PosPaymentMethod.cash,
      lastCompletedTransaction: tx,
    );
    return (error: null, transaction: tx);
  }
}

final posSessionProvider =
    NotifierProvider<PosSessionNotifier, PosSessionState>(
  PosSessionNotifier.new,
);
