import 'package:flutter/material.dart';
import '../models/partner_models.dart';
import '../providers/partners_provider.dart';

enum PartnerEditorTab {
  identity('الهوية والتصنيف والوصف'),
  supplierTerms('التوريد والمناديب والخصومات'),
  customerTerms('التسعير والائتمان والتوصيل'),
  finance('المالية والضرائب والبنوك'),
  performance('ملخص الأداء والتارجت');

  const PartnerEditorTab(this.labelAr);
  final String labelAr;
}

/// Mutable draft controller for [PartnerEditorScreen].
/// Preserves all typed fields across dynamic role switches (`supplier` /
/// `customer` / `both`) and mode switches (`إدخال سريع` / `الوضع الكامل`).
class PartnerEditorController extends ChangeNotifier {
  PartnerEditorController({
    required this.partnersNotifier,
    required List<WatadPartnerGroup> groups,
    WatadPartner? existingPartner,
    PartnerRole initialRole = PartnerRole.supplier,
  })  : _groups = groups,
        _isNewMode = existingPartner == null {
    if (existingPartner != null) {
      _draft = existingPartner;
    } else {
      final defaultSupGroup = groups
          .cast<WatadPartnerGroup?>()
          .firstWhere(
            (g) => g?.kind == PartnerGroupKind.supplierGroup,
            orElse: () => null,
          );
      final defaultCusGroup = groups
          .cast<WatadPartnerGroup?>()
          .firstWhere(
            (g) => g?.kind == PartnerGroupKind.customerGroup,
            orElse: () => null,
          );

      _draft = WatadPartner(
        id: '',
        code: partnersNotifier.generateNextCode(initialRole),
        role: initialRole,
        nameAr: '',
        supplierGroupId: defaultSupGroup?.id,
        customerGroupId: defaultCusGroup?.id,
        paymentPolicy:
            defaultSupGroup?.defaultPaymentPolicy ?? PaymentPolicy.credit,
        paymentDays: defaultSupGroup?.defaultPaymentDays ?? 15,
        rebateAgreement: SupplierRebateAgreement(
          invoiceDiscountPercent:
              defaultSupGroup?.defaultInvoiceDiscountPercent ?? 0,
        ),
        priceTier: defaultCusGroup?.defaultPriceTier ?? PriceTier.retail,
        allowCredit: defaultCusGroup?.defaultAllowCredit ?? false,
        creditLimit: defaultCusGroup?.defaultCreditLimit ?? 0,
        fixedDiscountPercent: defaultCusGroup?.defaultDiscountPercent ?? 0,
        updatedAt: DateTime.now(),
      );
    }
  }

  final PartnersNotifier partnersNotifier;
  final List<WatadPartnerGroup> _groups;

  late WatadPartner _draft;
  bool _isNewMode;
  bool _isDirty = false;
  bool _isQuickMode = false;
  PartnerEditorTab _activeTab = PartnerEditorTab.identity;
  String? _statusMessage;
  bool _statusIsError = false;

  WatadPartner get draft => _draft;
  bool get isNewMode => _isNewMode;
  bool get isDirty => _isDirty;
  bool get isQuickMode => _isQuickMode;
  PartnerEditorTab get activeTab => _activeTab;
  String? get statusMessage => _statusMessage;
  bool get statusIsError => _statusIsError;

  List<PartnerEditorTab> get visibleTabs {
    final tabs = <PartnerEditorTab>[
      PartnerEditorTab.identity,
      if (_draft.isSupplier) PartnerEditorTab.supplierTerms,
      if (_draft.isCustomer) PartnerEditorTab.customerTerms,
      PartnerEditorTab.finance,
      if (!_isNewMode) PartnerEditorTab.performance,
    ];
    return tabs;
  }

  WatadPartnerGroup? groupById(String? id) {
    if (id == null) return null;
    for (final g in _groups) {
      if (g.id == id) return g;
    }
    return null;
  }

