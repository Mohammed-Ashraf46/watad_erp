import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../models/master_data_models.dart';

class WarehousesNotifier extends Notifier<List<WatadWarehouse>> {
  int _seq = 10;

  @override
  List<WatadWarehouse> build() {
    return const [
      WatadWarehouse(
        id: 'wh_1',
        code: 'WH-01',
        name: 'صالة العرض الرئيسية',
        type: WatadWarehouseType.salesFloor,
        managerName: 'أحمد محمود',
        isDefaultPos: true,
        allowNegativeStock: false,
        zones: ['ممر A - البقالة', 'ممر B - المشروبات', 'ممر C - المنظفات'],
        notes: 'صالة البيع المباشر لـ POS1–POS4',
      ),
      WatadWarehouse(
        id: 'wh_2',
        code: 'WH-02',
        name: 'المخزن الرئيسي الجاف',
        type: WatadWarehouseType.mainStorage,
        managerName: 'مصطفى عادل',
        isDefaultPurchase: true,
        allowNegativeStock: false,
        zones: ['رف 01 - زيوت', 'رف 02 - حبوب وأرز', 'منصة الاستلام'],
        notes: 'مخزن استلام طلبيات الموردين وتغذية الصالة',
      ),
      WatadWarehouse(
        id: 'wh_3',
        code: 'WH-03',
        name: 'ثلاجات الألبان والمجمدات',
        type: WatadWarehouseType.coldStorage,
        managerName: 'محمد صلاح',
        zones: ['ثلاجة 1 - ألبان', 'ثلاجة 2 - جبن', 'فريزر 1 - لحوم ودواجن'],
        notes: 'مراقبة درجة حرارة -18° / +4°',
      ),
      WatadWarehouse(
        id: 'wh_4',
        code: 'WH-04',
        name: 'تجهيز المخبوزات والحلواني',
        type: WatadWarehouseType.kitchenPrep,
        managerName: 'حسن الشافعي',
        zones: ['ركن الأفران', 'ثلاجة الخامات'],
      ),
      WatadWarehouse(
        id: 'wh_5',
        code: 'WH-05',
        name: 'مخزن المرتجعات والهالك',
        type: WatadWarehouseType.damagedReturns,
        managerName: 'مصطفى عادل',
        zones: ['حجز مرتجعات الموردين', 'منطقة الهالك'],
      ),
    ];
  }

  /// Creates or updates a warehouse, enforcing single `isDefaultPos` and
  /// `isDefaultPurchase` flags across all warehouses.
  String? saveWarehouse(WatadWarehouse input, {bool isNew = false}) {
    final code = input.code.trim().toUpperCase();
    final name = input.name.trim();
    if (code.isEmpty || name.isEmpty) {
      return 'يرجى إدخال كود واسم المخزن.';
    }

    final duplicateCode = state.any(
      (w) => w.id != input.id && w.code.toLowerCase() == code.toLowerCase(),
    );
    if (duplicateCode) {
      return 'كود المخزن ($code) مستخدم بالفعل.';
    }

    final id = isNew ? 'wh_${++_seq}' : input.id;
    final normalized = input.copyWith(id: id, code: code, name: name);

    var updated = [
      for (final w in state)
        if (!isNew && w.id == id) normalized else w,
    ];
    if (isNew) {
      updated.add(normalized);
    }

    // Enforce single default flags
    updated = [
      for (final w in updated)
        w.copyWith(
          isDefaultPos: normalized.isDefaultPos ? w.id == id : w.isDefaultPos,
          isDefaultPurchase:
              normalized.isDefaultPurchase ? w.id == id : w.isDefaultPurchase,
        ),
    ];

    state = updated;
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.masterData,
          action: isNew ? AuditAction.created : AuditAction.updated,
          severity: AuditSeverity.info,
          entityType: 'warehouse',
          entityId: id,
          entityCode: code,
          entityTitle: name,
          summaryAr: isNew
              ? 'إضافة مخزن جديد: $name ($code)'
              : 'تحديث بيانات المخزن: $name ($code)',
        );
    return null;
  }

  void toggleActive(String id) {
    final target = state.cast<WatadWarehouse?>().firstWhere(
          (w) => w?.id == id,
          orElse: () => null,
        );
    if (target == null) return;
    final toggled = target.copyWith(isActive: !target.isActive);
    state = [
      for (final w in state)
        if (w.id == id) toggled else w,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.masterData,
          action: AuditAction.statusChanged,
          severity: AuditSeverity.warning,
          entityType: 'warehouse',
          entityId: toggled.id,
          entityCode: toggled.code,
          entityTitle: toggled.name,
          summaryAr:
              '${toggled.isActive ? "تفعيل" : "تعطيل"} المخزن: ${toggled.name}',
        );
  }

  /// Safe delete: blocks deleting default POS or default Purchase warehouses.
  String? deleteWarehouse(String id) {
    final target = state.cast<WatadWarehouse?>().firstWhere(
          (w) => w?.id == id,
          orElse: () => null,
        );
    if (target == null) return null;
    if (target.isDefaultPos || target.isDefaultPurchase) {
      return 'لا يمكن حذف مخزن معيّن كافتراضي للكاشير أو المشتريات.';
    }
    state = state.where((w) => w.id != id).toList(growable: false);
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.masterData,
          action: AuditAction.deleted,
          severity: AuditSeverity.warning,
          entityType: 'warehouse',
          entityId: target.id,
          entityCode: target.code,
          entityTitle: target.name,
          summaryAr: 'حذف المخزن: ${target.name} (${target.code})',
        );
    return null;
  }
}

final warehousesProvider =
    NotifierProvider<WarehousesNotifier, List<WatadWarehouse>>(
  WarehousesNotifier.new,
);
