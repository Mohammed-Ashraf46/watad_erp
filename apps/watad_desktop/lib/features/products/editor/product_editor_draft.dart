import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../models/product_models.dart';
import '../providers/products_provider.dart';

enum ProductEditorTab {
  basics('الأساسيات والهوية'),
  unitsBarcodes('الوحدات والباركود'),
  pricingCosts('التكاليف والتسعير'),
  stockSuppliers('المخزون والموردين'),
  posControls('ضوابط الكاشير');

  const ProductEditorTab(this.labelAr);
  final String labelAr;
}

/// Mutable draft controller for [ProductEditorScreen].
/// Preserves state across Quick/Full mode switches and tab/MDI reparenting.
class ProductEditorController extends ChangeNotifier {
  ProductEditorController({
    required this.productsNotifier,
    required List<WatadWarehouse> warehouses,
    required List<WatadCategoryNode> categories,
    required List<WatadUnit> units,
    WatadProduct? existingProduct,
    bool isDuplicate = false,
  }) {
    _categories = categories;
    if (existingProduct == null) {
      isNewMode = true;
      final defaultCat = categories.cast<WatadCategoryNode?>().firstWhere(
            (c) => c != null && c.level == WatadCategoryLevel.group,
            orElse: () => categories.isNotEmpty ? categories.first : null,
          );
      final defaultUnitId = units.isNotEmpty ? units.first.id : 'uom_1';
      final code = productsNotifier.generateNextItemCode(
        categoryCode: defaultCat?.code,
      );
      _draft = WatadProduct(
        id: 'prod_new_${DateTime.now().microsecondsSinceEpoch}',
        itemCode: code,
        nameAr: '',
        receiptShortName: '',
        nameEn: '',
        type: WatadProductType.standard,
        categoryId: defaultCat?.id ?? 'cat_101',
        vatPercent: defaultCat?.defaultVatPercent ?? 14.0,
        averageCost: 0,
        lastNetCost: 0,
        lastOrderCost: 0,
        standardCost: 0,
        units: [
          ProductUnitConfig(
            id: 'pu_base_1',
            unitId: defaultUnitId,
            conversionFactor: 1,
            isBaseUnit: true,
            isDefaultPurchase: true,
            isDefaultSale: true,
            salePrice: 0,
          ),
        ],
        warehouseStocks: [
          for (final w in warehouses.where((w) => w.isActive))
            ProductWarehouseStock(
              warehouseId: w.id,
              currentQty: 0,
              minStock: 0,
              criticalStock: 0,
              maxStock: 0,
              reorderQty: 0,
              shelfLocation: w.zones.isNotEmpty ? w.zones.first : null,
            ),
        ],
        updatedAt: DateTime.now(),
      );
    } else if (isDuplicate) {
      isNewMode = true;
      _draft = productsNotifier.createDuplicateDraft(existingProduct);
      _receiptNameManual = _draft.receiptShortName.isNotEmpty;
    } else {
      isNewMode = false;
      _draft = existingProduct;
      _receiptNameManual = true;
    }
  }

  final ProductsNotifier productsNotifier;

  late bool isNewMode;
  late WatadProduct _draft;
  List<WatadCategoryNode> _categories = const [];
  bool _isCategoryComplete = true;
  bool _isDirty = false;
  bool _isQuickMode = false;
  bool _receiptNameManual = false;
  ProductEditorTab _activeTab = ProductEditorTab.basics;
  String? _statusMessage;

  WatadProduct get draft => _draft;
  bool get isDirty => _isDirty;
  bool get isQuickMode => _isQuickMode;
  bool get isCategoryComplete => _isCategoryComplete;
  ProductEditorTab get activeTab => _activeTab;
  String? get statusMessage => _statusMessage;

  void updateCategories(List<WatadCategoryNode> categories) {
    _categories = categories;
  }

  void markCategoryIncomplete() {
    if (!_isCategoryComplete) return;
    _isCategoryComplete = false;
    _isDirty = true;
    notifyListeners();
  }

  void setQuickMode(bool quick) {
    if (_isQuickMode == quick) return;
    _isQuickMode = quick;
    notifyListeners();
  }

  void setActiveTab(ProductEditorTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    notifyListeners();
  }

  void clearStatusMessage() {
    if (_statusMessage == null) return;
    _statusMessage = null;
    notifyListeners();
  }

  void _update(WatadProduct next) {
    _draft = next.copyWith(updatedAt: DateTime.now());
    _isDirty = true;
    _statusMessage = null;
    notifyListeners();
  }

