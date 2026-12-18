import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../audit/utils/audit_diff_engine.dart';
import '../models/partner_models.dart';

class PartnersNotifier extends Notifier<List<WatadPartner>> {
  int _seq = 500;
  static final RegExp _numericCodePattern = RegExp(r'^\d+$');

  @override
  List<WatadPartner> build() {
    final now = DateTime(2026, 11, 29, 10, 0);
    return [
      // ═══════════════════════════════════════════════════════════════════════
      // 1–5: Pure Suppliers (matching seeded products + rebate agreements)
      // ═══════════════════════════════════════════════════════════════════════
      WatadPartner(
        id: 'prt_sup_1',
        code: '20001',
        role: PartnerRole.supplier,
        nameAr: 'شيبسي مصر للصناعات الغذائية',
        tradeName: 'Chipsy Egypt (PepsiCo)',
        extraDescription: 'سناكس ومقرمشات — توريد أسبوعي مباشر',
        phone: '01001122334',
        whatsapp: '01001122334',
        governorate: 'الجيزة',
        address: 'المنطقة الصناعية — السادس من أكتوبر',
        supplierGroupId: 'sg_101',
        supplierType: SupplierType.manufacturer,
        paymentPolicy: PaymentPolicy.credit,
        paymentDays: 30,
        visitDays: const ['الأحد', 'الأربعاء'],
        acceptsExpiredReturns: true,
        contacts: const [
          PartnerContactPerson(
            name: 'أحمد محمود',
            roleTitle: 'مندوب مبيعات كبار العملاء',
            phone: '01009988771',
            whatsapp: '01009988771',
            isPrimary: true,
          ),
          PartnerContactPerson(
            name: 'كريم عادل',
            roleTitle: 'مشرف التوزيع',
            phone: '01012233445',
          ),
        ],
        rebateAgreement: const SupplierRebateAgreement(
          invoiceDiscountPercent: 2.0,
          earlyPaymentDiscountPercent: 1.0,
          monthlyTarget: 150000,
          yearlyTarget: 1800000,
          targetBonusPercent: 3.0,
          agreementNotes: 'بونص سنوي 3% يُصرف ربع سنوياً عند تحقيق التارجت.',
        ),
        payableBalance: 48500,
        taxRegistrationNo: '100-442-819',
        commercialRegisterNo: '88214',
        vatRegistered: true,
        withholdingTaxPercent: 1.0,
        bankName: 'البنك التجاري الدولي CIB',
        performance: PartnerPerformanceStats(
          monthlyPurchases: 162400, // 108.3% achieved!
          yearlyPurchases: 1640000,
          totalDiscountsEarned: 49200,
          monthlyOrdersCount: 9,
          yearlyOrdersCount: 98,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_sup_2',
        code: '20002',
        role: PartnerRole.supplier,
        nameAr: 'جهينة للصناعات الغذائية',
        tradeName: 'Juhayna Food Industries',
        extraDescription: 'ألبان وعصائر وزبادي — مبرد يومي',
        phone: '01022334455',
        whatsapp: '01022334455',
        governorate: 'الجيزة',
        address: 'المنطقة الصناعية الرابعة — 6 أكتوبر',
        supplierGroupId: 'sg_401',
        supplierType: SupplierType.manufacturer,
        paymentPolicy: PaymentPolicy.credit,
        paymentDays: 14,
        visitDays: const ['السبت', 'الاثنين', 'الأربعاء'],
        acceptsExpiredReturns: true,
        contacts: const [
          PartnerContactPerson(
            name: 'محمد سامي',
            roleTitle: 'مندوب خط الصباح',
            phone: '01022334499',
            whatsapp: '01022334499',
            isPrimary: true,
          ),
        ],
        rebateAgreement: const SupplierRebateAgreement(
          invoiceDiscountPercent: 1.5,
          earlyPaymentDiscountPercent: 0.5,
          monthlyTarget: 200000,
          yearlyTarget: 2400000,
          targetBonusPercent: 2.5,
          agreementNotes: 'استبدال فوري للمنتهيات قبل انتهاء الصلاحية بأسبوع.',
        ),
        payableBalance: 74200,
        taxRegistrationNo: '204-771-305',
        vatRegistered: true,
        withholdingTaxPercent: 1.0,
        performance: PartnerPerformanceStats(
          monthlyPurchases: 178500, // 89.25% near target
          yearlyPurchases: 2150000,
          totalDiscountsEarned: 38400,
          monthlyOrdersCount: 14,
          yearlyOrdersCount: 160,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_sup_3',
        code: '20003',
        role: PartnerRole.supplier,
        nameAr: 'أرما للصناعات الغذائية (كريستال)',
        tradeName: 'Arma Food Industries',
        extraDescription: 'زيوت ذرة وعباد شمس وسمن نباتي',
        phone: '01114455667',
        whatsapp: '01114455667',
        governorate: 'الشرقية',
        address: 'العاشر من رمضان — المنطقة الصناعية A1',
        supplierGroupId: 'sg_101',
        supplierType: SupplierType.manufacturer,
        paymentPolicy: PaymentPolicy.credit,
        paymentDays: 30,
        visitDays: const ['الثلاثاء'],
        acceptsExpiredReturns: false,
        contacts: const [
          PartnerContactPerson(
            name: 'تامر إبراهيم',
            roleTitle: 'مدير حسابات الهايبر',
            phone: '01114455600',
            isPrimary: true,
          ),
        ],
        rebateAgreement: const SupplierRebateAgreement(
          invoiceDiscountPercent: 2.5,
          earlyPaymentDiscountPercent: 1.0,
          monthlyTarget: 250000,
          yearlyTarget: 3000000,
          targetBonusPercent: 3.5,
          agreementNotes: 'دعم إضافي على عروض المجلة الشهرية.',
        ),
        payableBalance: 112000,
        taxRegistrationNo: '311-509-214',
        vatRegistered: true,
        withholdingTaxPercent: 1.0,
        performance: PartnerPerformanceStats(
          monthlyPurchases: 265000, // 106% achieved!
          yearlyPurchases: 3120000, // 104% achieved!
          totalDiscountsEarned: 96500,
          monthlyOrdersCount: 6,
          yearlyOrdersCount: 74,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_sup_4',
        code: '20004',
        role: PartnerRole.supplier,
        nameAr: 'شركة الضحى للمواد الغذائية',
        tradeName: 'El Doha Food Co.',
        extraDescription: 'أرز، مكرونة، وبقوليات معبأة',
        phone: '01223344556',
        whatsapp: '01223344556',
        governorate: 'القاهرة',
        address: 'مدينة العبور — المنطقة الصناعية الأولى',
        supplierGroupId: 'sg_101',
        supplierType: SupplierType.manufacturer,
        paymentPolicy: PaymentPolicy.credit,
        paymentDays: 21,
        visitDays: const ['الأحد', 'الخميس'],
        contacts: const [
          PartnerContactPerson(
            name: 'حسام الدين',
            roleTitle: 'مندوب جملة وتجزئة',
            phone: '01223344599',
            isPrimary: true,
          ),
        ],
        rebateAgreement: const SupplierRebateAgreement(
          invoiceDiscountPercent: 1.5,
          monthlyTarget: 120000,
          yearlyTarget: 1440000,
          targetBonusPercent: 2.0,
        ),
        payableBalance: 34800,
        vatRegistered: true,
        withholdingTaxPercent: 1.0,
        performance: PartnerPerformanceStats(
          monthlyPurchases: 92000, // 76.7%
          yearlyPurchases: 1050000,
          totalDiscountsEarned: 18500,
          monthlyOrdersCount: 5,
          yearlyOrdersCount: 56,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_sup_5',
        code: '20005',
        role: PartnerRole.supplier,
        nameAr: 'العربي جروب (تورنيدو)',
        tradeName: 'ELARABY Group',
        extraDescription: 'أجهزة كهربائية وتكييفات — ضمان الوكيل',
        phone: '01099887766',
        whatsapp: '01099887766',
        governorate: 'القليوبية',
        address: 'قليوب — طريق مصر الإسكندرية الزراعي',
        supplierGroupId: 'sg_301',
        supplierType: SupplierType.manufacturer,
        paymentPolicy: PaymentPolicy.credit,
        paymentDays: 45,
        visitDays: const ['الأربعاء'],
        acceptsExpiredReturns: false,
        contacts: const [
          PartnerContactPerson(
            name: 'وليد عبد الرحمن',
            roleTitle: 'مسؤول مبيعات المعارض',
            phone: '01099887700',
            isPrimary: true,
          ),
        ],
        rebateAgreement: const SupplierRebateAgreement(
          invoiceDiscountPercent: 2.0,
          earlyPaymentDiscountPercent: 1.5,
          monthlyTarget: 300000,
          yearlyTarget: 3600000,
          targetBonusPercent: 4.0,
        ),
        payableBalance: 185400,
        taxRegistrationNo: '402-118-900',
        vatRegistered: true,
        withholdingTaxPercent: 1.0,
        performance: PartnerPerformanceStats(
          monthlyPurchases: 264000, // 88% near target
          yearlyPurchases: 2890000,
          totalDiscountsEarned: 72000,
          monthlyOrdersCount: 4,
          yearlyOrdersCount: 41,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_sup_6',
        code: '20006',
        role: PartnerRole.supplier,
        nameAr: 'شركة بروكتر آند جامبل مصر (أريال)',
        tradeName: 'P&G Egypt Distributors',
        extraDescription: 'مساحيق غسيل وعناية شخصية',
        phone: '01066554433',
        governorate: 'القاهرة',
        address: 'القاهرة الجديدة — التجمع الخامس',
        supplierGroupId: 'sg_201',
        supplierType: SupplierType.distributor,
        paymentPolicy: PaymentPolicy.credit,
        paymentDays: 30,
        contacts: const [
          PartnerContactPerson(
            name: 'ياسر نبيل',
            roleTitle: 'مندوب منظفات',
            phone: '01066554400',
            isPrimary: true,
          ),
        ],
        rebateAgreement: const SupplierRebateAgreement(
          invoiceDiscountPercent: 2.5,
          monthlyTarget: 140000,
          yearlyTarget: 1680000,
          targetBonusPercent: 2.5,
        ),
        payableBalance: 0,
        isActive: false, // inactive sample to test status filter
        performance: PartnerPerformanceStats(
          monthlyPurchases: 42000,
          yearlyPurchases: 780000,
          totalDiscountsEarned: 19500,
          monthlyOrdersCount: 2,
          yearlyOrdersCount: 30,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),

      // ═══════════════════════════════════════════════════════════════════════
      // 7–8: Dual Partners (Role = both: مورد وعميل)
      // ═══════════════════════════════════════════════════════════════════════
      WatadPartner(
        id: 'prt_dual_1',
        code: '20007',
        role: PartnerRole.both,
        nameAr: 'الفتح لتجارة الألبان والأجبان',
        tradeName: 'El Fath Dairy Trading',
        extraDescription: 'مورد أجبان رومي وبلدي + عميل جملة سمن وزيوت',
        phone: '01122003344',
        whatsapp: '01122003344',
        governorate: 'الدقهلية',
        address: 'المنصورة — سوق الجملة التجاري',
        supplierGroupId: 'sg_401',
        customerGroupId: 'cg_201',
        supplierType: SupplierType.wholesaler,
        paymentPolicy: PaymentPolicy.credit,
        paymentDays: 15,
        visitDays: const ['السبت', 'الثلاثاء'],
        contacts: const [
          PartnerContactPerson(
            name: 'الحاج فتحي السيد',
            roleTitle: 'المدير المسؤول',
            phone: '01122003344',
            isPrimary: true,
          ),
        ],
        rebateAgreement: const SupplierRebateAgreement(
          invoiceDiscountPercent: 1.0,
          monthlyTarget: 90000,
          yearlyTarget: 1080000,
          targetBonusPercent: 2.0,
        ),
        customerType: CustomerType.wholesaler,
        priceTier: PriceTier.wholesale,
        fixedDiscountPercent: 1.5,
        allowCredit: true,
        creditLimit: 45000,
        creditOverLimitAction: CreditOverLimitAction.supervisorPin,
        creditGraceDays: 14,
        payableBalance: 29400,
        receivableBalance: 18200,
        performance: PartnerPerformanceStats(
          monthlyPurchases: 94500, // 105% achieved!
          yearlyPurchases: 980000,
          monthlySales: 62000,
          yearlySales: 640000,
          monthlyTargetSales: 50000,
          yearlyTargetSales: 600000,
          totalDiscountsEarned: 14200,
          monthlyOrdersCount: 8,
          yearlyOrdersCount: 84,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_dual_2',
        code: '20008',
        role: PartnerRole.both,
        nameAr: 'الشركة المتحدة للتوزيع',
        tradeName: 'United Distribution Co.',
        extraDescription: 'موزع بقالة ومشروبات + عميل تعاقدات توريد',
        phone: '01033445566',
        whatsapp: '01033445566',
        governorate: 'القاهرة',
        address: 'مدينة نصر — المنطقة الحرة',
        supplierGroupId: 'sg_102',
        customerGroupId: 'cg_30',
        supplierType: SupplierType.distributor,
        paymentPolicy: PaymentPolicy.credit,
        paymentDays: 21,
        visitDays: const ['الاثنين', 'الخميس'],
        contacts: const [
          PartnerContactPerson(
            name: 'شريف منصور',
            roleTitle: 'مدير التعاقدات',
            phone: '01033445501',
            isPrimary: true,
          ),
        ],
        rebateAgreement: const SupplierRebateAgreement(
          invoiceDiscountPercent: 1.5,
          monthlyTarget: 110000,
          yearlyTarget: 1320000,
          targetBonusPercent: 2.0,
        ),
        customerType: CustomerType.company,
        priceTier: PriceTier.wholesale,
        fixedDiscountPercent: 2.0,
        allowCredit: true,
        creditLimit: 80000,
        creditOverLimitAction: CreditOverLimitAction.warnOnly,
        creditGraceDays: 30,
        payableBalance: 41000,
        receivableBalance: 35600,
        performance: PartnerPerformanceStats(
          monthlyPurchases: 96000, // 87.3% near target
          yearlyPurchases: 1140000,
          monthlySales: 84000,
          yearlySales: 910000,
          monthlyTargetSales: 80000,
          yearlyTargetSales: 960000,
          totalDiscountsEarned: 21400,
          monthlyOrdersCount: 7,
          yearlyOrdersCount: 78,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),

      // ═══════════════════════════════════════════════════════════════════════
      // 9–13: Pure Customers (Retail VIP, Delivery, Wholesale, Restaurant, Over-Limit)
      // ═══════════════════════════════════════════════════════════════════════
      WatadPartner(
        id: 'prt_cus_1',
        code: '30001',
        role: PartnerRole.customer,
        nameAr: 'د. سارة عبد الله المنياوي',
        extraDescription: 'عميل VIP — طلبات منزلية أسبوعية',
        phone: '01015566778',
        whatsapp: '01015566778',
        governorate: 'القاهرة',
        address: 'مصر الجديدة — شارع الثورة',
        customerGroupId: 'cg_101',
        customerType: CustomerType.individual,
        priceTier: PriceTier.retail,
        fixedDiscountPercent: 3.0,
        allowCredit: false,
        loyaltyCardCode: '88001001',
        loyaltyPoints: 4250,
        deliveryAddresses: const [
          PartnerDeliveryAddress(
            label: 'المنزل',
            area: 'مصر الجديدة',
            streetDetails: '42 شارع الثورة — الدور الرابع',
            landmark: 'أمام سنترال الماظة',
            deliveryFee: 25,
            isDefault: true,
          ),
        ],
        cashierPopupNote: 'تفضل الأكياس الورقية للألبان والمخبوزات.',
        performance: PartnerPerformanceStats(
          monthlySales: 14800,
          yearlySales: 168500,
          monthlyOrdersCount: 6,
          yearlyOrdersCount: 68,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_cus_2',
        code: '30002',
        role: PartnerRole.customer,
        nameAr: 'م. خالد مصطفى الشافعي',
        extraDescription: 'عميل توصيل واتساب — عنوانان مسجلان',
        phone: '01144332211',
        whatsapp: '01144332211',
        governorate: 'الجيزة',
        address: 'المهندسين — شارع جامعة الدول',
        customerGroupId: 'cg_102',
        customerType: CustomerType.individual,
        priceTier: PriceTier.retail,
        allowCredit: false,
        loyaltyCardCode: '88001002',
        loyaltyPoints: 1180,
        deliveryAddresses: const [
          PartnerDeliveryAddress(
            label: 'المنزل',
            area: 'المهندسين',
            streetDetails: '18 شارع سوريا — شقة 7',
            landmark: 'بجوار صيدلية سيف',
            deliveryFee: 30,
            isDefault: true,
          ),
          PartnerDeliveryAddress(
            label: 'المكتب',
            area: 'الدقي',
            streetDetails: '105 شارع التحرير — برج الأطباء',
            landmark: 'أمام محطة مترو الدقي',
            deliveryFee: 35,
          ),
        ],
        performance: PartnerPerformanceStats(
          monthlySales: 7650,
          yearlySales: 79400,
          monthlyOrdersCount: 4,
          yearlyOrdersCount: 43,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_cus_3',
        code: '30003',
        role: PartnerRole.customer,
        nameAr: 'أسواق البركة للبقالة',
        tradeName: 'El Baraka Minimarket',
        extraDescription: 'بقالة جملة — سحب أسبوعي زيوت وسكر وأرز',
        phone: '01277889900',
        whatsapp: '01277889900',
        governorate: 'القاهرة',
        address: 'مدينة نصر — الحي العاشر',
        customerGroupId: 'cg_201',
        customerType: CustomerType.wholesaler,
        priceTier: PriceTier.wholesale,
        fixedDiscountPercent: 2.0,
        allowCredit: true,
        creditLimit: 50000,
        creditOverLimitAction: CreditOverLimitAction.block,
        creditGraceDays: 14,
        receivableBalance: 32500, // 65% usage
        deliveryAddresses: const [
          PartnerDeliveryAddress(
            label: 'المحل الرئيسي',
            area: 'الحي العاشر',
            streetDetails: 'شارع مهدي عرفة — محل 3',
            deliveryFee: 0,
            isDefault: true,
          ),
        ],
        performance: PartnerPerformanceStats(
          monthlySales: 118000,
          yearlySales: 1320000,
          monthlyTargetSales: 100000,
          yearlyTargetSales: 1200000,
          monthlyOrdersCount: 9,
          yearlyOrdersCount: 102,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_cus_4',
        code: '30004',
        role: PartnerRole.customer,
        nameAr: 'مطاعم ومشويات الأصيل',
        tradeName: 'El Aseel Grill',
        extraDescription: 'تجاوز حد الائتمان — مراجعة التحصيل قبل الصرف',
        phone: '01088776655',
        whatsapp: '01088776655',
        governorate: 'القاهرة',
        address: 'العباسية — ميدان الجيش',
        customerGroupId: 'cg_202',
        customerType: CustomerType.company,
        priceTier: PriceTier.semiWholesale,
        fixedDiscountPercent: 1.5,
        allowCredit: true,
        creditLimit: 25000,
        creditOverLimitAction: CreditOverLimitAction.supervisorPin,
        creditGraceDays: 7,
        receivableBalance: 31400, // OVER LIMIT (125.6%)!
        cashierPopupNote: 'العميل متجاوز حد الائتمان — يلزم تحصيل دفعة أو كارت مشرف.',
        deliveryAddresses: const [
          PartnerDeliveryAddress(
            label: 'المطبخ المركزي',
            area: 'العباسية',
            streetDetails: '12 شارع سليم عبده',
            deliveryFee: 40,
            isDefault: true,
          ),
        ],
        performance: PartnerPerformanceStats(
          monthlySales: 46200,
          yearlySales: 512000,
          monthlyTargetSales: 45000,
          yearlyTargetSales: 540000,
          monthlyOrdersCount: 11,
          yearlyOrdersCount: 125,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
      WatadPartner(
        id: 'prt_cus_5',
        code: '30005',
        role: PartnerRole.customer,
        nameAr: 'أحمد حسن (موظف)',
        extraDescription: 'حساب موظف — خصم شهري من الراتب',
        phone: '01554433221',
        governorate: 'القاهرة',
        address: 'شبرا مصر',
        customerGroupId: 'cg_40',
        customerType: CustomerType.employee,
        priceTier: PriceTier.retail,
        fixedDiscountPercent: 5.0,
        allowCredit: true,
        creditLimit: 3000,
        creditOverLimitAction: CreditOverLimitAction.block,
        creditGraceDays: 30,
        receivableBalance: 1150,
        performance: PartnerPerformanceStats(
          monthlySales: 2450,
          yearlySales: 26800,
          monthlyOrdersCount: 5,
          yearlyOrdersCount: 52,
          lastTransactionDate: now,
        ),
        updatedAt: now,
      ),
    ];
  }

  List<WatadPartner> get allPartners => state;

  List<WatadPartner> get suppliersList =>
      state.where((p) => p.isSupplier).toList(growable: false);

  List<WatadPartner> get customersList =>
      state.where((p) => p.isCustomer).toList(growable: false);

  List<String> get activeSupplierNames {
    final names = state
        .where((p) => p.isSupplier && p.isActive)
        .map((p) => p.nameAr)
        .toList();
    names.sort();
    return names;
  }

  WatadPartner? byId(String? id) {
    if (id == null) return null;
    for (final p in state) {
      if (p.id == id) return p;
    }
    return null;
  }

  int countPartnersInGroup(String groupId, PartnerGroupKind kind) {
    return state.where((p) {
      if (kind == PartnerGroupKind.supplierGroup) {
        return p.isSupplier && p.supplierGroupId == groupId;
      }
      return p.isCustomer && p.customerGroupId == groupId;
    }).length;
  }

  String generateNextCode(PartnerRole role) {
    final prefixMin = role == PartnerRole.customer ? 30001 : 20001;
    final prefixMax = role == PartnerRole.customer ? 39999 : 29999;
    var maxCode = prefixMin - 1;
    for (final p in state) {
      final parsed = int.tryParse(p.code);
      if (parsed != null && parsed >= prefixMin && parsed <= prefixMax) {
        if (parsed > maxCode) maxCode = parsed;
      }
    }
    return '${maxCode + 1}';
  }

  bool hasDuplicatePhone(String phone, {String? excludeId}) {
    final normalized = phone.trim();
    if (normalized.isEmpty) return false;
    return state.any(
      (p) => p.id != excludeId && p.phone.trim() == normalized,
    );
  }

  String? upsertPartner(WatadPartner input) {
    final code = input.code.trim();
    final nameAr = input.nameAr.trim();

    if (code.isEmpty || !_numericCodePattern.hasMatch(code)) {
      return 'الكود الرقمي للشريك مطلوب ويجب أن يتكون من أرقام فقط.';
    }
    if (nameAr.isEmpty) {
      return 'الاسم العربي للشريك مطلوب.';
    }
    if (state.any((p) => p.code == code && p.id != input.id)) {
      return 'الكود الرقمي ($code) مستخدم لشريك آخر.';
    }

    if (input.id.isEmpty) {
      final newId = 'prt_${++_seq}';
      final created = input.copyWith(
        id: newId,
        code: code,
        nameAr: nameAr,
        updatedAt: DateTime.now(),
      );
      state = [created, ...state];
      ref.read(auditLogProvider.notifier).record(
            module: AuditModule.partners,
            action: AuditAction.created,
            severity: AuditSeverity.info,
            entityType: 'partner',
            entityId: created.id,
            entityCode: created.code,
            entityTitle: created.nameAr,
            summaryAr: 'إنشاء بطاقة شريك جديدة: ${created.nameAr}',
          );
      return null;
    }

    final existing = state.cast<WatadPartner?>().firstWhere(
          (p) => p?.id == input.id,
          orElse: () => null,
        );
    final saved = input.copyWith(
      code: code,
      nameAr: nameAr,
      updatedAt: DateTime.now(),
    );
    state = [
      for (final p in state)
        if (p.id == input.id) saved else p,
    ];
    if (existing != null) {
      final diffs = AuditDiffEngine.diffPartner(existing, saved);
      if (diffs.isNotEmpty) {
        final isCritical = diffs.any(
          (d) =>
              d.fieldKey == 'creditLimit' ||
              d.fieldKey == 'creditFrozen' ||
              d.fieldKey == 'purchaseBlocked' ||
              d.fieldKey == 'payoutBlocked' ||
              d.fieldKey == 'allowCredit',
        );
        ref.read(auditLogProvider.notifier).record(
              module: AuditModule.partners,
              action: AuditAction.updated,
              severity:
                  isCritical ? AuditSeverity.critical : AuditSeverity.info,
              entityType: 'partner',
              entityId: saved.id,
              entityCode: saved.code,
              entityTitle: saved.nameAr,
              summaryAr: 'تعديل بيانات الشريك: ${saved.nameAr}',
              diffs: diffs,
            );
      }
    }
    return null;
  }

  void toggleActive(String id) {
    final existing = state.cast<WatadPartner?>().firstWhere(
          (p) => p?.id == id,
          orElse: () => null,
        );
    if (existing == null) return;
    final toggled =
        existing.copyWith(isActive: !existing.isActive, updatedAt: DateTime.now());
    state = [
      for (final p in state)
        if (p.id == id) toggled else p,
    ];
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.partners,
          action: AuditAction.deleted,
          severity: AuditSeverity.warning,
          entityType: 'partner',
          entityId: toggled.id,
          entityCode: toggled.code,
          entityTitle: toggled.nameAr,
          summaryAr:
              '${toggled.isActive ? "إعادة تفعيل" : "إيقاف تفعيل"} الشريك: ${toggled.nameAr}',
          diffs: AuditDiffEngine.diffPartner(existing, toggled),
        );
  }

  /// Updates supplier payable balance and monthly/yearly purchase performance
  /// when a purchase invoice is posted or paid.
  void applyPurchaseInvoiceImpact({
    required String supplierId,
    required double balanceDelta,
    double purchaseAmountDelta = 0,
  }) {
    final existing = state.cast<WatadPartner?>().firstWhere(
          (p) => p?.id == supplierId,
          orElse: () => null,
        );
    if (existing == null) return;

    final nextBalance =
        (existing.payableBalance + balanceDelta).clamp(0.0, double.infinity);
    final now = DateTime.now();
    final nextPerf = purchaseAmountDelta > 0
        ? existing.performance.copyWith(
            monthlyPurchases:
                existing.performance.monthlyPurchases + purchaseAmountDelta,
            yearlyPurchases:
                existing.performance.yearlyPurchases + purchaseAmountDelta,
            monthlyOrdersCount: existing.performance.monthlyOrdersCount + 1,
            yearlyOrdersCount: existing.performance.yearlyOrdersCount + 1,
            lastTransactionDate: now,
          )
        : existing.performance.copyWith(lastTransactionDate: now);

    final updated = existing.copyWith(
      payableBalance: nextBalance,
      performance: nextPerf,
      updatedAt: now,
    );

    state = [
      for (final p in state)
        if (p.id == supplierId) updated else p,
    ];
  }

  /// Reduces supplier payable balance and purchase totals when a Supplier
  /// Purchase Return (`مرتجع مورد`) is posted.
  void applyPurchaseReturnImpact({
    required String supplierId,
    required double balanceReduction,
    double returnAmountDelta = 0,
  }) {
    final existing = state.cast<WatadPartner?>().firstWhere(
          (p) => p?.id == supplierId,
          orElse: () => null,
        );
    if (existing == null) return;

    final nextBalance = (existing.payableBalance - balanceReduction)
        .clamp(0.0, double.infinity);
    final now = DateTime.now();
    final nextPerf = returnAmountDelta > 0
        ? existing.performance.copyWith(
            monthlyPurchases: (existing.performance.monthlyPurchases -
                    returnAmountDelta)
                .clamp(0.0, double.infinity),
            yearlyPurchases:
                (existing.performance.yearlyPurchases - returnAmountDelta)
                    .clamp(0.0, double.infinity),
            lastTransactionDate: now,
          )
        : existing.performance.copyWith(lastTransactionDate: now);

    final updated = existing.copyWith(
      payableBalance: nextBalance,
      performance: nextPerf,
      updatedAt: now,
    );

    state = [
      for (final p in state)
        if (p.id == supplierId) updated else p,
    ];
  }

  /// Adjusts customer receivable balance and sales KPIs when a POS credit sale
  /// or credit return completes.
  void applyPosCreditImpact({
    required String customerId,
    required double receivableDelta,
    double salesAmountDelta = 0,
  }) {
    final existing = state.cast<WatadPartner?>().firstWhere(
          (p) => p?.id == customerId,
          orElse: () => null,
        );
    if (existing == null) return;

    final nextBalance =
        (existing.receivableBalance + receivableDelta).clamp(0.0, double.infinity);
    final now = DateTime.now();
    final nextPerf = salesAmountDelta != 0
        ? existing.performance.copyWith(
            monthlyTargetSales:
                (existing.performance.monthlyTargetSales + salesAmountDelta)
                    .clamp(0.0, double.infinity),
            yearlyTargetSales:
                (existing.performance.yearlyTargetSales + salesAmountDelta)
                    .clamp(0.0, double.infinity),
            lastTransactionDate: now,
          )
        : existing.performance.copyWith(lastTransactionDate: now);

    final updated = existing.copyWith(
      receivableBalance: nextBalance,
      performance: nextPerf,
      updatedAt: now,
    );

    state = [
      for (final p in state)
        if (p.id == customerId) updated else p,
    ];
  }
}

final partnersProvider =
    NotifierProvider<PartnersNotifier, List<WatadPartner>>(
  PartnersNotifier.new,
);