  void setQuickMode(bool quick) {
    if (_isQuickMode == quick) return;
    _isQuickMode = quick;
    notifyListeners();
  }

  void setActiveTab(PartnerEditorTab tab) {
    if (!visibleTabs.contains(tab)) return;
    _activeTab = tab;
    notifyListeners();
  }

  /// Dynamically switches role while preserving ALL typed data in memory.
  void setRole(PartnerRole newRole) {
    if (_draft.role == newRole) return;
    _draft = _draft.copyWith(role: newRole);
    _isDirty = true;
    _statusMessage = null;
    if (!visibleTabs.contains(_activeTab)) {
      _activeTab = PartnerEditorTab.identity;
    }
    notifyListeners();
  }

  void updateDraft(WatadPartner updated) {
    _draft = updated;
    _isDirty = true;
    _statusMessage = null;
    notifyListeners();
  }

  void regenerateCode() {
    updateDraft(
      _draft.copyWith(
        code: partnersNotifier.generateNextCode(_draft.role),
      ),
    );
  }

  void setSupplierGroup(WatadPartnerGroup? group, {bool applyDefaults = true}) {
    if (group == null) {
      updateDraft(_draft.copyWith(clearSupplierGroupId: true));
      return;
    }
    if (applyDefaults) {
      updateDraft(
        _draft.copyWith(
          supplierGroupId: group.id,
          paymentPolicy: group.defaultPaymentPolicy,
          paymentDays: group.defaultPaymentDays,
          rebateAgreement: _draft.rebateAgreement.copyWith(
            invoiceDiscountPercent: group.defaultInvoiceDiscountPercent,
          ),
        ),
      );
    } else {
      updateDraft(_draft.copyWith(supplierGroupId: group.id));
    }
  }

  void applySupplierGroupDefaults(WatadPartnerGroup group) {
    updateDraft(
      _draft.copyWith(
        paymentPolicy: group.defaultPaymentPolicy,
        paymentDays: group.defaultPaymentDays,
        rebateAgreement: _draft.rebateAgreement.copyWith(
          invoiceDiscountPercent: group.defaultInvoiceDiscountPercent,
        ),
      ),
    );
  }

  void setCustomerGroup(WatadPartnerGroup? group, {bool applyDefaults = true}) {
    if (group == null) {
      updateDraft(_draft.copyWith(clearCustomerGroupId: true));
      return;
    }
    if (applyDefaults) {
      updateDraft(
        _draft.copyWith(
          customerGroupId: group.id,
          priceTier: group.defaultPriceTier,
          allowCredit: group.defaultAllowCredit,
          creditLimit: group.defaultCreditLimit,
          fixedDiscountPercent: group.defaultDiscountPercent,
        ),
      );
    } else {
      updateDraft(_draft.copyWith(customerGroupId: group.id));
    }
  }

  void applyCustomerGroupDefaults(WatadPartnerGroup group) {
    updateDraft(
      _draft.copyWith(
        priceTier: group.defaultPriceTier,
        allowCredit: group.defaultAllowCredit,
        creditLimit: group.defaultCreditLimit,
        fixedDiscountPercent: group.defaultDiscountPercent,
      ),
    );
  }

  // Contacts CRUD
  void addContact(PartnerContactPerson contact) {
    final list = List<PartnerContactPerson>.from(_draft.contacts);
    if (contact.isPrimary) {
      for (var i = 0; i < list.length; i++) {
        list[i] = list[i].copyWith(isPrimary: false);
      }
    } else if (list.isEmpty) {
      contact = contact.copyWith(isPrimary: true);
    }
    list.add(contact);
    updateDraft(_draft.copyWith(contacts: list));
  }

  void setPrimaryContact(int index) {
    final list = <PartnerContactPerson>[
      for (var i = 0; i < _draft.contacts.length; i++)
        _draft.contacts[i].copyWith(isPrimary: i == index),
    ];
    updateDraft(_draft.copyWith(contacts: list));
  }