  void setItemCode(String code) {
    _update(_draft.copyWith(itemCode: code.replaceAll(RegExp(r'[^0-9]'), '')));
  }

  void regenerateItemCode({String? categoryCode}) {
    final nextCode = productsNotifier.generateNextItemCode(
      categoryCode: categoryCode,
    );
    _update(_draft.copyWith(itemCode: nextCode));
  }

  void setProductType(WatadProductType type) {
    _update(
      _draft.copyWith(
        type: type,
        scaleSoldByWeight: type == WatadProductType.weighted,
      ),
    );
  }

  void setNameAr(String value) {
    final short = _receiptNameManual
        ? _draft.receiptShortName
        : (value.length > 32 ? value.substring(0, 32) : value);
    _update(_draft.copyWith(nameAr: value, receiptShortName: short));
  }

  void setReceiptShortName(String value) {
    _receiptNameManual = true;
    final clamped = value.length > 32 ? value.substring(0, 32) : value;
    _update(_draft.copyWith(receiptShortName: clamped));
  }

  void setNameEn(String value) => _update(_draft.copyWith(nameEn: value));

  void selectCategory(
    WatadCategoryNode cat, {
    List<WatadCategoryNode>? allCategories,
  }) {
    if (allCategories != null) {
      _categories = allCategories;
    }
    _isCategoryComplete = cat.level == WatadCategoryLevel.group;
    final resolver = MerchandiseHierarchyResolver(_categories);
    final defaults = resolver.resolveInheritedDefaults(cat.id);
    final nextCode = (isNewMode &&
            productsNotifier.codeMode == ItemCodeGenerationMode.groupPrefixed)
        ? productsNotifier.generateNextItemCode(categoryCode: cat.code)
        : _draft.itemCode;
    _update(
      _draft.copyWith(
        categoryId: cat.id,
        itemCode: nextCode,
        vatPercent: defaults.defaultVatPercent ?? _draft.vatPercent,
      ),
    );
  }

  void setBrand(String? brandId) {
    _update(
      brandId == null
          ? _draft.copyWith(clearBrand: true)
          : _draft.copyWith(brandId: brandId),
    );
  }

  void toggleTag(String tagId) {
    final tags = List<String>.from(_draft.tagIds);
    if (tags.contains(tagId)) {
      tags.remove(tagId);
    } else {
      tags.add(tagId);
    }
    _update(_draft.copyWith(tagIds: tags));
  }

  void setImagePath(String? path) {
    _update(
      WatadProduct(
        id: _draft.id,
        itemCode: _draft.itemCode,
        nameAr: _draft.nameAr,
        receiptShortName: _draft.receiptShortName,
        nameEn: _draft.nameEn,
        type: _draft.type,
        categoryId: _draft.categoryId,
        brandId: _draft.brandId,
        tagIds: _draft.tagIds,
        imagePath: path,
        internalNotes: _draft.internalNotes,
        cashierNotes: _draft.cashierNotes,
        averageCost: _draft.averageCost,
        lastNetCost: _draft.lastNetCost,
        lastOrderCost: _draft.lastOrderCost,
        standardCost: _draft.standardCost,
        vatPercent: _draft.vatPercent,
        pluCode: _draft.pluCode,
        scaleSoldByWeight: _draft.scaleSoldByWeight,
        trackExpiry: _draft.trackExpiry,
        expiryAlertDays: _draft.expiryAlertDays,
        stagnantAlertDays: _draft.stagnantAlertDays,
        units: _draft.units,
        warehouseStocks: _draft.warehouseStocks,
        bundleComponents: _draft.bundleComponents,
        suppliers: _draft.suppliers,
        posControls: _draft.posControls,
        isActive: _draft.isActive,
        updatedAt: DateTime.now(),
      ),
    );
  }

  void setInternalNotes(String v) => _update(_draft.copyWith(internalNotes: v));
  void setCashierNotes(String v) => _update(_draft.copyWith(cashierNotes: v));
  void setPluCode(String v) =>
      _update(_draft.copyWith(pluCode: v.replaceAll(RegExp(r'[^0-9]'), '')));
  void setScaleSoldByWeight(bool v) =>
      _update(_draft.copyWith(scaleSoldByWeight: v));

  // --- Units & Multi-Flavor Barcodes ---

  void setBaseUnitId(String unitId) {
    final updatedUnits = [
      for (final u in _draft.units)
        if (u.isBaseUnit) u.copyWith(unitId: unitId) else u,
    ];
    _update(_draft.copyWith(units: updatedUnits));
  }

