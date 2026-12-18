import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../models/master_data_models.dart';
import '../utils/merchandise_hierarchy_resolver.dart';

class CategoriesNotifier extends Notifier<List<WatadCategoryNode>> {
  int _seq = 1000;

  @override
  List<WatadCategoryNode> build() {
    return const [
      // 01 هايبر ماركت
      WatadCategoryNode(
        id: 'cat_01',
        code: '01',
        nameAr: 'هايبر ماركت',
        nameEn: 'Hypermarket',
        level: WatadCategoryLevel.division,
        sectorNature: WatadSectorNature.food,
        semanticColorKey: MasterSemanticColor.emerald,
        targetMarginPercent: 18.0,
        defaultVatPercent: 14.0,
        mockProductCount: 1420,
      ),
      WatadCategoryNode(
        id: 'cat_0101',
        code: '0101',
        nameAr: 'بقالة ومواد غذائية',
        nameEn: 'Grocery & Food',
        parentId: 'cat_01',
        level: WatadCategoryLevel.department,
        sectorNature: WatadSectorNature.food,
        semanticColorKey: MasterSemanticColor.emerald,
        targetMarginPercent: 16.5,
        defaultVatPercent: 14.0,
        mockProductCount: 860,
      ),
      WatadCategoryNode(
        id: 'cat_101',
        code: '101',
        nameAr: 'زيوت وسمن',
        nameEn: 'Oils & Ghee',
        parentId: 'cat_0101',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.food,
        semanticColorKey: MasterSemanticColor.emerald,
        targetMarginPercent: 12.0,
        defaultVatPercent: 14.0,
        mockProductCount: 64,
      ),
      WatadCategoryNode(
        id: 'cat_104',
        code: '104',
        nameAr: 'ألبان وأجبان',
        nameEn: 'Dairy & Cheese',
        parentId: 'cat_0101',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.food,
        semanticColorKey: MasterSemanticColor.teal,
        targetMarginPercent: 18.0,
        defaultVatPercent: 0.0,
        mockProductCount: 112,
      ),
      WatadCategoryNode(
        id: 'cat_105',
        code: '105',
        nameAr: 'معلبات',
        nameEn: 'Canned Food',
        parentId: 'cat_0101',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.food,
        semanticColorKey: MasterSemanticColor.emerald,
        targetMarginPercent: 17.0,
        defaultVatPercent: 14.0,
        mockProductCount: 74,
      ),
      WatadCategoryNode(
        id: 'cat_106',
        code: '106',
        nameAr: 'حلويات وشيبسي',
        nameEn: 'Snacks & Chips',
        parentId: 'cat_0101',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.food,
        semanticColorKey: MasterSemanticColor.amber,
        targetMarginPercent: 20.0,
        defaultVatPercent: 14.0,
        mockProductCount: 95,
      ),
      WatadCategoryNode(
        id: 'cat_108',
        code: '108',
        nameAr: 'مشروبات وسكر',
        nameEn: 'Beverages & Sugar',
        parentId: 'cat_0101',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.food,
        semanticColorKey: MasterSemanticColor.teal,
        targetMarginPercent: 15.0,
        defaultVatPercent: 14.0,
        mockProductCount: 82,
      ),
      WatadCategoryNode(
        id: 'cat_0102',
        code: '0102',
        nameAr: 'منظفات وعناية',
        nameEn: 'Detergents & Care',
        parentId: 'cat_01',
        level: WatadCategoryLevel.department,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.blue,
        targetMarginPercent: 22.0,
        defaultVatPercent: 14.0,
        mockProductCount: 340,
      ),
      WatadCategoryNode(
        id: 'cat_215',
        code: '215',
        nameAr: 'مساحيق غسيل',
        nameEn: 'Laundry Detergents',
        parentId: 'cat_0102',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.blue,
        targetMarginPercent: 20.0,
        defaultVatPercent: 14.0,
        mockProductCount: 48,
      ),

      // 02 أجهزة كهربائية ومنزلية
      WatadCategoryNode(
        id: 'cat_02',
        code: '02',
        nameAr: 'أجهزة كهربائية ومنزلية',
        nameEn: 'Home Appliances',
        level: WatadCategoryLevel.division,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.indigo,
        targetMarginPercent: 15.0,
        defaultVatPercent: 14.0,
        mockProductCount: 210,
      ),
      WatadCategoryNode(
        id: 'cat_0201',
        code: '0201',
        nameAr: 'أجهزة تكييف وتبريد',
        nameEn: 'Cooling & HVAC',
        parentId: 'cat_02',
        level: WatadCategoryLevel.department,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.indigo,
        targetMarginPercent: 14.0,
        defaultVatPercent: 14.0,
        mockProductCount: 45,
      ),
      WatadCategoryNode(
        id: 'cat_366',
        code: '366',
        nameAr: 'تكييفات',
        nameEn: 'Air Conditioners',
        parentId: 'cat_0201',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.indigo,
        targetMarginPercent: 14.0,
        defaultVatPercent: 14.0,
        mockProductCount: 18,
      ),

      // 03 أواني ومفروشات
      WatadCategoryNode(
        id: 'cat_03',
        code: '03',
        nameAr: 'أواني ومفروشات',
        nameEn: 'Cookware & Home',
        level: WatadCategoryLevel.division,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.blue,
        targetMarginPercent: 28.0,
        defaultVatPercent: 14.0,
        mockProductCount: 315,
      ),
      WatadCategoryNode(
        id: 'cat_0301',
        code: '0301',
        nameAr: 'أدوات مطبخ',
        nameEn: 'Kitchen Utensils',
        parentId: 'cat_03',
        level: WatadCategoryLevel.department,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.blue,
        targetMarginPercent: 28.0,
        defaultVatPercent: 14.0,
        mockProductCount: 120,
      ),
      WatadCategoryNode(
        id: 'cat_410',
        code: '410',
        nameAr: 'أطقم حلل',
        nameEn: 'Cookware Sets',
        parentId: 'cat_0301',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.blue,
        targetMarginPercent: 30.0,
        defaultVatPercent: 14.0,
        mockProductCount: 24,
      ),
      WatadCategoryNode(
        id: 'cat_0302',
        code: '0302',
        nameAr: 'مفروشات',
        nameEn: 'Linens & Bedding',
        parentId: 'cat_03',
        level: WatadCategoryLevel.department,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.indigo,
        targetMarginPercent: 32.0,
        defaultVatPercent: 14.0,
        mockProductCount: 85,
      ),
      WatadCategoryNode(
        id: 'cat_320',
        code: '320',
        nameAr: 'ملايات ومفروشات',
        nameEn: 'Bedsheets & Linens',
        parentId: 'cat_0302',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.indigo,
        targetMarginPercent: 32.0,
        defaultVatPercent: 14.0,
        mockProductCount: 36,
      ),

      // 04 مطعم وتجهيزات طازجة
      WatadCategoryNode(
        id: 'cat_04',
        code: '04',
        nameAr: 'مطعم وتجهيزات طازجة',
        nameEn: 'Fresh & Kitchen',
        level: WatadCategoryLevel.division,
        sectorNature: WatadSectorNature.freshKitchen,
        semanticColorKey: MasterSemanticColor.amber,
        targetMarginPercent: 35.0,
        defaultVatPercent: 14.0,
        mockProductCount: 165,
      ),
      WatadCategoryNode(
        id: 'cat_0401',
        code: '0401',
        nameAr: 'مخبوزات وحلواني',
        nameEn: 'Bakery & Pastry',
        parentId: 'cat_04',
        level: WatadCategoryLevel.department,
        sectorNature: WatadSectorNature.freshKitchen,
        semanticColorKey: MasterSemanticColor.amber,
        targetMarginPercent: 36.0,
        defaultVatPercent: 14.0,
        mockProductCount: 72,
      ),
      WatadCategoryNode(
        id: 'cat_501',
        code: '501',
        nameAr: 'مخبوزات طازجة',
        nameEn: 'Fresh Bakery',
        parentId: 'cat_0401',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.freshKitchen,
        semanticColorKey: MasterSemanticColor.amber,
        targetMarginPercent: 38.0,
        defaultVatPercent: 14.0,
        mockProductCount: 38,
      ),

      // 05 ملابس
      WatadCategoryNode(
        id: 'cat_05',
        code: '05',
        nameAr: 'ملابس',
        nameEn: 'Apparel',
        level: WatadCategoryLevel.division,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.teal,
        targetMarginPercent: 40.0,
        defaultVatPercent: 14.0,
        mockProductCount: 190,
      ),
      WatadCategoryNode(
        id: 'cat_0501',
        code: '0501',
        nameAr: 'ملابس رجالي وحريمي',
        nameEn: 'Men & Women Apparel',
        parentId: 'cat_05',
        level: WatadCategoryLevel.department,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.teal,
        targetMarginPercent: 40.0,
        defaultVatPercent: 14.0,
        mockProductCount: 110,
      ),
      WatadCategoryNode(
        id: 'cat_601',
        code: '601',
        nameAr: 'ملابس كاجوال',
        nameEn: 'Casual Wear',
        parentId: 'cat_0501',
        level: WatadCategoryLevel.group,
        sectorNature: WatadSectorNature.nonFood,
        semanticColorKey: MasterSemanticColor.teal,
        targetMarginPercent: 42.0,
        defaultVatPercent: 14.0,
        mockProductCount: 54,
      ),
    ];
  }