  void removeContact(int index) {
    final list = List<PartnerContactPerson>.from(_draft.contacts)
      ..removeAt(index);
    if (list.isNotEmpty && !list.any((c) => c.isPrimary)) {
      list[0] = list[0].copyWith(isPrimary: true);
    }
    updateDraft(_draft.copyWith(contacts: list));
  }

  // Delivery Addresses CRUD
  void addDeliveryAddress(PartnerDeliveryAddress addr) {
    final list = List<PartnerDeliveryAddress>.from(_draft.deliveryAddresses);
    if (addr.isDefault) {
      for (var i = 0; i < list.length; i++) {
        list[i] = list[i].copyWith(isDefault: false);
      }
    } else if (list.isEmpty) {
      addr = addr.copyWith(isDefault: true);
    }
    list.add(addr);
    updateDraft(_draft.copyWith(deliveryAddresses: list));
  }

  void setDefaultAddress(int index) {
    final list = <PartnerDeliveryAddress>[
      for (var i = 0; i < _draft.deliveryAddresses.length; i++)
        _draft.deliveryAddresses[i].copyWith(isDefault: i == index),
    ];
    updateDraft(_draft.copyWith(deliveryAddresses: list));
  }

  void removeDeliveryAddress(int index) {
    final list = List<PartnerDeliveryAddress>.from(_draft.deliveryAddresses)
      ..removeAt(index);
    if (list.isNotEmpty && !list.any((a) => a.isDefault)) {
      list[0] = list[0].copyWith(isDefault: true);
    }
    updateDraft(_draft.copyWith(deliveryAddresses: list));
  }

  /// Non-blocking duplicate phone check against existing partners.
  String? get duplicatePhonePartnerName {
    final normalized = _draft.phone.trim();
    if (normalized.isEmpty) return null;
    for (final p in partnersNotifier.allPartners) {
      if (p.id != _draft.id && p.phone.trim() == normalized) {
        return p.nameAr;
      }
    }
    return null;
  }

  Map<PartnerEditorTab, List<String>> validate() {
    final errors = <PartnerEditorTab, List<String>>{};
    final idErrors = <String>[];
    final code = _draft.code.trim();
    if (code.isEmpty || !RegExp(r'^\d+$').hasMatch(code)) {
      idErrors.add('الكود الرقمي مطلوب (أرقام فقط).');
    } else if (partnersNotifier.allPartners
        .any((p) => p.code == code && p.id != _draft.id)) {
      idErrors.add('الكود الرقمي ($code) مستخدم لشريك آخر.');
    }
    if (_draft.nameAr.trim().isEmpty) {
      idErrors.add('الاسم الكامل / اسم الشركة مطلوب.');
    }
    if (idErrors.isNotEmpty) {
      errors[PartnerEditorTab.identity] = idErrors;
    }

    if (_draft.isCustomer && _draft.allowCredit && _draft.creditLimit <= 0) {
      errors[PartnerEditorTab.customerTerms] = [
        'تم تفعيل البيع الآجل ولكن حد الائتمان يساوي 0.',
      ];
    }

    return errors;
  }

  bool save() {
    final errMap = validate();
    if (errMap.containsKey(PartnerEditorTab.identity)) {
      _statusMessage = errMap[PartnerEditorTab.identity]!.first;
      _statusIsError = true;
      _activeTab = PartnerEditorTab.identity;
      notifyListeners();
      return false;
    }

    final code = _draft.code.trim();
    final err = partnersNotifier.upsertPartner(_draft);
    if (err != null) {
      _statusMessage = err;
      _statusIsError = true;
      notifyListeners();
      return false;
    }

    final saved = partnersNotifier.allPartners.firstWhere((p) => p.code == code);
    _draft = saved;
    _isNewMode = false;
    _isDirty = false;
    _statusMessage = 'تم حفظ بيانات الشريك (${saved.nameAr}) بنجاح.';
    _statusIsError = false;
    notifyListeners();
    return true;
  }
}