  void setDefaultPurchaseUnit(String unitConfigId) {
    final updatedUnits = [
      for (final u in _draft.units)
        u.copyWith(isDefaultPurchase: u.id == unitConfigId),
    ];
    _update(_draft.copyWith(units: updatedUnits));
  }

  void setDefaultSaleUnit(String unitConfigId) {
    final updatedUnits = [
      for (final u in _draft.units)
        u.copyWith(isDefaultSale: u.id == unitConfigId),
    ];
    _update(_draft.copyWith(units: updatedUnits));
  }

  void addLargerUnit(List<WatadUnit> availableUnits) {
    final usedUnitIds = _draft.units.map((u) => u.unitId).toSet();
    final candidate = availableUnits.firstWhere(
      (u) => !usedUnitIds.contains(u.id),
      orElse: () => availableUnits.last,
    );
    final basePrice = _draft.baseUnit.salePrice;
    const factor = 12.0;
    final newUnit = ProductUnitConfig(
      id: 'pu_${DateTime.now().microsecondsSinceEpoch}',
      unitId: candidate.id,
      conversionFactor: factor,
      salePrice: basePrice * factor,
    );
    _update(_draft.copyWith(units: [..._draft.units, newUnit]));
  }

  void updateUnitConfig(String unitConfigId, ProductUnitConfig updated) {
    _update(
      _draft.copyWith(
        units: [
          for (final u in _draft.units)
            if (u.id == unitConfigId) updated else u,
        ],
      ),
    );
  }

  void removeUnitConfig(String unitConfigId) {
    _update(
      _draft.copyWith(
        units: _draft.units
            .where((u) => u.isBaseUnit || u.id != unitConfigId)
            .toList(growable: false),
      ),
    );
  }

  /// Checks both intra-draft and global repository barcode uniqueness.
  String? addBarcodeToUnit(
    String unitConfigId,
    String barcode, {
    String? variantLabel,
  }) {
    final clean = barcode.trim();
    if (clean.isEmpty) return 'يرجى إدخال الباركود.';

    // Check inside current draft
    for (final u in _draft.units) {
      if (u.barcodes.any((b) => b.barcode.trim() == clean)) {
        return 'الباركود ($clean) مضاف بالفعل داخل هذا الصنف.';
      }
    }

    // Check across all other products
    final conflict = productsNotifier.findBarcodeConflict(
      clean,
      excludeProductId: isNewMode ? null : _draft.id,
    );
    if (conflict != null) {
      return 'الباركود ($clean) مستخدم مسبقاً في صنف "${conflict.productName}".';
    }

    final target = _draft.units.firstWhere((u) => u.id == unitConfigId);
    final entry = ProductBarcodeEntry(
      barcode: clean,
      variantLabel:
          variantLabel?.trim().isEmpty ?? true ? null : variantLabel?.trim(),
      isPrimary: target.barcodes.isEmpty,
    );
    updateUnitConfig(
      unitConfigId,
      target.copyWith(barcodes: [...target.barcodes, entry]),
    );
    return null;
  }

  void setPrimaryBarcode(String unitConfigId, String barcode) {
    final target = _draft.units.firstWhere((u) => u.id == unitConfigId);
    updateUnitConfig(
      unitConfigId,
      target.copyWith(
        barcodes: [
          for (final b in target.barcodes)
            b.copyWith(isPrimary: b.barcode == barcode),
        ],
      ),
    );
  }

  void removeBarcode(String unitConfigId, String barcode) {
    final target = _draft.units.firstWhere((u) => u.id == unitConfigId);
    final remaining = target.barcodes
        .where((b) => b.barcode != barcode)
        .toList(growable: false);
    final normalized = remaining.isNotEmpty && !remaining.any((b) => b.isPrimary)
        ? [remaining.first.copyWith(isPrimary: true), ...remaining.skip(1)]
        : remaining;
    updateUnitConfig(unitConfigId, target.copyWith(barcodes: normalized));
  }