  List<WatadCategoryNode> childrenOf(String? parentId) {
    return state
        .where((n) => n.parentId == parentId)
        .toList(growable: false);
  }

  bool hasChildren(String id) => state.any((n) => n.parentId == id);

  /// Returns the breadcrumb path from root to [id].
  List<WatadCategoryNode> breadcrumbFor(String id) {
    final map = {for (final n in state) n.id: n};
    final path = <WatadCategoryNode>[];
    var current = map[id];
    var guard = 0;
    while (current != null && guard < 10) {
      path.insert(0, current);
      current = current.parentId != null ? map[current.parentId] : null;
      guard++;
    }
    return path;
  }

  /// Creates or updates a category node, validating unique numeric code and
  /// strict 3-level hierarchy depth (`القطاع -> القسم -> المجموعة`).
  ({String? error, WatadCategoryNode? saved}) saveNode(
    WatadCategoryNode input, {
    bool isNew = false,
  }) {
    final code = input.code.trim();
    final nameAr = input.nameAr.trim();
    if (code.isEmpty || nameAr.isEmpty) {
      return (error: 'يرجى إدخال الكود الرقمي والاسم العربي.', saved: null);
    }

    // Enforce max 3-level depth
    if (input.level == WatadCategoryLevel.division && input.parentId != null) {
      return (error: 'القطاع الرئيسي لا يمكن أن يتبع تصنيفاً أعلى.', saved: null);
    }
    if (input.level == WatadCategoryLevel.department) {
      final parent = state.cast<WatadCategoryNode?>().firstWhere(
            (n) => n?.id == input.parentId,
            orElse: () => null,
          );
      if (parent == null || parent.level != WatadCategoryLevel.division) {
        return (error: 'القسم يجب أن يتبع قطاعاً رئيسياً (المستوى 1).', saved: null);
      }
    }
    if (input.level == WatadCategoryLevel.group) {
      final parent = state.cast<WatadCategoryNode?>().firstWhere(
            (n) => n?.id == input.parentId,
            orElse: () => null,
          );
      if (parent == null || parent.level != WatadCategoryLevel.department) {
        return (
          error: 'المجموعة يجب أن تتبع قسماً رئيسياً (المستوى 2) — الحد الأقصى 3 مستويات.',
          saved: null,
        );
      }
    }

    final duplicateCode = state.any(
      (n) => n.id != input.id && n.code.toLowerCase() == code.toLowerCase(),
    );
    if (duplicateCode) {
      return (error: 'الكود الرقمي ($code) مستخدم في تصنيف آخر.', saved: null);
    }

    var id = input.id;
    if (isNew) {
      do {
        id = 'cat_${++_seq}';
      } while (state.any((n) => n.id == id));
    }
    final saved = input.copyWith(id: id, code: code, nameAr: nameAr);

    if (isNew) {
      state = [...state, saved];
    } else {
      state = [
        for (final n in state)
          if (n.id == id) saved else n,
      ];
    }
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.masterData,
          action: isNew ? AuditAction.created : AuditAction.updated,
          severity: AuditSeverity.info,
          entityType: 'category',
          entityId: saved.id,
          entityCode: saved.code,
          entityTitle: saved.nameAr,
          summaryAr: isNew
              ? 'إضافة تصنيف جديد: ${saved.nameAr} (${saved.code})'
              : 'تحديث بيانات التصنيف: ${saved.nameAr} (${saved.code})',
        );
    return (error: null, saved: saved);
  }

  /// Safe delete: blocks deletion if the node has child categories.
  String? deleteNode(String id) {
    if (hasChildren(id)) {
      return 'لا يمكن حذف هذا التصنيف لوجود مجموعات أو أقسام فرعية تابعة له.';
    }
    final target = state.cast<WatadCategoryNode?>().firstWhere(
          (n) => n?.id == id,
          orElse: () => null,
        );
    state = state.where((n) => n.id != id).toList(growable: false);
    if (target != null) {
      ref.read(auditLogProvider.notifier).record(
            module: AuditModule.masterData,
            action: AuditAction.deleted,
            severity: AuditSeverity.warning,
            entityType: 'category',
            entityId: target.id,
            entityCode: target.code,
            entityTitle: target.nameAr,
            summaryAr: 'حذف التصنيف: ${target.nameAr} (${target.code})',
          );
    }
    return null;
  }
}

final categoriesProvider =
    NotifierProvider<CategoriesNotifier, List<WatadCategoryNode>>(
  CategoriesNotifier.new,
);

/// Derived O(1) 3-level Merchandise Hierarchy Resolver watching [categoriesProvider].
final merchandiseHierarchyProvider = Provider<MerchandiseHierarchyResolver>((ref) {
  final nodes = ref.watch(categoriesProvider);
  return MerchandiseHierarchyResolver(nodes);
});
