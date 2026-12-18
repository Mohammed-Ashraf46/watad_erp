import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../auth/state/auth_controller.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../engine/inventory_ops_engine.dart';
import '../models/inventory_ops_models.dart';

/// Notifier managing Inter-Warehouse Stock Transfers (`TRN000000001`).
class WarehouseTransfersNotifier extends Notifier<List<WarehouseTransfer>> {
  int _seq = 4;
  int _lineSeq = 100;

  @override
  List<WarehouseTransfer> build() {
    final products = ref.read(productsProvider).products;
    final warehouses = ref.read(warehousesProvider);
    final units = ref.read(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};

    if (products.isEmpty || warehouses.length < 2) {
      _seq = 1;
      return const [];
    }

    WatadWarehouse whByIdOrIndex(String id, int fallbackIdx) {
      for (final w in warehouses) {
        if (w.id == id) return w;
      }
      return warehouses[fallbackIdx % warehouses.length];
    }

    WatadProduct prodAt(int idx) => products[idx % products.length];

    WarehouseTransferLine makeLine(
      String id,
      WatadProduct p,
      String srcWhId,
      double qty, {
      String? notes,
    }) {
      final base = p.baseUnit;
      final bc = base.barcodes.isNotEmpty ? base.barcodes.first.barcode : '';
      return WarehouseTransferLine(
        id: id,
        productId: p.id,
        productCode: p.itemCode,
        productName: p.nameAr,
        barcode: bc,
        unitName: unitNames[base.unitId] ?? 'قطعة',
        availableSourceStockAtEntry:
            InventoryOpsEngine.liveWarehouseStock(p, srcWhId),
        quantity: qty,
        unitCostSnapshot: p.averageCost,
        lineNotes: notes,
      );
    }

    final whMain = whByIdOrIndex('wh_1', 0);
    final whDry = whByIdOrIndex('wh_2', 1);
    final whCold = whByIdOrIndex('wh_3', 2);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final p1 = prodAt(0);
    final p2 = prodAt(1);
    final p4 = prodAt(3);
    final p5 = prodAt(4);
    final p6 = prodAt(5);

    return [
      WarehouseTransfer(
        id: 'trn_seed_1',
        code: 'TRN000000001',
        transferDate: today.subtract(const Duration(days: 2)),
        sourceWarehouseId: whDry.id,
        sourceWarehouseName: whDry.name,
        destinationWarehouseId: whMain.id,
        destinationWarehouseName: whMain.name,
        status: WarehouseTransferStatus.posted,
        referenceNumber: 'REQ-881',
        notes: 'تغذية أرفف صالة العرض من المخزن الرئيسي الجاف',
        lines: [
          makeLine('trnl_1_1', p1, whDry.id, 12, notes: 'رصيد صباحي'),
          makeLine('trnl_1_2', p4, whDry.id, 6),
        ],
        createdBy: 'مصطفى عادل',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 2, hours: 3)),
        createdAt: now.subtract(const Duration(days: 2, hours: 4)),
        updatedAt: now.subtract(const Duration(days: 2, hours: 3)),
      ),
      WarehouseTransfer(
        id: 'trn_seed_2',
        code: 'TRN000000002',
        transferDate: today.subtract(const Duration(days: 1)),
        sourceWarehouseId: whCold.id,
        sourceWarehouseName: whCold.name,
        destinationWarehouseId: whMain.id,
        destinationWarehouseName: whMain.name,
        status: WarehouseTransferStatus.posted,
        referenceNumber: 'COLD-204',
        notes: 'سحب منتجات مبردة لثلاجات العرض بالصالة',
        lines: [
          makeLine('trnl_2_1', p2, whCold.id, 10),
        ],
        createdBy: 'محمد صلاح',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 1, hours: 5)),
        createdAt: now.subtract(const Duration(days: 1, hours: 6)),
        updatedAt: now.subtract(const Duration(days: 1, hours: 5)),
      ),
      WarehouseTransfer(
        id: 'trn_seed_3',
        code: 'TRN000000003',
        transferDate: today,
        sourceWarehouseId: whDry.id,
        sourceWarehouseName: whDry.name,
        destinationWarehouseId: whMain.id,
        destinationWarehouseName: whMain.name,
        status: WarehouseTransferStatus.draft,
        referenceNumber: 'REQ-910',
        notes: 'طلب تغذية نهاية اليوم قيد المراجعة',
        lines: [
          makeLine('trnl_3_1', p5, whDry.id, 4),
          makeLine('trnl_3_2', p6, whDry.id, 8),
        ],
        createdBy: 'أحمد محمود',
        createdAt: now.subtract(const Duration(hours: 2)),
        updatedAt: now.subtract(const Duration(minutes: 45)),
      ),
    ];
  }

  String _actorName() =>
      ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';

  String nextLineId() =>
      'trnl_${DateTime.now().microsecondsSinceEpoch}_${++_lineSeq}';

  String peekNextCode() => WarehouseTransfer.formatCode(_seq);

  WarehouseTransfer? byId(String? id) {
    if (id == null) return null;
    for (final t in state) {
      if (t.id == id) return t;
    }
    return null;
  }

  WarehouseTransfer saveDraft(WarehouseTransfer input) {
    final existing = byId(input.id);
    final now = DateTime.now();
    final actor = _actorName();
    final seq = _seq;
    final assignedCode =
        input.code.trim().isEmpty ? WarehouseTransfer.formatCode(_seq++) : input.code;
    final saved = input.copyWith(
      id: existing?.id ??
          (input.id.trim().isNotEmpty
              ? input.id
              : 'trn_${now.microsecondsSinceEpoch}_$seq'),
      code: assignedCode,
      status: WarehouseTransferStatus.draft,
      createdBy: existing?.createdBy ?? actor,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    if (existing != null) {
      state = [
        for (final t in state)
          if (t.id == saved.id) saved else t,
      ];
    } else {
      state = [saved, ...state];
    }

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: existing == null ? AuditAction.created : AuditAction.updated,
          severity: AuditSeverity.info,
          entityType: 'warehouse_transfer',
          entityId: saved.id,
          entityCode: saved.code,
          entityTitle:
              'تحويل مخزني ${saved.code}: ${saved.sourceWarehouseName} ← ${saved.destinationWarehouseName}',
          summaryAr: existing == null
              ? 'إنشاء مسودة تحويل مخزني ${saved.code} (${saved.totalLines} صنف)'
              : 'تحديث مسودة التحويل المخزني ${saved.code} (${saved.totalLines} صنف)',
        );
    return saved;
  }

  ({String? error, WarehouseTransfer? posted}) postDocument(
    WarehouseTransfer input,
  ) {
    final existing = byId(input.id);
    if (existing != null &&
        existing.status == WarehouseTransferStatus.posted) {
      return (error: 'مستند التحويل ${existing.code} مرحّل بالفعل.', posted: null);
    }

    final products = ref.read(productsProvider).products;
    final warehouses = ref.read(warehousesProvider);
    final check = InventoryOpsEngine.validateTransferForPosting(
      transfer: input,
      products: products,
      warehouses: warehouses,
    );
    if (check.error != null) {
      return (error: check.error, posted: null);
    }

    final now = DateTime.now();
    final actor = _actorName();
    final seq = _seq;
    final assignedCode = input.code.trim().isEmpty
        ? WarehouseTransfer.formatCode(_seq++)
        : input.code;

    final posted = input.copyWith(
      id: existing?.id ??
          (input.id.trim().isNotEmpty
              ? input.id
              : 'trn_${now.microsecondsSinceEpoch}_$seq'),
      code: assignedCode,
      status: WarehouseTransferStatus.posted,
      createdBy: existing?.createdBy ?? actor,
      postedBy: actor,
      postedAt: now,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    final productsNotifier = ref.read(productsProvider.notifier);
    for (final line in posted.lines) {
      productsNotifier.applyInterWarehouseTransfer(
        productId: line.productId,
        sourceWarehouseId: posted.sourceWarehouseId,
        destinationWarehouseId: posted.destinationWarehouseId,
        quantity: line.quantity,
      );
    }

    if (existing != null) {
      state = [
        for (final t in state)
          if (t.id == posted.id) posted else t,
      ];
    } else {
      state = [posted, ...state];
    }

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.approved,
          severity: check.crossesNegativeStock
              ? AuditSeverity.warning
              : AuditSeverity.info,
          entityType: 'warehouse_transfer',
          entityId: posted.id,
          entityCode: posted.code,
          entityTitle:
              'تحويل مخزني ${posted.code}: ${posted.sourceWarehouseName} ← ${posted.destinationWarehouseName}',
          summaryAr:
              'اعتماد وترحيل تحويل ${posted.totalQty.toStringAsFixed(0)} وحدة بقيمة ${WatadProduct.formatNumber(posted.totalCostValue)} ج.م${check.crossesNegativeStock ? " (تجاوز للرصيد السالب)" : ""}',
        );

    return (error: null, posted: posted);
  }

  String? deleteDraft(String transferId) {
    final existing = byId(transferId);
    if (existing == null) return 'المستند غير موجود.';
    if (existing.status != WarehouseTransferStatus.draft) {
      return 'لا يمكن حذف مستند غير مسودة.';
    }
    state = [
      for (final t in state)
        if (t.id != transferId) t,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.deleted,
          severity: AuditSeverity.info,
          entityType: 'warehouse_transfer',
          entityId: existing.id,
          entityCode: existing.code,
          entityTitle: 'مسودة تحويل ${existing.code}',
          summaryAr: 'حذف مسودة التحويل المخزني ${existing.code}',
        );
    return null;
  }

  WarehouseTransfer? duplicateDocument(String transferId) {
    final source = byId(transferId);
    if (source == null) return null;
    final now = DateTime.now();
    final actor = _actorName();
    final seq = _seq++;
    final copy = WarehouseTransfer(
      id: 'trn_${now.microsecondsSinceEpoch}_$seq',
      code: WarehouseTransfer.formatCode(seq),
      transferDate: DateTime(now.year, now.month, now.day),
      sourceWarehouseId: source.sourceWarehouseId,
      sourceWarehouseName: source.sourceWarehouseName,
      destinationWarehouseId: source.destinationWarehouseId,
      destinationWarehouseName: source.destinationWarehouseName,
      status: WarehouseTransferStatus.draft,
      referenceNumber: source.referenceNumber,
      notes: source.notes,
      lines: [
        for (final l in source.lines) l.copyWith(id: nextLineId()),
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
          entityType: 'warehouse_transfer',
          entityId: copy.id,
          entityCode: copy.code,
          entityTitle: 'نسخة تحويل مخزني ${copy.code}',
          summaryAr: 'نسخ مسودة تحويل من المستند ${source.code}',
        );
    return copy;
  }
}