  /// Generates a valid 13-digit internal EAN-13 starting with `29`.
  String generateEan13() {
    final rand = math.Random();
    final body = StringBuffer('29');
    for (var i = 0; i < 10; i++) {
      body.write(rand.nextInt(10));
    }
    final digits = body.toString();
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final d = int.parse(digits[i]);
      sum += i.isEven ? d : d * 3;
    }
    final check = (10 - (sum % 10)) % 10;
    return '$digits$check';
  }

  // --- Bundle Components ---

  void addBundleComponent(String productId, double qty) {
    if (productId == _draft.id || qty <= 0) return;
    final existing = _draft.bundleComponents
        .where((c) => c.componentProductId != productId)
        .toList();
    existing.add(
      BundleComponent(componentProductId: productId, qtyInBaseUnit: qty),
    );
    _update(_draft.copyWith(bundleComponents: existing));
  }

  void removeBundleComponent(String productId) {
    _update(
      _draft.copyWith(
        bundleComponents: _draft.bundleComponents
            .where((c) => c.componentProductId != productId)
            .toList(growable: false),
      ),
    );
  }

  // --- Costs & Bidirectional Pricing ---

  void setOpeningCost(double cost) {
    final safe = math.max(0.0, cost);
    if (isNewMode) {
      _update(
        _draft.copyWith(
          averageCost: safe,
          lastNetCost: safe,
          lastOrderCost: safe,
          standardCost: _draft.standardCost == 0 ? safe : _draft.standardCost,
        ),
      );
    }
  }

  void setStandardCost(double cost) {
    _update(_draft.copyWith(standardCost: math.max(0.0, cost)));
  }

  void setUnitSalePrice(String unitConfigId, double price) {
    final target = _draft.units.firstWhere((u) => u.id == unitConfigId);
    updateUnitConfig(
      unitConfigId,
      target.copyWith(salePrice: math.max(0.0, price)),
    );
  }

  void setUnitWholesalePrice(String unitConfigId, double? price) {
    final target = _draft.units.firstWhere((u) => u.id == unitConfigId);
    updateUnitConfig(
      unitConfigId,
      ProductUnitConfig(
        id: target.id,
        unitId: target.unitId,
        conversionFactor: target.conversionFactor,
        isBaseUnit: target.isBaseUnit,
        isDefaultPurchase: target.isDefaultPurchase,
        isDefaultSale: target.isDefaultSale,
        salePrice: target.salePrice,
        wholesalePrice: price,
        promoPrice: target.promoPrice,
        promoStartDate: target.promoStartDate,
        promoEndDate: target.promoEndDate,
        barcodes: target.barcodes,
      ),
    );
  }

  void setUnitPriceFromMargin(String unitConfigId, double marginPercent) {
    final target = _draft.units.firstWhere((u) => u.id == unitConfigId);
    final activeCost =
        math.max(_draft.averageCost, _draft.lastNetCost) * target.conversionFactor;
    final clampedMargin = marginPercent.clamp(-90.0, 95.0);
    final computed = clampedMargin >= 99.9
        ? activeCost
        : activeCost / (1.0 - (clampedMargin / 100.0));
    setUnitSalePrice(
      unitConfigId,
      double.parse(computed.toStringAsFixed(2)),
    );
  }

  void roundUnitSalePrice(String unitConfigId, double step) {
    final target = _draft.units.firstWhere((u) => u.id == unitConfigId);
    final rounded = (target.salePrice / step).round() * step;
    setUnitSalePrice(unitConfigId, double.parse(rounded.toStringAsFixed(2)));
  }

  void setUnitPromo({
    required String unitConfigId,
    double? promoPrice,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final target = _draft.units.firstWhere((u) => u.id == unitConfigId);
    updateUnitConfig(
      unitConfigId,
      ProductUnitConfig(
        id: target.id,
        unitId: target.unitId,
        conversionFactor: target.conversionFactor,
        isBaseUnit: target.isBaseUnit,
        isDefaultPurchase: target.isDefaultPurchase,
        isDefaultSale: target.isDefaultSale,
        salePrice: target.salePrice,
        wholesalePrice: target.wholesalePrice,
        promoPrice: promoPrice,
        promoStartDate: startDate,
        promoEndDate: endDate,
        barcodes: target.barcodes,
      ),
    );
  }

  // --- Warehouses, Expiry & Suppliers ---

  void upsertWarehouseStock(ProductWarehouseStock stock) {
    final exists =
        _draft.warehouseStocks.any((w) => w.warehouseId == stock.warehouseId);
    final updated = exists
        ? [
            for (final w in _draft.warehouseStocks)
              if (w.warehouseId == stock.warehouseId) stock else w,
          ]
        : [..._draft.warehouseStocks, stock];
    _update(_draft.copyWith(warehouseStocks: updated));
  }

  void setTrackExpiry(bool v) => _update(_draft.copyWith(trackExpiry: v));
  void setExpiryAlertDays(int d) =>
      _update(_draft.copyWith(expiryAlertDays: math.max(0, d)));
  void setStagnantAlertDays(int d) =>
      _update(_draft.copyWith(stagnantAlertDays: math.max(0, d)));

  void addSupplier(ProductSupplierLink link) {
    final list = [
      for (final s in _draft.suppliers)
        ProductSupplierLink(
          supplierName: s.supplierName,
          supplierItemCode: s.supplierItemCode,
          lastCostFromSupplier: s.lastCostFromSupplier,
          isPrimary: link.isPrimary ? false : s.isPrimary,
        ),
      link,
    ];
    _update(_draft.copyWith(suppliers: list));
  }

  void removeSupplier(int index) {
    final list = List<ProductSupplierLink>.from(_draft.suppliers)
      ..removeAt(index);
    _update(_draft.copyWith(suppliers: list));
  }

  // --- POS Controls & Active ---

  void setPosControls(ProductPosControls controls) =>
      _update(_draft.copyWith(posControls: controls));

  void setActive(bool v) => _update(_draft.copyWith(isActive: v));

  // --- Validation & Persistence ---

  Map<ProductEditorTab, List<String>> validate() {
    final errors = <ProductEditorTab, List<String>>{
      for (final t in ProductEditorTab.values) t: <String>[],
    };

    final code = _draft.itemCode.trim();
    if (code.isEmpty || !RegExp(r'^[0-9]+$').hasMatch(code)) {
      errors[ProductEditorTab.basics]!.add('الكود الرقمي يجب أن يكون أرقاماً فقط.');
    } else {
      final dupCode = productsNotifier.isItemCodeUsed(
        code,
        excludeProductId: isNewMode ? null : _draft.id,
      );
      if (dupCode) {
        errors[ProductEditorTab.basics]!
            .add('الكود الرقمي ($code) مستخدم في صنف آخر.');
      }
    }

    if (_draft.nameAr.trim().isEmpty) {
      errors[ProductEditorTab.basics]!.add('يرجى إدخال اسم الصنف بالعربية.');
    }

    final catNode = _categories.cast<WatadCategoryNode?>().firstWhere(
          (c) => c?.id == _draft.categoryId,
          orElse: () => null,
        );
    if (!_isCategoryComplete ||
        catNode == null ||
        catNode.level != WatadCategoryLevel.group) {
      errors[ProductEditorTab.basics]!
          .add('يرجى تحديد المجموعة (المستوى الثالث) لإتمام تصنيف الصنف.');
    }

    for (final u in _draft.units) {
      if (u.conversionFactor <= 0) {
        errors[ProductEditorTab.unitsBarcodes]!
            .add('معامل التحويل يجب أن يكون أكبر من صفر.');
      }
      for (final b in u.barcodes) {
        final conflict = productsNotifier.findBarcodeConflict(
          b.barcode,
          excludeProductId: isNewMode ? null : _draft.id,
        );
        if (conflict != null) {
          errors[ProductEditorTab.unitsBarcodes]!.add(
            'الباركود ${b.barcode} مكرر في "${conflict.productName}".',
          );
        }
      }
    }

    for (final ws in _draft.warehouseStocks) {
      if (ws.minStock > 0 && ws.criticalStock > ws.minStock) {
        errors[ProductEditorTab.stockSuppliers]!
            .add('حد الخطر الحرج يجب ألا يتجاوز حد النقص.');
        break;
      }
      if (ws.maxStock > 0 && ws.minStock > ws.maxStock) {
        errors[ProductEditorTab.stockSuppliers]!
            .add('حد النقص يجب ألا يتجاوز الحد الأقصى.');
        break;
      }
    }

    return errors;
  }

  bool get hasErrors => validate().values.any((list) => list.isNotEmpty);

  /// Validates and saves the draft into [ProductsNotifier].
  bool save() {
    final errs = validate();
    final firstErrorTab = errs.entries
        .cast<MapEntry<ProductEditorTab, List<String>>?>()
        .firstWhere((e) => e!.value.isNotEmpty, orElse: () => null);

    if (firstErrorTab != null) {
      _activeTab = firstErrorTab.key;
      _statusMessage = firstErrorTab.value.first;
      notifyListeners();
      return false;
    }

    final saved = _draft.copyWith(
      nameAr: _draft.nameAr.trim(),
      receiptShortName: _draft.receiptShortName.trim().isEmpty
          ? _draft.nameAr.trim()
          : _draft.receiptShortName.trim(),
      updatedAt: DateTime.now(),
    );
    productsNotifier.upsertProduct(saved);
    _draft = saved;
    isNewMode = false;
    _isDirty = false;
    _statusMessage = 'تم حفظ الصنف (${saved.itemCode}) بنجاح.';
    notifyListeners();
    return true;
  }
}
