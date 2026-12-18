import 'package:flutter/foundation.dart';
import '../../master_data/models/master_data_models.dart';

/// Unified Business Partner role (SAP / Odoo pattern).
enum PartnerRole {
  supplier('مورد', 'Supplier'),
  customer('عميل', 'Customer'),
  both('مورد وعميل', 'Supplier & Customer');

  const PartnerRole(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

/// Tree kind for [WatadPartnerGroup].
enum PartnerGroupKind {
  supplierGroup('مجموعات الموردين', 'Supplier Groups'),
  customerGroup('مجموعات العملاء', 'Customer Groups');

  const PartnerGroupKind(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum SupplierType {
  manufacturer('شركة مصنّعة', 'Manufacturer'),
  distributor('موزع معتمد', 'Authorized Distributor'),
  wholesaler('تاجر جملة', 'Wholesaler'),
  freshDaily('مورد فريش يومي', 'Fresh Daily Supplier'),
  services('خدمات وتشغيل', 'Services & Operations');

  const SupplierType(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum CustomerType {
  individual('عميل قطاعي', 'Retail Individual'),
  wholesaler('تاجر جملة / بقالة', 'Wholesaler / Grocery'),
  company('شركة / مطعم', 'Company / Restaurant'),
  employee('موظف', 'Employee');

  const CustomerType(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum PaymentPolicy {
  cash('نقدي', 'Cash'),
  credit('آجل', 'Credit'),
  consignment('تحت التصريف', 'Consignment');

  const PaymentPolicy(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum PriceTier {
  retail('قطاعي', 'Retail'),
  semiWholesale('نص جملة', 'Semi-Wholesale'),
  wholesale('جملة', 'Wholesale');

  const PriceTier(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

enum CreditOverLimitAction {
  block('منع البيع تلقائياً', 'Auto Block Sale'),
  supervisorPin('طلب كارت مشرف', 'Require Supervisor PIN'),
  warnOnly('تحذير فقط', 'Warn Only');

  const CreditOverLimitAction(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;
}

@immutable
class WatadPartnerGroup {
  const WatadPartnerGroup({
    required this.id,
    required this.code,
    required this.nameAr,
    this.nameEn = '',
    this.parentId,
    required this.kind,
    this.semanticColorKey = MasterSemanticColor.blue,
    this.isActive = true,
    this.notes = '',
    // Supplier group inherited defaults
    this.defaultPaymentPolicy = PaymentPolicy.credit,
    this.defaultPaymentDays = 15,
    this.defaultInvoiceDiscountPercent = 0,
    // Customer group inherited defaults
    this.defaultPriceTier = PriceTier.retail,
    this.defaultAllowCredit = false,
    this.defaultCreditLimit = 0,
    this.defaultDiscountPercent = 0,
  });

  final String id;
  final String code;
  final String nameAr;
  final String nameEn;
  final String? parentId;
  final PartnerGroupKind kind;
  final MasterSemanticColor semanticColorKey;
  final bool isActive;
  final String notes;

  // Inherited defaults for Supplier groups
  final PaymentPolicy defaultPaymentPolicy;
  final int defaultPaymentDays;
  final double defaultInvoiceDiscountPercent;

  // Inherited defaults for Customer groups
  final PriceTier defaultPriceTier;
  final bool defaultAllowCredit;
  final double defaultCreditLimit;
  final double defaultDiscountPercent;

  WatadPartnerGroup copyWith({
    String? id,
    String? code,
    String? nameAr,
    String? nameEn,
    String? parentId,
    bool clearParentId = false,
    PartnerGroupKind? kind,
    MasterSemanticColor? semanticColorKey,
    bool? isActive,
    String? notes,
    PaymentPolicy? defaultPaymentPolicy,
    int? defaultPaymentDays,
    double? defaultInvoiceDiscountPercent,
    PriceTier? defaultPriceTier,
    bool? defaultAllowCredit,
    double? defaultCreditLimit,
    double? defaultDiscountPercent,
  }) {
    return WatadPartnerGroup(
      id: id ?? this.id,
      code: code ?? this.code,
      nameAr: nameAr ?? this.nameAr,
      nameEn: nameEn ?? this.nameEn,
      parentId: clearParentId ? null : (parentId ?? this.parentId),
      kind: kind ?? this.kind,
      semanticColorKey: semanticColorKey ?? this.semanticColorKey,
      isActive: isActive ?? this.isActive,
      notes: notes ?? this.notes,
      defaultPaymentPolicy: defaultPaymentPolicy ?? this.defaultPaymentPolicy,
      defaultPaymentDays: defaultPaymentDays ?? this.defaultPaymentDays,
      defaultInvoiceDiscountPercent:
          defaultInvoiceDiscountPercent ?? this.defaultInvoiceDiscountPercent,
      defaultPriceTier: defaultPriceTier ?? this.defaultPriceTier,
      defaultAllowCredit: defaultAllowCredit ?? this.defaultAllowCredit,
      defaultCreditLimit: defaultCreditLimit ?? this.defaultCreditLimit,
      defaultDiscountPercent:
          defaultDiscountPercent ?? this.defaultDiscountPercent,
    );
  }
}

@immutable
class PartnerContactPerson {
  const PartnerContactPerson({
    required this.name,
    this.roleTitle = 'مندوب مبيعات',
    this.phone = '',
    this.whatsapp = '',
    this.isPrimary = false,
  });

  final String name;
  final String roleTitle;
  final String phone;
  final String whatsapp;
  final bool isPrimary;

  PartnerContactPerson copyWith({
    String? name,
    String? roleTitle,
    String? phone,
    String? whatsapp,
    bool? isPrimary,
  }) {
    return PartnerContactPerson(
      name: name ?? this.name,
      roleTitle: roleTitle ?? this.roleTitle,
      phone: phone ?? this.phone,
      whatsapp: whatsapp ?? this.whatsapp,
      isPrimary: isPrimary ?? this.isPrimary,
    );
  }
}

@immutable
class PartnerDeliveryAddress {
  const PartnerDeliveryAddress({
    required this.label,
    required this.area,
    this.streetDetails = '',
    this.landmark = '',
    this.deliveryFee = 0,
    this.isDefault = false,
  });

  final String label;
  final String area;
  final String streetDetails;
  final String landmark;
  final double deliveryFee;
  final bool isDefault;

  PartnerDeliveryAddress copyWith({
    String? label,
    String? area,
    String? streetDetails,
    String? landmark,
    double? deliveryFee,
    bool? isDefault,
  }) {
    return PartnerDeliveryAddress(
      label: label ?? this.label,
      area: area ?? this.area,
      streetDetails: streetDetails ?? this.streetDetails,
      landmark: landmark ?? this.landmark,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}

@immutable
class SupplierRebateAgreement {
  const SupplierRebateAgreement({
    this.invoiceDiscountPercent = 0,
    this.earlyPaymentDiscountPercent = 0,
    this.monthlyTarget = 0,
    this.yearlyTarget = 0,
    this.targetBonusPercent = 0,
    this.agreementNotes = '',
  });

  final double invoiceDiscountPercent;
  final double earlyPaymentDiscountPercent;
  final double monthlyTarget;
  final double yearlyTarget;
  final double targetBonusPercent;
  final String agreementNotes;

  SupplierRebateAgreement copyWith({
    double? invoiceDiscountPercent,
    double? earlyPaymentDiscountPercent,
    double? monthlyTarget,
    double? yearlyTarget,
    double? targetBonusPercent,
    String? agreementNotes,
  }) {
    return SupplierRebateAgreement(
      invoiceDiscountPercent:
          invoiceDiscountPercent ?? this.invoiceDiscountPercent,
      earlyPaymentDiscountPercent:
          earlyPaymentDiscountPercent ?? this.earlyPaymentDiscountPercent,
      monthlyTarget: monthlyTarget ?? this.monthlyTarget,
      yearlyTarget: yearlyTarget ?? this.yearlyTarget,
      targetBonusPercent: targetBonusPercent ?? this.targetBonusPercent,
      agreementNotes: agreementNotes ?? this.agreementNotes,
    );
  }
}

@immutable
class PartnerPerformanceStats {
  const PartnerPerformanceStats({
    this.monthlyPurchases = 0,
    this.yearlyPurchases = 0,
    this.monthlySales = 0,
    this.yearlySales = 0,
    this.monthlyTargetSales = 0,
    this.yearlyTargetSales = 0,
    this.totalDiscountsEarned = 0,
    this.monthlyOrdersCount = 0,
    this.yearlyOrdersCount = 0,
    this.lastTransactionDate,
  });

  final double monthlyPurchases;
  final double yearlyPurchases;
  final double monthlySales;
  final double yearlySales;
  final double monthlyTargetSales;
  final double yearlyTargetSales;
  final double totalDiscountsEarned;
  final int monthlyOrdersCount;
  final int yearlyOrdersCount;
  final DateTime? lastTransactionDate;

  PartnerPerformanceStats copyWith({
    double? monthlyPurchases,
    double? yearlyPurchases,
    double? monthlySales,
    double? yearlySales,
    double? monthlyTargetSales,
    double? yearlyTargetSales,
    double? totalDiscountsEarned,
    int? monthlyOrdersCount,
    int? yearlyOrdersCount,
    DateTime? lastTransactionDate,
  }) {
    return PartnerPerformanceStats(
      monthlyPurchases: monthlyPurchases ?? this.monthlyPurchases,
      yearlyPurchases: yearlyPurchases ?? this.yearlyPurchases,
      monthlySales: monthlySales ?? this.monthlySales,
      yearlySales: yearlySales ?? this.yearlySales,
      monthlyTargetSales: monthlyTargetSales ?? this.monthlyTargetSales,
      yearlyTargetSales: yearlyTargetSales ?? this.yearlyTargetSales,
      totalDiscountsEarned: totalDiscountsEarned ?? this.totalDiscountsEarned,
      monthlyOrdersCount: monthlyOrdersCount ?? this.monthlyOrdersCount,
      yearlyOrdersCount: yearlyOrdersCount ?? this.yearlyOrdersCount,
      lastTransactionDate: lastTransactionDate ?? this.lastTransactionDate,
    );
  }
}

@immutable
class WatadPartner {
  const WatadPartner({
    required this.id,
    required this.code,
    required this.role,
    required this.nameAr,
    this.tradeName = '',
    this.extraDescription = '',
    this.phone = '',
    this.altPhone = '',
    this.whatsapp = '',
    this.governorate = 'القاهرة',
    this.address = '',
    this.supplierGroupId,
    this.customerGroupId,
    // Supplier config
    this.supplierType = SupplierType.distributor,
    this.paymentPolicy = PaymentPolicy.credit,
    this.paymentDays = 15,
    this.visitDays = const [],
    this.acceptsExpiredReturns = true,
    this.purchaseBlocked = false,
    this.payoutBlocked = false,
    this.contacts = const [],
    this.rebateAgreement = const SupplierRebateAgreement(),
    // Customer config
    this.customerType = CustomerType.individual,
    this.priceTier = PriceTier.retail,
    this.fixedDiscountPercent = 0,
    this.allowCredit = false,
    this.creditLimit = 0,
    this.creditOverLimitAction = CreditOverLimitAction.warnOnly,
    this.creditGraceDays = 0,
    this.loyaltyCardCode = '',
    this.loyaltyPoints = 0,
    this.deliveryAddresses = const [],
    this.creditFrozen = false,
    this.cashierPopupNote = '',
    // Financial & Tax
    this.payableBalance = 0,
    this.receivableBalance = 0,
    this.taxRegistrationNo = '',
    this.commercialRegisterNo = '',
    this.vatRegistered = false,
    this.withholdingTaxPercent = 0,
    this.bankName = '',
    this.iban = '',
    this.instapayOrWallet = '',
    this.performance = const PartnerPerformanceStats(),
    this.internalNotes = '',
    this.isActive = true,
    required this.updatedAt,
  });

  final String id;
  final String code;
  final PartnerRole role;
  final String nameAr;
  final String tradeName;
  final String extraDescription;
  final String phone;
  final String altPhone;
  final String whatsapp;
  final String governorate;
  final String address;

  final String? supplierGroupId;
  final String? customerGroupId;

  // Supplier config
  final SupplierType supplierType;
  final PaymentPolicy paymentPolicy;
  final int paymentDays;
  final List<String> visitDays;
  final bool acceptsExpiredReturns;
  final bool purchaseBlocked;
  final bool payoutBlocked;
  final List<PartnerContactPerson> contacts;
  final SupplierRebateAgreement rebateAgreement;

  // Customer config
  final CustomerType customerType;
  final PriceTier priceTier;
  final double fixedDiscountPercent;
  final bool allowCredit;
  final double creditLimit;
  final CreditOverLimitAction creditOverLimitAction;
  final int creditGraceDays;
  final String loyaltyCardCode;
  final int loyaltyPoints;
  final List<PartnerDeliveryAddress> deliveryAddresses;
  final bool creditFrozen;
  final String cashierPopupNote;

  // Financial & Tax
  final double payableBalance;
  final double receivableBalance;
  final String taxRegistrationNo;
  final String commercialRegisterNo;
  final bool vatRegistered;
  final double withholdingTaxPercent;
  final String bankName;
  final String iban;
  final String instapayOrWallet;

  final PartnerPerformanceStats performance;
  final String internalNotes;
  final bool isActive;
  final DateTime updatedAt;

  // Computed helpers
  bool get isSupplier =>
      role == PartnerRole.supplier || role == PartnerRole.both;
  bool get isCustomer =>
      role == PartnerRole.customer || role == PartnerRole.both;
  bool get isDualRole => role == PartnerRole.both;

  double get monthlyPurchaseTargetPercent =>
      rebateAgreement.monthlyTarget <= 0
          ? 0.0
          : (performance.monthlyPurchases / rebateAgreement.monthlyTarget) *
              100;

  double get yearlyPurchaseTargetPercent =>
      rebateAgreement.yearlyTarget <= 0
          ? 0.0
          : (performance.yearlyPurchases / rebateAgreement.yearlyTarget) * 100;

  double get estimatedYearlyBonusAmount {
    if (rebateAgreement.targetBonusPercent <= 0 ||
        performance.yearlyPurchases <= 0) {
      return 0.0;
    }
    return performance.yearlyPurchases *
        (rebateAgreement.targetBonusPercent / 100);
  }

  double get monthlySalesTargetPercent =>
      performance.monthlyTargetSales <= 0
          ? 0.0
          : (performance.monthlySales / performance.monthlyTargetSales) * 100;

  double get yearlySalesTargetPercent =>
      performance.yearlyTargetSales <= 0
          ? 0.0
          : (performance.yearlySales / performance.yearlyTargetSales) * 100;

  double get creditUsagePercent {
    if (!allowCredit || creditLimit <= 0) return 0.0;
    return (receivableBalance / creditLimit) * 100;
  }

  bool get isOverCreditLimit =>
      allowCredit && creditLimit > 0 && receivableBalance > creditLimit;

  PartnerContactPerson? get primaryContact {
    if (contacts.isEmpty) return null;
    for (final c in contacts) {
      if (c.isPrimary) return c;
    }
    return contacts.first;
  }

  PartnerDeliveryAddress? get defaultDeliveryAddress {
    if (deliveryAddresses.isEmpty) return null;
    for (final a in deliveryAddresses) {
      if (a.isDefault) return a;
    }
    return deliveryAddresses.first;
  }

  static String formatNumber(double value, {int decimals = 2}) {
    final negative = value < 0;
    final absVal = value.abs();
    final fixed = absVal.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      final posFromEnd = intPart.length - i;
      if (i > 0 && posFromEnd % 3 == 0) {
        buf.write(',');
      }
      buf.write(intPart[i]);
    }
    final formatted = decimals > 0 ? '${buf.toString()}.${parts[1]}' : buf.toString();
    return negative ? '-$formatted' : formatted;
  }

  WatadPartner copyWith({
    String? id,
    String? code,
    PartnerRole? role,
    String? nameAr,
    String? tradeName,
    String? extraDescription,
    String? phone,
    String? altPhone,
    String? whatsapp,
    String? governorate,
    String? address,
    String? supplierGroupId,
    bool clearSupplierGroupId = false,
    String? customerGroupId,
    bool clearCustomerGroupId = false,
    SupplierType? supplierType,
    PaymentPolicy? paymentPolicy,
    int? paymentDays,
    List<String>? visitDays,
    bool? acceptsExpiredReturns,
    bool? purchaseBlocked,
    bool? payoutBlocked,
    List<PartnerContactPerson>? contacts,
    SupplierRebateAgreement? rebateAgreement,
    CustomerType? customerType,
    PriceTier? priceTier,
    double? fixedDiscountPercent,
    bool? allowCredit,
    double? creditLimit,
    CreditOverLimitAction? creditOverLimitAction,
    int? creditGraceDays,
    String? loyaltyCardCode,
    int? loyaltyPoints,
    List<PartnerDeliveryAddress>? deliveryAddresses,
    bool? creditFrozen,
    String? cashierPopupNote,
    double? payableBalance,
    double? receivableBalance,
    String? taxRegistrationNo,
    String? commercialRegisterNo,
    bool? vatRegistered,
    double? withholdingTaxPercent,
    String? bankName,
    String? iban,
    String? instapayOrWallet,
    PartnerPerformanceStats? performance,
    String? internalNotes,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return WatadPartner(
      id: id ?? this.id,
      code: code ?? this.code,
      role: role ?? this.role,
      nameAr: nameAr ?? this.nameAr,
      tradeName: tradeName ?? this.tradeName,
      extraDescription: extraDescription ?? this.extraDescription,
      phone: phone ?? this.phone,
      altPhone: altPhone ?? this.altPhone,
      whatsapp: whatsapp ?? this.whatsapp,
      governorate: governorate ?? this.governorate,
      address: address ?? this.address,
      supplierGroupId: clearSupplierGroupId
          ? null
          : (supplierGroupId ?? this.supplierGroupId),
      customerGroupId: clearCustomerGroupId
          ? null
          : (customerGroupId ?? this.customerGroupId),
      supplierType: supplierType ?? this.supplierType,
      paymentPolicy: paymentPolicy ?? this.paymentPolicy,
      paymentDays: paymentDays ?? this.paymentDays,
      visitDays: visitDays ?? this.visitDays,
      acceptsExpiredReturns:
          acceptsExpiredReturns ?? this.acceptsExpiredReturns,
      purchaseBlocked: purchaseBlocked ?? this.purchaseBlocked,
      payoutBlocked: payoutBlocked ?? this.payoutBlocked,
      contacts: contacts ?? this.contacts,
      rebateAgreement: rebateAgreement ?? this.rebateAgreement,
      customerType: customerType ?? this.customerType,
      priceTier: priceTier ?? this.priceTier,
      fixedDiscountPercent: fixedDiscountPercent ?? this.fixedDiscountPercent,
      allowCredit: allowCredit ?? this.allowCredit,
      creditLimit: creditLimit ?? this.creditLimit,
      creditOverLimitAction:
          creditOverLimitAction ?? this.creditOverLimitAction,
      creditGraceDays: creditGraceDays ?? this.creditGraceDays,
      loyaltyCardCode: loyaltyCardCode ?? this.loyaltyCardCode,
      loyaltyPoints: loyaltyPoints ?? this.loyaltyPoints,
      deliveryAddresses: deliveryAddresses ?? this.deliveryAddresses,
      creditFrozen: creditFrozen ?? this.creditFrozen,
      cashierPopupNote: cashierPopupNote ?? this.cashierPopupNote,
      payableBalance: payableBalance ?? this.payableBalance,
      receivableBalance: receivableBalance ?? this.receivableBalance,
      taxRegistrationNo: taxRegistrationNo ?? this.taxRegistrationNo,
      commercialRegisterNo: commercialRegisterNo ?? this.commercialRegisterNo,
      vatRegistered: vatRegistered ?? this.vatRegistered,
      withholdingTaxPercent:
          withholdingTaxPercent ?? this.withholdingTaxPercent,
      bankName: bankName ?? this.bankName,
      iban: iban ?? this.iban,
      instapayOrWallet: instapayOrWallet ?? this.instapayOrWallet,
      performance: performance ?? this.performance,
      internalNotes: internalNotes ?? this.internalNotes,
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
