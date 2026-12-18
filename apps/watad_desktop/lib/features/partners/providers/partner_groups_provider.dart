import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../master_data/models/master_data_models.dart';
import '../models/partner_models.dart';

class PartnerGroupsNotifier extends Notifier<List<WatadPartnerGroup>> {
  int _seq = 1000;

  @override
  List<WatadPartnerGroup> build() {
    return const [
      // ═══════════════════════════════════════════════════════════════════════
      // Supplier Groups Tree (مجموعات الموردين)
      // ═══════════════════════════════════════════════════════════════════════
      WatadPartnerGroup(
        id: 'sg_10',
        code: '10',
        nameAr: 'موردو أغذية وبقالة',
        nameEn: 'Food & Grocery Suppliers',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.emerald,
        defaultPaymentPolicy: PaymentPolicy.credit,
        defaultPaymentDays: 21,
        defaultInvoiceDiscountPercent: 1.5,
      ),
      WatadPartnerGroup(
        id: 'sg_101',
        code: '101',
        nameAr: 'شركات مصنّعة',
        nameEn: 'Manufacturers',
        parentId: 'sg_10',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.emerald,
        defaultPaymentPolicy: PaymentPolicy.credit,
        defaultPaymentDays: 30,
        defaultInvoiceDiscountPercent: 2.0,
      ),
      WatadPartnerGroup(
        id: 'sg_102',
        code: '102',
        nameAr: 'موزعون وتجار جملة',
        nameEn: 'Distributors & Wholesalers',
        parentId: 'sg_10',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.emerald,
        defaultPaymentPolicy: PaymentPolicy.credit,
        defaultPaymentDays: 15,
        defaultInvoiceDiscountPercent: 1.0,
      ),
      WatadPartnerGroup(
        id: 'sg_20',
        code: '20',
        nameAr: 'منظفات وعناية وورقيات',
        nameEn: 'Detergents, Care & Paper',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.blue,
        defaultPaymentPolicy: PaymentPolicy.credit,
        defaultPaymentDays: 30,
        defaultInvoiceDiscountPercent: 2.0,
      ),
      WatadPartnerGroup(
        id: 'sg_201',
        code: '201',
        nameAr: 'شركات منظفات كبرى',
        nameEn: 'Major Detergent Brands',
        parentId: 'sg_20',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.blue,
        defaultPaymentPolicy: PaymentPolicy.credit,
        defaultPaymentDays: 30,
        defaultInvoiceDiscountPercent: 2.5,
      ),
      WatadPartnerGroup(
        id: 'sg_30',
        code: '30',
        nameAr: 'أجهزة كهربائية وأواني',
        nameEn: 'Appliances & Kitchenware',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.indigo,
        defaultPaymentPolicy: PaymentPolicy.credit,
        defaultPaymentDays: 45,
        defaultInvoiceDiscountPercent: 1.5,
      ),
      WatadPartnerGroup(
        id: 'sg_301',
        code: '301',
        nameAr: 'توكيلات أجهزة منزلية',
        nameEn: 'Home Appliance Agencies',
        parentId: 'sg_30',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.indigo,
        defaultPaymentPolicy: PaymentPolicy.credit,
        defaultPaymentDays: 45,
        defaultInvoiceDiscountPercent: 2.0,
      ),
      WatadPartnerGroup(
        id: 'sg_40',
        code: '40',
        nameAr: 'موردو فريش وألبان يومية',
        nameEn: 'Fresh & Daily Dairy',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.teal,
        defaultPaymentPolicy: PaymentPolicy.cash,
        defaultPaymentDays: 7,
        defaultInvoiceDiscountPercent: 0.5,
      ),
      WatadPartnerGroup(
        id: 'sg_401',
        code: '401',
        nameAr: 'ألبان وأجبان',
        nameEn: 'Dairy & Cheese',
        parentId: 'sg_40',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.teal,
        defaultPaymentPolicy: PaymentPolicy.credit,
        defaultPaymentDays: 14,
        defaultInvoiceDiscountPercent: 1.0,
      ),
      WatadPartnerGroup(
        id: 'sg_402',
        code: '402',
        nameAr: 'مخبوزات وطازج',
        nameEn: 'Bakery & Fresh',
        parentId: 'sg_40',
        kind: PartnerGroupKind.supplierGroup,
        semanticColorKey: MasterSemanticColor.teal,
        defaultPaymentPolicy: PaymentPolicy.cash,
        defaultPaymentDays: 0,
        defaultInvoiceDiscountPercent: 0.0,
      ),

      // ═══════════════════════════════════════════════════════════════════════
      // Customer Groups Tree (مجموعات العملاء)
      // ═══════════════════════════════════════════════════════════════════════
      WatadPartnerGroup(
        id: 'cg_10',
        code: '10',
        nameAr: 'عملاء قطاعي وولاء',
        nameEn: 'Retail & Loyalty',
        kind: PartnerGroupKind.customerGroup,
        semanticColorKey: MasterSemanticColor.emerald,
        defaultPriceTier: PriceTier.retail,
        defaultAllowCredit: false,
        defaultCreditLimit: 0,
        defaultDiscountPercent: 0,
      ),
      WatadPartnerGroup(
        id: 'cg_101',
        code: '101',
        nameAr: 'عملاء VIP',
        nameEn: 'VIP Customers',
        parentId: 'cg_10',
        kind: PartnerGroupKind.customerGroup,
        semanticColorKey: MasterSemanticColor.emerald,
        defaultPriceTier: PriceTier.retail,
        defaultAllowCredit: false,
        defaultCreditLimit: 0,
        defaultDiscountPercent: 3.0,
      ),
      WatadPartnerGroup(
        id: 'cg_102',
        code: '102',
        nameAr: 'عملاء التوصيل والواتساب',
        nameEn: 'Delivery & WhatsApp',
        parentId: 'cg_10',
        kind: PartnerGroupKind.customerGroup,
        semanticColorKey: MasterSemanticColor.emerald,
        defaultPriceTier: PriceTier.retail,
        defaultAllowCredit: false,
        defaultCreditLimit: 0,
        defaultDiscountPercent: 0,
      ),
      WatadPartnerGroup(
        id: 'cg_20',
        code: '20',
        nameAr: 'عملاء جملة ونص جملة',
        nameEn: 'Wholesale & Semi-Wholesale',
        kind: PartnerGroupKind.customerGroup,
        semanticColorKey: MasterSemanticColor.blue,
        defaultPriceTier: PriceTier.semiWholesale,
        defaultAllowCredit: true,
        defaultCreditLimit: 25000,
        defaultDiscountPercent: 1.5,
      ),
      WatadPartnerGroup(
        id: 'cg_201',
        code: '201',
        nameAr: 'بقالات وتجار',
        nameEn: 'Groceries & Traders',
        parentId: 'cg_20',
        kind: PartnerGroupKind.customerGroup,
        semanticColorKey: MasterSemanticColor.blue,
        defaultPriceTier: PriceTier.wholesale,
        defaultAllowCredit: true,
        defaultCreditLimit: 50000,
        defaultDiscountPercent: 2.0,
      ),
      WatadPartnerGroup(
        id: 'cg_202',
        code: '202',
        nameAr: 'مطاعم وكافيهات',
        nameEn: 'Restaurants & Cafes',
        parentId: 'cg_20',
        kind: PartnerGroupKind.customerGroup,
        semanticColorKey: MasterSemanticColor.blue,
        defaultPriceTier: PriceTier.semiWholesale,
        defaultAllowCredit: true,
        defaultCreditLimit: 25000,
        defaultDiscountPercent: 1.5,
      ),
      WatadPartnerGroup(
        id: 'cg_30',
        code: '30',
        nameAr: 'شركات وتعاقدات',
        nameEn: 'Corporate & Contracts',
        kind: PartnerGroupKind.customerGroup,
        semanticColorKey: MasterSemanticColor.indigo,
        defaultPriceTier: PriceTier.wholesale,
        defaultAllowCredit: true,
        defaultCreditLimit: 100000,
        defaultDiscountPercent: 2.5,
      ),
      WatadPartnerGroup(
        id: 'cg_40',
        code: '40',
        nameAr: 'حسابات موظفين',
        nameEn: 'Employee Accounts',
        kind: PartnerGroupKind.customerGroup,
        semanticColorKey: MasterSemanticColor.amber,
        defaultPriceTier: PriceTier.retail,
        defaultAllowCredit: true,
        defaultCreditLimit: 3000,
        defaultDiscountPercent: 5.0,
      ),
    ];
  }