final warehouseTransfersProvider =
    NotifierProvider<WarehouseTransfersNotifier, List<WarehouseTransfer>>(
  WarehouseTransfersNotifier.new,
);

/// Notifier managing Stock Waste / Damage Adjustments (`WST000000001`).
class WasteAdjustmentsNotifier extends Notifier<List<WasteAdjustment>> {
  int _seq = 4;
  int _lineSeq = 100;

  @override
  List<WasteAdjustment> build() {
    final products = ref.read(productsProvider).products;
    final warehouses = ref.read(warehousesProvider);
    final units = ref.read(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};

    if (products.isEmpty || warehouses.isEmpty) {
      _seq = 1;
      return const [];
    }

    WatadWarehouse whByIdOrIndex(String id, int fallbackIdx) {
      for (final w in warehouses) {
        if (w.id == id) return w;
      }
      return warehouses[fallbackIdx % warehouses.length];
    }

    WatadProduct prodAt(int idx) => products[idx % products.length];

    WasteAdjustmentLine makeLine(
      String id,
      WatadProduct p,
      String whId,
      double qty,
      WasteReason reason, {
      String? batch,
      DateTime? expiry,
      String? notes,
    }) {
      final base = p.baseUnit;
      final bc = base.barcodes.isNotEmpty ? base.barcodes.first.barcode : '';
      return WasteAdjustmentLine(
        id: id,
        productId: p.id,
        productCode: p.itemCode,
        productName: p.nameAr,
        barcode: bc,
        unitName: unitNames[base.unitId] ?? 'قطعة',
        availableStockAtEntry: InventoryOpsEngine.liveWarehouseStock(p, whId),
        quantity: qty,
        unitCostSnapshot: p.averageCost,
        reason: reason,
        batchNumber: batch,
        expiryDate: expiry,
        lineNotes: notes,
      );
    }

    final whMain = whByIdOrIndex('wh_1', 0);
    final whCold = whByIdOrIndex('wh_3', 2);
    final whDry = whByIdOrIndex('wh_2', 1);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final p1 = prodAt(0);
    final p2 = prodAt(1);
    final p3 = prodAt(2);
    final p6 = prodAt(5);

    return [
      WasteAdjustment(
        id: 'wst_seed_1',
        code: 'WST000000001',
        adjustmentDate: today.subtract(const Duration(days: 2)),
        warehouseId: whCold.id,
        warehouseName: whCold.name,
        defaultReason: WasteReason.expired,
        status: WasteAdjustmentStatus.posted,
        notes: 'فرز ألبان ومنتجات ثلاجة منتهية الصلاحية',
        lines: [
          makeLine(
            'wstl_1_1',
            p2,
            whCold.id,
            5,
            WasteReason.expired,
            batch: 'B-2026-10C',
            expiry: today.subtract(const Duration(days: 1)),
            notes: 'إعدام منتهي الصلاحية بمحضر مشرف الصالة',
          ),
        ],
        createdBy: 'محمد صلاح',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 2, hours: 2)),
        createdAt: now.subtract(const Duration(days: 2, hours: 3)),
        updatedAt: now.subtract(const Duration(days: 2, hours: 2)),
      ),
      WasteAdjustment(
        id: 'wst_seed_2',
        code: 'WST000000002',
        adjustmentDate: today.subtract(const Duration(days: 1)),
        warehouseId: whMain.id,
        warehouseName: whMain.name,
        defaultReason: WasteReason.damaged,
        status: WasteAdjustmentStatus.posted,
        notes: 'كسر عبوات أثناء النقل والترصيص في الصالة',
        lines: [
          makeLine(
            'wstl_2_1',
            p1,
            whMain.id,
            4,
            WasteReason.damaged,
            notes: 'عبوات مثقوبة أثناء الرص',
          ),
          makeLine(
            'wstl_2_2',
            p3,
            whMain.id,
            2,
            WasteReason.damaged,
            notes: 'تلف تغليف خارجي',
          ),
        ],
        createdBy: 'أحمد محمود',
        postedBy: 'طارق إبراهيم',
        postedAt: now.subtract(const Duration(days: 1, hours: 4)),
        createdAt: now.subtract(const Duration(days: 1, hours: 5)),
        updatedAt: now.subtract(const Duration(days: 1, hours: 4)),
      ),
      WasteAdjustment(
        id: 'wst_seed_3',
        code: 'WST000000003',
        adjustmentDate: today,
        warehouseId: whDry.id,
        warehouseName: whDry.name,
        defaultReason: WasteReason.shrinkage,
        status: WasteAdjustmentStatus.draft,
        notes: 'مسودة فحص عجز وتوالف الممر الجاف',
        lines: [
          makeLine(
            'wstl_3_1',
            p6,
            whDry.id,
            3,
            WasteReason.shrinkage,
            notes: 'بانتظار مراجعة مدير المخزن',
          ),
        ],
        createdBy: 'مصطفى عادل',
        createdAt: now.subtract(const Duration(hours: 1)),
        updatedAt: now.subtract(const Duration(minutes: 25)),
      ),
    ];
  }

  String _actorName() =>
      ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';

  String nextLineId() =>
      'wstl_${DateTime.now().microsecondsSinceEpoch}_${++_lineSeq}';

  String peekNextCode() => WasteAdjustment.formatCode(_seq);

  WasteAdjustment? byId(String? id) {
    if (id == null) return null;
    for (final w in state) {
      if (w.id == id) return w;
    }
    return null;
  }

  WasteAdjustment saveDraft(WasteAdjustment input) {
    final existing = byId(input.id);
    final now = DateTime.now();
    final actor = _actorName();
    final seq = _seq;
    final assignedCode =
        input.code.trim().isEmpty ? WasteAdjustment.formatCode(_seq++) : input.code;
    final saved = input.copyWith(
      id: existing?.id ??
          (input.id.trim().isNotEmpty
              ? input.id
              : 'wst_${now.microsecondsSinceEpoch}_$seq'),
      code: assignedCode,
      status: WasteAdjustmentStatus.draft,
      createdBy: existing?.createdBy ?? actor,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    if (existing != null) {
      state = [
        for (final w in state)
          if (w.id == saved.id) saved else w,
      ];
    } else {
      state = [saved, ...state];
    }

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: existing == null ? AuditAction.created : AuditAction.updated,
          severity: AuditSeverity.info,
          entityType: 'waste_adjustment',
          entityId: saved.id,
          entityCode: saved.code,
          entityTitle: 'تسوية هالك ${saved.code} — ${saved.warehouseName}',
          summaryAr: existing == null
              ? 'إنشاء مسودة تسوية هالك ${saved.code} (${saved.totalLines} صنف)'
              : 'تحديث مسودة تسوية الهالك ${saved.code} (${saved.totalLines} صنف)',
        );
    return saved;
  }

  ({String? error, WasteAdjustment? posted}) postDocument(
    WasteAdjustment input,
  ) {
    final existing = byId(input.id);
    if (existing != null &&
        existing.status == WasteAdjustmentStatus.posted) {
      return (error: 'سند الهالك ${existing.code} معتمد بالفعل.', posted: null);
    }

    final products = ref.read(productsProvider).products;
    final warehouses = ref.read(warehousesProvider);
    final check = InventoryOpsEngine.validateWasteForPosting(
      adjustment: input,
      products: products,
      warehouses: warehouses,
    );
    if (check.error != null) {
      return (error: check.error, posted: null);
    }

    final now = DateTime.now();
    final actor = _actorName();
    final seq = _seq;
    final assignedCode = input.code.trim().isEmpty
        ? WasteAdjustment.formatCode(_seq++)
        : input.code;

    final posted = input.copyWith(
      id: existing?.id ??
          (input.id.trim().isNotEmpty
              ? input.id
              : 'wst_${now.microsecondsSinceEpoch}_$seq'),
      code: assignedCode,
      status: WasteAdjustmentStatus.posted,
      createdBy: existing?.createdBy ?? actor,
      postedBy: actor,
      postedAt: now,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    final productsNotifier = ref.read(productsProvider.notifier);
    for (final line in posted.lines) {
      productsNotifier.applyWasteDeduction(
        productId: line.productId,
        warehouseId: posted.warehouseId,
        quantity: line.quantity,
      );
    }

    if (existing != null) {
      state = [
        for (final w in state)
          if (w.id == posted.id) posted else w,
      ];
    } else {
      state = [posted, ...state];
    }

    final isHighLoss = posted.totalCostLoss >= 1000.0;
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.approved,
          severity: isHighLoss ? AuditSeverity.critical : AuditSeverity.warning,
          entityType: 'waste_adjustment',
          entityId: posted.id,
          entityCode: posted.code,
          entityTitle: 'تسوية هالك ${posted.code} — ${posted.warehouseName}',
          summaryAr:
              'اعتماد وخصم هالك ${posted.totalQty.toStringAsFixed(0)} وحدة بخسارة ${WatadProduct.formatNumber(posted.totalCostLoss)} ج.م (${posted.defaultReason.arabicLabel})',
        );

    return (error: null, posted: posted);
  }

  String? deleteDraft(String adjustmentId) {
    final existing = byId(adjustmentId);
    if (existing == null) return 'المستند غير موجود.';
    if (existing.status != WasteAdjustmentStatus.draft) {
      return 'لا يمكن حذف سند هالك غير مسودة.';
    }
    state = [
      for (final w in state)
        if (w.id != adjustmentId) w,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.inventory,
          action: AuditAction.deleted,
          severity: AuditSeverity.info,
          entityType: 'waste_adjustment',
          entityId: existing.id,
          entityCode: existing.code,
          entityTitle: 'مسودة هالك ${existing.code}',
          summaryAr: 'حذف مسودة تسوية الهالك ${existing.code}',
        );
    return null;
  }

  WasteAdjustment? duplicateDocument(String adjustmentId) {
    final source = byId(adjustmentId);
    if (source == null) return null;
    final now = DateTime.now();
    final actor = _actorName();
    final seq = _seq++;
    final copy = WasteAdjustment(
      id: 'wst_${now.microsecondsSinceEpoch}_$seq',
      code: WasteAdjustment.formatCode(seq),
      adjustmentDate: DateTime(now.year, now.month, now.day),
      warehouseId: source.warehouseId,
      warehouseName: source.warehouseName,
      defaultReason: source.defaultReason,
      status: WasteAdjustmentStatus.draft,
      notes: source.notes,
      lines: [
        for (final l in source.lines) l.copyWith(id: nextLineId()),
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
          entityType: 'waste_adjustment',
          entityId: copy.id,
          entityCode: copy.code,
          entityTitle: 'نسخة تسوية هالك ${copy.code}',
          summaryAr: 'نسخ مسودة هالك من السند ${source.code}',
        );
    return copy;
  }
}

final wasteAdjustmentsProvider =
    NotifierProvider<WasteAdjustmentsNotifier, List<WasteAdjustment>>(
  WasteAdjustmentsNotifier.new,
);
