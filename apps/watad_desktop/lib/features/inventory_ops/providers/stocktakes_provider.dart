import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../auth/state/auth_controller.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../engine/inventory_ops_engine.dart';
import '../engine/stocktake_engine.dart';
import '../models/stocktake_models.dart';

/// Notifier managing Physical Barcode Stocktaking Sessions (`STK000000001`).
class StocktakesNotifier extends Notifier<List<StocktakeSession>> {
  int _seq = 4;
  int _lineSeq = 200;

  @override
  List<StocktakeSession> build() {
    final products = ref.read(productsProvider).products;
    final warehouses = ref.read(warehousesProvider);
    final units = ref.read(unitsProvider);
    final resolver = ref.read(merchandiseHierarchyProvider);

    if (products.isEmpty || warehouses.isEmpty) {
      _seq = 1;
      return const [];
    }

    final unitNames = {for (final u in units) u.id: u.nameAr};
    WatadWarehouse whByIdOrIdx(String id, int idx) {
      for (final w in warehouses) {
        if (w.id == id) return w;
      }
      return warehouses[idx % warehouses.length];
    }

    WatadProduct prodAt(int idx) => products[idx % products.length];

    StocktakeLine makeLine(
      String id,
      WatadProduct p,
      String whId, {
      required double countedDelta,
      bool isCounted = true,
      String? notes,
    }) {
      final sys = InventoryOpsEngine.liveWarehouseStock(p, whId);
      final counted = (sys + countedDelta).clamp(0.0, 999999.0);
      final path = resolver.resolvePath(p.categoryId);
      final base = p.baseUnit;
      final bc = base.barcodes.isNotEmpty ? base.barcodes.first.barcode : '';
      return StocktakeLine(
        id: id,
        productId: p.id,
        productCode: p.itemCode,
        productName: p.nameAr,
        barcode: bc,
        unitName: unitNames[base.unitId] ?? 'قطعة',
        merchandisePath:
            path.fullBreadcrumb.isEmpty ? 'غير مصنف' : path.fullBreadcrumb,
        systemQtySnapshot: (counted - countedDelta).clamp(0.0, 999999.0),
        countedQty: isCounted ? counted : 0.0,
        isCounted: isCounted,
        unitCostSnapshot: p.averageCost,
        lineNotes: notes,
      );
    }

    final whMain = whByIdOrIdx('wh_1', 0);
    final whDry = whByIdOrIdx('wh_2', 1);
    final whCold = whByIdOrIdx('wh_3', 2);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final p1 = prodAt(0);
    final p2 = prodAt(1);
    final p3 = prodAt(2);
    final p4 = prodAt(3);
    final p5 = prodAt(4);
    final p6 = prodAt(5);

    return [
      // 1. Posted Full Showroom Stocktake with Matched, Shortage, and Surplus lines
      StocktakeSession(
        id: 'stk_seed_1',
        code: 'STK000000001',
        sessionDate: today.subtract(const Duration(days: 3)),
        warehouseId: whMain.id,
        warehouseName: whMain.name,
        scopeType: StocktakeScopeType.fullWarehouse,
        scopeLabel: 'المخزن بالكامل',
        blindCountMode: false,
        status: StocktakeStatus.posted,
        notes: 'جرد دوري شامل لأرفف صالة العرض الرئيسية',
        lines: [
          makeLine('stkl_1_1', p1, whMain.id, countedDelta: -3, notes: 'عجز أرفف'),
          makeLine('stkl_1_2', p3, whMain.id, countedDelta: 2, notes: 'زيادة غير مرحّلة من توريد قديم'),
          makeLine('stkl_1_3', p4, whMain.id, countedDelta: 0, notes: 'مطابق للرصيد الدفتري'),
          makeLine('stkl_1_4', p5, whMain.id, countedDelta: -1, notes: 'عجز بسيط'),
        ],
        createdBy: 'أحمد محمود',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 3, hours: 2)),
        createdAt: now.subtract(const Duration(days: 3, hours: 5)),
        updatedAt: now.subtract(const Duration(days: 3, hours: 2)),
      ),
      // 2. Posted Cold Storage Dairy Stocktake
      StocktakeSession(
        id: 'stk_seed_2',
        code: 'STK000000002',
        sessionDate: today.subtract(const Duration(days: 1)),
        warehouseId: whCold.id,
        warehouseName: whCold.name,
        scopeType: StocktakeScopeType.merchandiseHierarchy,
        scopeSectorId: 'cat_01',
        scopeLabel: 'قطاع: هايبر ماركت',
        blindCountMode: true,
        status: StocktakeStatus.posted,
        notes: 'جرد أعمى لثلاجات الألبان والمجمدات',
        lines: [
          makeLine('stkl_2_1', p2, whCold.id, countedDelta: -2, notes: 'عجز تبريد'),
          makeLine('stkl_2_2', p6, whCold.id, countedDelta: 0),
        ],
        createdBy: 'محمد صلاح',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 1, hours: 3)),
        createdAt: now.subtract(const Duration(days: 1, hours: 4)),
        updatedAt: now.subtract(const Duration(days: 1, hours: 3)),
      ),
      // 3. Open Counting Session in Dry Storage
      StocktakeSession(
        id: 'stk_seed_3',
        code: 'STK000000003',
        sessionDate: today,
        warehouseId: whDry.id,
        warehouseName: whDry.name,
        scopeType: StocktakeScopeType.fullWarehouse,
        scopeLabel: 'المخزن بالكامل',
        blindCountMode: false,
        status: StocktakeStatus.counting,
        notes: 'جلسة جرد جارية بالمخزن الرئيسي الجاف',
        lines: [
          makeLine('stkl_3_1', p1, whDry.id, countedDelta: 0, isCounted: true),
          makeLine('stkl_3_2', p4, whDry.id, countedDelta: 0, isCounted: false),
          makeLine('stkl_3_3', p5, whDry.id, countedDelta: 0, isCounted: false),
        ],
        createdBy: 'مصطفى عادل',
        createdAt: now.subtract(const Duration(hours: 2)),
        updatedAt: now.subtract(const Duration(minutes: 15)),
      ),
    ];
  }

  String _actorName() =>
      ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';

  String nextLineId() =>
      'stkl_${DateTime.now().microsecondsSinceEpoch}_${++_lineSeq}';

  String peekNextCode() => StocktakeSession.formatCode(_seq);

  StocktakeSession? byId(String? id) {
    if (id == null) return null;
    for (final s in state) {
      if (s.id == id) return s;
    }
    return null;
  }

  StocktakeSession saveDraft(
    StocktakeSession input, {
    StocktakeStatus? targetStatus,
  }) {
    final existing = byId(input.id);
    final now = DateTime.now();
    final actor = _actorName();
    final seq = _seq;
    final assignedCode =
        input.code.trim().isEmpty ? StocktakeSession.formatCode(_seq++) : input.code;
    final nextStatus = targetStatus ??
        (existing?.status == StocktakeStatus.counting
            ? StocktakeStatus.counting
            : input.status == StocktakeStatus.counting
                ? StocktakeStatus.counting
                : StocktakeStatus.draft);

    final saved = input.copyWith(
      id: existing?.id ??
          (input.id.trim().isNotEmpty
              ? input.id
              : 'stk_${now.microsecondsSinceEpoch}_$seq'),
      code: assignedCode,
      status: nextStatus,
      createdBy: existing?.createdBy ?? actor,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    if (existing != null) {
      state = [
        for (final s in state)
          if (s.id == saved.id) saved else s,
      ];
    } else {
      state = [saved, ...state];
    }

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: existing == null ? AuditAction.created : AuditAction.updated,
          severity: AuditSeverity.info,
          entityType: 'stocktake_session',
          entityId: saved.id,
          entityCode: saved.code,
          entityTitle: 'جلسة جرد ${saved.code} — ${saved.warehouseName}',
          summaryAr: existing == null
              ? 'إنشاء جلسة جرد ${saved.code} (${saved.totalLines} صنف)'
              : 'تحديث جلسة الجرد ${saved.code} (تم عدّ ${saved.countedLines}/${saved.totalLines})',
        );
    return saved;
  }

  StocktakeSession startCounting(StocktakeSession input) =>
      saveDraft(input, targetStatus: StocktakeStatus.counting);

  /// Validates and posts counted variance deltas to [ProductsNotifier] without
  /// overwriting concurrent sales or altering AVCO.
  ({String? error, StocktakeSession? posted}) postSession(
    StocktakeSession input,
  ) {
    final existing = byId(input.id);
    if (existing != null && existing.status == StocktakeStatus.posted) {
      return (error: 'جلسة الجرد ${existing.code} معتمدة بالفعل.', posted: null);
    }

    final validationError = StocktakeEngine.validateForPosting(input);
    if (validationError != null) {
      return (error: validationError, posted: null);
    }

    final now = DateTime.now();
    final actor = _actorName();
    final seq = _seq;
    final assignedCode =
        input.code.trim().isEmpty ? StocktakeSession.formatCode(_seq++) : input.code;

    final posted = input.copyWith(
      id: existing?.id ??
          (input.id.trim().isNotEmpty
              ? input.id
              : 'stk_${now.microsecondsSinceEpoch}_$seq'),
      code: assignedCode,
      status: StocktakeStatus.posted,
      createdBy: existing?.createdBy ?? actor,
      postedBy: actor,
      postedAt: now,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    final productsNotifier = ref.read(productsProvider.notifier);
    for (final line in posted.lines) {
      if (!line.isCounted || line.varianceQty.abs() <= 0.0001) continue;
      productsNotifier.applyStocktakeDelta(
        productId: line.productId,
        warehouseId: posted.warehouseId,
        varianceDelta: line.varianceQty,
      );
    }

    if (existing != null) {
      state = [
        for (final s in state)
          if (s.id == posted.id) posted else s,
      ];
    } else {
      state = [posted, ...state];
    }

    final isHighVariance = posted.totalAbsVarianceCostValue >= 1000.0;
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.approved,
          severity: isHighVariance
              ? AuditSeverity.critical
              : AuditSeverity.warning,
          entityType: 'stocktake_session',
          entityId: posted.id,
          entityCode: posted.code,
          entityTitle: 'جلسة جرد ${posted.code} — ${posted.warehouseName}',
          summaryAr:
              'اعتماد جرد ${posted.code}: عجز ${posted.shortageLines} • زيادة ${posted.surplusLines} • صافي الفرق ${WatadProduct.formatNumber(posted.netVarianceCostValue)} ج.م',
        );

    return (error: null, posted: posted);
  }

  String? cancelDraft(String sessionId) {
    final existing = byId(sessionId);
    if (existing == null) return 'الجلسة غير موجودة.';
    if (existing.status == StocktakeStatus.posted) {
      return 'لا يمكن إلغاء جلسة جرد مرحّلة.';
    }
    final cancelled = existing.copyWith(
      status: StocktakeStatus.cancelled,
      updatedAt: DateTime.now(),
    );
    state = [
      for (final s in state)
        if (s.id == sessionId) cancelled else s,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.cancelled,
          severity: AuditSeverity.warning,
          entityType: 'stocktake_session',
          entityId: existing.id,
          entityCode: existing.code,
          entityTitle: 'جلسة جرد ${existing.code}',
          summaryAr: 'إلغاء جلسة الجرد ${existing.code}',
        );
    return null;
  }

  String? deleteDraft(String sessionId) {
    final existing = byId(sessionId);
    if (existing == null) return 'الجلسة غير موجودة.';
    if (existing.status == StocktakeStatus.posted) {
      return 'لا يمكن حذف جلسة جرد معتمدة.';
    }
    state = [
      for (final s in state)
        if (s.id != sessionId) s,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.deleted,
          severity: AuditSeverity.info,
          entityType: 'stocktake_session',
          entityId: existing.id,
          entityCode: existing.code,
          entityTitle: 'مسودة جرد ${existing.code}',
          summaryAr: 'حذف مسودة جلسة الجرد ${existing.code}',
        );
    return null;
  }

  StocktakeSession? duplicateSession(String sessionId) {
    final source = byId(sessionId);
    if (source == null) return null;
    final now = DateTime.now();
    final actor = _actorName();
    final seq = _seq++;
    final copy = StocktakeSession(
      id: 'stk_${now.microsecondsSinceEpoch}_$seq',
      code: StocktakeSession.formatCode(seq),
      sessionDate: DateTime(now.year, now.month, now.day),
      warehouseId: source.warehouseId,
      warehouseName: source.warehouseName,
      scopeType: source.scopeType,
      scopeSectorId: source.scopeSectorId,
      scopeDepartmentId: source.scopeDepartmentId,
      scopeGroupId: source.scopeGroupId,
      scopeLabel: source.scopeLabel,
      blindCountMode: source.blindCountMode,
      status: StocktakeStatus.draft,
      notes: source.notes,
      lines: [
        for (final l in source.lines)
          l.copyWith(id: nextLineId(), countedQty: 0.0, isCounted: false),
      ],
      createdBy: actor,
      createdAt: now,
      updatedAt: now,
    );
    state = [copy, ...state];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.created,
          severity: AuditSeverity.info,
          entityType: 'stocktake_session',
          entityId: copy.id,
          entityCode: copy.code,
          entityTitle: 'نسخة جرد ${copy.code}',
          summaryAr: 'نسخ جلسة جرد جديدة من ${source.code}',
        );
    return copy;
  }
}

final stocktakesProvider =
    NotifierProvider<StocktakesNotifier, List<StocktakeSession>>(
  StocktakesNotifier.new,
);