  static final RegExp _numericCodePattern = RegExp(r'^\d+$');

  List<WatadPartnerGroup> groupsForKind(PartnerGroupKind kind) {
    return state.where((g) => g.kind == kind).toList(growable: false);
  }

  WatadPartnerGroup? byId(String? id) {
    if (id == null) return null;
    for (final g in state) {
      if (g.id == id) return g;
    }
    return null;
  }

  bool hasChildren(String groupId) {
    return state.any((g) => g.parentId == groupId);
  }

  List<WatadPartnerGroup> childrenOf(PartnerGroupKind kind, String? parentId) {
    final items = state
        .where((g) => g.kind == kind && g.parentId == parentId)
        .toList();
    items.sort((a, b) => a.code.compareTo(b.code));
    return items;
  }

  List<WatadPartnerGroup> ancestorsOf(String? groupId) {
    final chain = <WatadPartnerGroup>[];
    final visited = <String>{};
    var currentId = groupId;
    while (currentId != null && !visited.contains(currentId)) {
      visited.add(currentId);
      final node = byId(currentId);
      if (node == null) break;
      chain.insert(0, node);
      currentId = node.parentId;
    }
    return chain;
  }

  List<WatadPartnerGroup> search(PartnerGroupKind kind, String query) {
    final q = query.trim().toLowerCase();
    final scoped = groupsForKind(kind);
    if (q.isEmpty) return scoped;
    return scoped
        .where(
          (g) =>
              g.code.toLowerCase().contains(q) ||
              g.nameAr.toLowerCase().contains(q) ||
              g.nameEn.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  /// Creates or updates a partner group node. Returns an Arabic error string on
  /// validation failure, or `null` on success.
  String? upsertGroup(WatadPartnerGroup input) {
    final code = input.code.trim();
    final nameAr = input.nameAr.trim();

    if (code.isEmpty || !_numericCodePattern.hasMatch(code)) {
      return 'الكود الرقمي للمجموعة مطلوب ويجب أن يتكون من أرقام فقط.';
    }
    if (nameAr.isEmpty) {
      return 'الاسم العربي للمجموعة مطلوب.';
    }
    final duplicate = state.any(
      (g) =>
          g.kind == input.kind &&
          g.code == code &&
          g.id != input.id,
    );
    if (duplicate) {
      return 'الكود الرقمي ($code) مستخدم بالفعل في هذه الشجرة.';
    }

    if (input.id.isEmpty) {
      final newId =
          '${input.kind == PartnerGroupKind.supplierGroup ? 'sg' : 'cg'}_${++_seq}';
      state = [
        ...state,
        input.copyWith(id: newId, code: code, nameAr: nameAr),
      ];
      return null;
    }

    state = [
      for (final g in state)
        if (g.id == input.id)
          input.copyWith(code: code, nameAr: nameAr)
        else
          g,
    ];
    return null;
  }

  /// Safe delete: blocks deleting nodes that have child groups or linked partners.
  String? deleteGroup(
    String groupId, {
    required int assignedPartnerCount,
  }) {
    if (hasChildren(groupId)) {
      return 'لا يمكن حذف مجموعة تحتوي على مجموعات فرعية تابعة لها.';
    }
    if (assignedPartnerCount > 0) {
      return 'لا يمكن حذف مجموعة مرتبطة بعدد ($assignedPartnerCount) شريك/حساب.';
    }
    state = state.where((g) => g.id != groupId).toList(growable: false);
    return null;
  }
}

final partnerGroupsProvider =
    NotifierProvider<PartnerGroupsNotifier, List<WatadPartnerGroup>>(
  PartnerGroupsNotifier.new,
);
