import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../audit/utils/audit_diff_engine.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../promotions/models/promotion_models.dart';
import '../../purchasing/utils/goods_receipt_engine.dart';
import '../../purchasing/utils/purchase_invoice_engine.dart';
import '../models/product_models.dart';

enum ProductsQuickFilter {
  all('الكل'),
  lowAndCritical('نواقص'),
  activePromo('عليها عروض فقط'),
  belowCost('أقل من التكلفة'),
  multiFlavor('متعدد النكهات'),
  inactive('موقوف');

  const ProductsQuickFilter(this.labelAr);
  final String labelAr;
}

enum ProductsSortColumn {
  itemCode,
  name,
  supplier,
  cost,
  price,
  stock,
}

@immutable
class ProductsState {
  const ProductsState({
    required this.products,
    this.codeMode = ItemCodeGenerationMode.pureSequential,
    this.searchQuery = '',
    this.categoryIdFilter,
    this.merchandiseFilter = const MerchandiseFilterSelection(),
    this.sectorFilter,
    this.brandIdFilter,
    this.supplierFilter,
    this.typeFilter,
    this.quickFilter = ProductsQuickFilter.all,
    this.sortColumn,
    this.sortAscending = true,
    this.selectedProductId,
  });

  final List<WatadProduct> products;
  final ItemCodeGenerationMode codeMode;
  final String searchQuery;
  final String? categoryIdFilter;
  final MerchandiseFilterSelection merchandiseFilter;
  final WatadSectorNature? sectorFilter;
  final String? brandIdFilter;
  final String? supplierFilter;
  final WatadProductType? typeFilter;
  final ProductsQuickFilter quickFilter;
  final ProductsSortColumn? sortColumn;
  final bool sortAscending;
  final String? selectedProductId;

  List<String> get distinctSuppliers {
    final set = <String>{};
    for (final p in products) {
      for (final s in p.suppliers) {
        final trimmed = s.supplierName.trim();
        if (trimmed.isNotEmpty) set.add(trimmed);
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  WatadProduct? get selectedProduct {
    if (selectedProductId == null) return null;
    for (final p in products) {
      if (p.id == selectedProductId) return p;
    }
    return null;
  }

  bool get hasActiveFilters =>
      searchQuery.trim().isNotEmpty ||
      categoryIdFilter != null ||
      !merchandiseFilter.isEmpty ||
      sectorFilter != null ||
      brandIdFilter != null ||
      supplierFilter != null ||
      typeFilter != null ||
      quickFilter != ProductsQuickFilter.all;

  ProductsState copyWith({
    List<WatadProduct>? products,
    ItemCodeGenerationMode? codeMode,
    String? searchQuery,
    String? categoryIdFilter,
    bool clearCategory = false,
    MerchandiseFilterSelection? merchandiseFilter,
    WatadSectorNature? sectorFilter,
    bool clearSector = false,
    String? brandIdFilter,
    bool clearBrand = false,
    String? supplierFilter,
    bool clearSupplier = false,
    WatadProductType? typeFilter,
    bool clearType = false,
    ProductsQuickFilter? quickFilter,
    ProductsSortColumn? sortColumn,
    bool clearSort = false,
    bool? sortAscending,
    String? selectedProductId,
    bool clearSelectedProduct = false,
  }) {
    return ProductsState(
      products: products ?? this.products,
      codeMode: codeMode ?? this.codeMode,
      searchQuery: searchQuery ?? this.searchQuery,
      categoryIdFilter:
          clearCategory ? null : (categoryIdFilter ?? this.categoryIdFilter),
      merchandiseFilter: clearCategory
          ? const MerchandiseFilterSelection()
          : (merchandiseFilter ?? this.merchandiseFilter),
      sectorFilter: clearSector ? null : (sectorFilter ?? this.sectorFilter),
      brandIdFilter: clearBrand ? null : (brandIdFilter ?? this.brandIdFilter),
      supplierFilter:
          clearSupplier ? null : (supplierFilter ?? this.supplierFilter),
      typeFilter: clearType ? null : (typeFilter ?? this.typeFilter),
      quickFilter: quickFilter ?? this.quickFilter,
      sortColumn: clearSort ? null : (sortColumn ?? this.sortColumn),
      sortAscending: sortAscending ?? this.sortAscending,
      selectedProductId: clearSelectedProduct
          ? null
          : (selectedProductId ?? this.selectedProductId),
    );
  }
}

class ProductsNotifier extends Notifier<ProductsState> {
  int _seq = 100;

  @override
  ProductsState build() {
    final now = DateTime.now();
    return ProductsState(
      products: [
        // 1. Multi-flavor item (Piece + Carton flavor barcodes)
        WatadProduct(
          id: 'prod_1',
          itemCode: '10001',
          nameAr: 'شيبسي عائلي 100 جم',
          receiptShortName: 'شيبسي عائلي 100ج',
          nameEn: 'Chipsy Family 100g',
          type: WatadProductType.standard,
          categoryId: 'cat_106',
          brandId: 'br_7',
          tagIds: const ['tag_6'],
          internalNotes: 'صنف متعدد النكهات على نفس الكود والباركودات المختلفة',
          cashierNotes: 'تأكد من مسح باركود النكهة الفعلية للجرد',
          averageCost: 11.20,
          lastNetCost: 11.50,
          lastOrderCost: 11.50,
          standardCost: 11.00,
          units: const [
            ProductUnitConfig(
              id: 'pu_1_1',
              unitId: 'uom_1',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              salePrice: 15.00,
              wholesalePrice: 13.50,
              barcodes: [
                ProductBarcodeEntry(
                  barcode: '6221001001',
                  variantLabel: 'جبنة متبلة',
                  isPrimary: true,
                ),
                ProductBarcodeEntry(
                  barcode: '6221001002',
                  variantLabel: 'ملح وخل',
                ),
                ProductBarcodeEntry(
                  barcode: '6221001003',
                  variantLabel: 'شطة وليمون',
                ),
                ProductBarcodeEntry(
                  barcode: '6221001004',
                  variantLabel: 'طماطم',
                ),
              ],
            ),
            ProductUnitConfig(
              id: 'pu_1_2',
              unitId: 'uom_4',
              conversionFactor: 24,
              isDefaultPurchase: true,
              salePrice: 340.00,
              wholesalePrice: 318.00,
              barcodes: [
                ProductBarcodeEntry(
                  barcode: '6221001024',
                  variantLabel: 'كرتونة جبنة متبلة',
                  isPrimary: true,
                ),
                ProductBarcodeEntry(
                  barcode: '6221001025',
                  variantLabel: 'كرتونة شطة وليمون',
                ),
              ],
            ),
          ],
          warehouseStocks: const [
            ProductWarehouseStock(
              warehouseId: 'wh_1',
              currentQty: 180,
              minStock: 60,
              criticalStock: 24,
              maxStock: 360,
              reorderQty: 120,
              shelfLocation: 'ممر A - رف 03',
            ),
            ProductWarehouseStock(
              warehouseId: 'wh_2',
              currentQty: 240,
              minStock: 120,
              criticalStock: 48,
              maxStock: 600,
              reorderQty: 240,
              shelfLocation: 'رف 02 - بقالة',
            ),
          ],
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'شيبسي مصر للصناعات الغذائية',
              supplierItemCode: 'PEP-CH-100',
              lastCostFromSupplier: 11.50,
              isPrimary: true,
            ),
            ProductSupplierLink(
              supplierName: 'الشركة المتحدة للتوزيع',
              supplierItemCode: 'UTD-CH-100',
              lastCostFromSupplier: 11.75,
            ),
          ],
          updatedAt: now,
        ),

        // 2. Dairy item with expiry tracking & low stock
        WatadProduct(
          id: 'prod_2',
          itemCode: '10002',
          nameAr: 'لبن جهينة كامل الدسم 1 لتر',
          receiptShortName: 'لبن جهينة 1لتر',
          nameEn: 'Juhayna Full Cream Milk 1L',
          type: WatadProductType.standard,
          categoryId: 'cat_104',
          brandId: 'br_2',
          tagIds: const ['tag_6'],
          vatPercent: 0.0,
          trackExpiry: true,
          expiryAlertDays: 15,
          stagnantAlertDays: 10,
          averageCost: 38.50,
          lastNetCost: 39.00,
          lastOrderCost: 39.00,
          standardCost: 38.00,
          units: const [
            ProductUnitConfig(
              id: 'pu_2_1',
              unitId: 'uom_2',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              salePrice: 44.00,
              barcodes: [
                ProductBarcodeEntry(barcode: '6221002001', isPrimary: true),
              ],
            ),
            ProductUnitConfig(
              id: 'pu_2_2',
              unitId: 'uom_4',
              conversionFactor: 12,
              isDefaultPurchase: true,
              salePrice: 516.00,
              barcodes: [
                ProductBarcodeEntry(
                  barcode: '6221002012',
                  variantLabel: 'كرتونة 12 عبوة',
                ),
              ],
            ),
          ],
          warehouseStocks: const [
            ProductWarehouseStock(
              warehouseId: 'wh_1',
              currentQty: 14,
              minStock: 36,
              criticalStock: 12,
              maxStock: 120,
              reorderQty: 48,
              shelfLocation: 'ثلاجة الألبان 1',
            ),
            ProductWarehouseStock(
              warehouseId: 'wh_3',
              currentQty: 22,
              minStock: 48,
              criticalStock: 12,
              maxStock: 180,
              reorderQty: 60,
              shelfLocation: 'ثلاجة 1 - ألبان',
            ),
          ],
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'شركة جهينة للصناعات الغذائية',
              supplierItemCode: 'JUH-MLK-1L',
              lastCostFromSupplier: 39.00,
              isPrimary: true,
            ),
          ],
          updatedAt: now,
        ),

        // 3. Weighted scale PLU item
        WatadProduct(
          id: 'prod_3',
          itemCode: '10003',
          nameAr: 'جبنة رومي قديم بطارخ',
          receiptShortName: 'جبنة رومي قديم',
          nameEn: 'Old Roumy Cheese',
          type: WatadProductType.weighted,
          categoryId: 'cat_104',
          pluCode: '04120',
          scaleSoldByWeight: true,
          trackExpiry: true,
          expiryAlertDays: 20,
          vatPercent: 0.0,
          averageCost: 235.00,
          lastNetCost: 240.00,
          lastOrderCost: 240.00,
          standardCost: 232.00,
          units: const [
            ProductUnitConfig(
              id: 'pu_3_1',
              unitId: 'uom_5',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              isDefaultPurchase: true,
              salePrice: 285.00,
              barcodes: [
                ProductBarcodeEntry(
                  barcode: '2104120000001',
                  variantLabel: 'باركود ميزان PLU 04120',
                  isPrimary: true,
                ),
              ],
            ),
          ],
          warehouseStocks: const [
            ProductWarehouseStock(
              warehouseId: 'wh_3',
              currentQty: 26.5,
              minStock: 10,
              criticalStock: 4,
              maxStock: 60,
              reorderQty: 20,
              shelfLocation: 'ثلاجة 2 - جبن',
            ),
          ],
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'الفتح لتجارة الألبان والأجبان',
              supplierItemCode: 'FTH-RMY-01',
              lastCostFromSupplier: 240.00,
              isPrimary: true,
            ),
          ],
          updatedAt: now,
        ),

        // 4. Active promotional campaign item
        WatadProduct(
          id: 'prod_4',
          itemCode: '10004',
          nameAr: 'زيت كريستال ذرة 1.6 لتر',
          receiptShortName: 'زيت كريستال 1.6ل',
          nameEn: 'Crystal Corn Oil 1.6L',
          type: WatadProductType.standard,
          categoryId: 'cat_101',
          brandId: 'br_5',
          tagIds: const ['tag_1', 'tag_2'],
          averageCost: 152.00,
          lastNetCost: 154.00,
          lastOrderCost: 154.00,
          standardCost: 150.00,
          units: [
            ProductUnitConfig(
              id: 'pu_4_1',
              unitId: 'uom_1',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              salePrice: 175.00,
              promoPrice: 159.00,
              promoStartDate: now.subtract(const Duration(days: 2)),
              promoEndDate: now.add(const Duration(days: 10)),
              barcodes: const [
                ProductBarcodeEntry(barcode: '6221004001', isPrimary: true),
              ],
            ),
          ],
          warehouseStocks: const [
            ProductWarehouseStock(
              warehouseId: 'wh_1',
              currentQty: 42,
              minStock: 20,
              criticalStock: 8,
              maxStock: 100,
              shelfLocation: 'ممر A - رف 01',
            ),
          ],
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'أرما للصناعات الغذائية (كريستال)',
              supplierItemCode: 'ARM-CRY-16',
              lastCostFromSupplier: 154.00,
              isPrimary: true,
            ),
            ProductSupplierLink(
              supplierName: 'الشركة المتحدة للتوزيع',
              supplierItemCode: 'UTD-OIL-16',
              lastCostFromSupplier: 156.50,
            ),
          ],
          updatedAt: now,
        ),

        // 5. Bundle / Combo item
        WatadProduct(
          id: 'prod_5',
          itemCode: '10005',
          nameAr: 'عرض التوفير العائلي (2 زيت + 1 أرز)',
          receiptShortName: 'عرض التوفير العائلي',
          nameEn: 'Family Saver Bundle',
          type: WatadProductType.bundle,
          categoryId: 'cat_101',
          tagIds: const ['tag_1', 'tag_2'],
          averageCost: 342.00,
          lastNetCost: 346.00,
          lastOrderCost: 346.00,
          standardCost: 340.00,
          units: const [
            ProductUnitConfig(
              id: 'pu_5_1',
              unitId: 'uom_1',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              salePrice: 375.00,
              barcodes: [
                ProductBarcodeEntry(barcode: '6221005001', isPrimary: true),
              ],
            ),
          ],
          bundleComponents: const [
            BundleComponent(componentProductId: 'prod_4', qtyInBaseUnit: 2),
            BundleComponent(componentProductId: 'prod_6', qtyInBaseUnit: 1),
          ],
          warehouseStocks: const [
            ProductWarehouseStock(
              warehouseId: 'wh_1',
              currentQty: 18,
              minStock: 5,
              criticalStock: 2,
              maxStock: 40,
            ),
          ],
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'تجهيز داخلي - هايبر وتد',
              supplierItemCode: 'BND-FAM-01',
              lastCostFromSupplier: 346.00,
              isPrimary: true,
            ),
          ],
          updatedAt: now,
        ),

        // 6. Non-food appliance inside group 366 تكييفات
        WatadProduct(
          id: 'prod_6_app',
          itemCode: '3660001',
          nameAr: 'تكييف تورنيدو 1.5 حصان بارد',
          receiptShortName: 'تكييف تورنيدو 1.5ح',
          nameEn: 'Tornado AC 1.5HP Cool',
          type: WatadProductType.standard,
          categoryId: 'cat_366',
          brandId: 'br_4',
          averageCost: 18400.00,
          lastNetCost: 18900.00,
          lastOrderCost: 18900.00,
          standardCost: 18200.00,
          units: const [
            ProductUnitConfig(
              id: 'pu_6a_1',
              unitId: 'uom_1',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              isDefaultPurchase: true,
              salePrice: 21500.00,
              barcodes: [
                ProductBarcodeEntry(barcode: '6223660001', isPrimary: true),
              ],
            ),
          ],
          warehouseStocks: const [
            ProductWarehouseStock(
              warehouseId: 'wh_2',
              currentQty: 6,
              minStock: 2,
              criticalStock: 1,
              maxStock: 15,
              shelfLocation: 'قسم الأجهزة - صف 1',
            ),
          ],
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'العربي جروب (تورنيدو)',
              supplierItemCode: 'ELR-AC-15',
              lastCostFromSupplier: 18900.00,
              isPrimary: true,
            ),
          ],
          updatedAt: now,
        ),

        // 7. Healthy staple item
        WatadProduct(
          id: 'prod_6',
          itemCode: '10006',
          nameAr: 'أرز الضحى مصري فاخر 1 كجم',
          receiptShortName: 'أرز الضحى 1كجم',
          nameEn: 'El Doha Rice 1kg',
          type: WatadProductType.standard,
          categoryId: 'cat_105',
          brandId: 'br_6',
          tagIds: const ['tag_6'],
          averageCost: 38.00,
          lastNetCost: 38.50,
          lastOrderCost: 38.50,
          standardCost: 37.50,
          units: const [
            ProductUnitConfig(
              id: 'pu_6_1',
              unitId: 'uom_1',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              salePrice: 44.00,
              barcodes: [
                ProductBarcodeEntry(barcode: '6221006001', isPrimary: true),
              ],
            ),
          ],
          warehouseStocks: const [
            ProductWarehouseStock(
              warehouseId: 'wh_1',
              currentQty: 95,
              minStock: 30,
              criticalStock: 10,
              maxStock: 200,
              shelfLocation: 'ممر A - رف 02',
            ),
          ],
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'شركة الضحى للمواد الغذائية',
              supplierItemCode: 'DOH-RC-1K',
              lastCostFromSupplier: 38.50,
              isPrimary: true,
            ),
            ProductSupplierLink(
              supplierName: 'الشركة المتحدة للتوزيع',
              supplierItemCode: 'UTD-RC-1K',
              lastCostFromSupplier: 39.00,
            ),
          ],
          updatedAt: now,
        ),

        // 8. Below-cost warning item (no active promo)
        WatadProduct(
          id: 'prod_7',
          itemCode: '10007',
          nameAr: 'مسحوق إريال أوتوماتيك 2.5 كجم',
          receiptShortName: 'إريال أوتوماتيك 2.5ك',
          nameEn: 'Ariel Automatic 2.5kg',
          type: WatadProductType.standard,
          categoryId: 'cat_215',
          brandId: 'br_3',
          internalNotes: 'تنبيه: سعر البيع أقل من آخر تكلفة توريد',
          averageCost: 168.00,
          lastNetCost: 172.00,
          lastOrderCost: 172.00,
          standardCost: 165.00,
          units: const [
            ProductUnitConfig(
              id: 'pu_7_1',
              unitId: 'uom_1',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              salePrice: 165.00,
              barcodes: [
                ProductBarcodeEntry(barcode: '6221007001', isPrimary: true),
              ],
            ),
          ],
          warehouseStocks: const [
            ProductWarehouseStock(
              warehouseId: 'wh_1',
              currentQty: 28,
              minStock: 12,
              criticalStock: 5,
              maxStock: 80,
              shelfLocation: 'ممر C - منظفات',
            ),
          ],
          posControls: const ProductPosControls(allowBelowCost: false),
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'بروكتر آند جامبل مصر',
              supplierItemCode: 'PG-ARL-25',
              lastCostFromSupplier: 172.00,
              isPrimary: true,
            ),
          ],
          updatedAt: now,
        ),

        // 9. Critical expiry & low stock item
        WatadProduct(
          id: 'prod_8',
          itemCode: '10008',
          nameAr: 'زبادي المراعي طبيعي 105 جم',
          receiptShortName: 'زبادي المراعي 105ج',
          nameEn: 'Almarai Natural Yogurt 105g',
          type: WatadProductType.standard,
          categoryId: 'cat_104',
          brandId: 'br_1',
          tagIds: const ['tag_5'],
          trackExpiry: true,
          expiryAlertDays: 7,
          vatPercent: 0.0,
          averageCost: 7.25,
          lastNetCost: 7.50,
          lastOrderCost: 7.50,
          standardCost: 7.00,
          units: const [
            ProductUnitConfig(
              id: 'pu_8_1',
              unitId: 'uom_2',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              salePrice: 9.50,
              barcodes: [
                ProductBarcodeEntry(barcode: '6221008001', isPrimary: true),
              ],
            ),
          ],
          warehouseStocks: const [
            ProductWarehouseStock(
              warehouseId: 'wh_3',
              currentQty: 8,
              minStock: 30,
              criticalStock: 10,
              maxStock: 90,
              shelfLocation: 'ثلاجة 1 - ألبان',
            ),
          ],
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'المراعي مصر',
              supplierItemCode: 'ALM-YOG-105',
              lastCostFromSupplier: 7.50,
              isPrimary: true,
            ),
          ],
          updatedAt: now,
        ),

        // 10. Service item
        WatadProduct(
          id: 'prod_9',
          itemCode: '10009',
          nameAr: 'خدمة توصيل للمنازل (المنطقة أ)',
          receiptShortName: 'توصيل للمنازل',
          nameEn: 'Home Delivery Fee',
          type: WatadProductType.service,
          categoryId: 'cat_108',
          averageCost: 0.0,
          lastNetCost: 0.0,
          lastOrderCost: 0.0,
          standardCost: 0.0,
          units: const [
            ProductUnitConfig(
              id: 'pu_9_1',
              unitId: 'uom_1',
              conversionFactor: 1,
              isBaseUnit: true,
              isDefaultSale: true,
              salePrice: 25.00,
              barcodes: [
                ProductBarcodeEntry(barcode: '9990001001', isPrimary: true),
              ],
            ),
          ],
          suppliers: const [
            ProductSupplierLink(
              supplierName: 'خدمة التوصيل الداخلي',
              supplierItemCode: 'SRV-DEL-01',
              lastCostFromSupplier: 0.0,
              isPrimary: true,
            ),
          ],
          updatedAt: now,
        ),
      ],
    );
  }

  /// Generates a pure-numeric, unique item code (never emits letters).
  String generateNextItemCode({String? categoryCode}) {
    final existingCodes = state.products.map((p) => p.itemCode).toSet();

    if (state.codeMode == ItemCodeGenerationMode.groupPrefixed) {
      final rawDigits =
          (categoryCode ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      final prefix = rawDigits.isEmpty ? '100' : rawDigits;
      var seq = 1;
      while (true) {
        final candidate = '$prefix${seq.toString().padLeft(4, '0')}';
        if (!existingCodes.contains(candidate)) return candidate;
        seq++;
      }
    }

    var maxSeq = 10000;
    for (final p in state.products) {
      final parsed = int.tryParse(p.itemCode);
      if (parsed != null && parsed < 100000 && parsed > maxSeq) {
        maxSeq = parsed;
      }
    }
    var next = maxSeq + 1;
    while (existingCodes.contains(next.toString())) {
      next++;
    }
    return next.toString();
  }

  /// Returns true if [code] is already used by another product.
  bool isItemCodeUsed(String code, {String? excludeProductId}) {
    final normalized = code.trim();
    return state.products.any(
      (p) =>
          (excludeProductId == null || p.id != excludeProductId) &&
          p.itemCode == normalized,
    );
  }

  /// Scans EVERY barcode across EVERY unit of EVERY product for conflicts.
  ({String productName, String unitId})? findBarcodeConflict(
    String barcode, {
    String? excludeProductId,
  }) {
    final normalized = barcode.trim();
    if (normalized.isEmpty) return null;

    for (final product in state.products) {
      if (excludeProductId != null && product.id == excludeProductId) continue;
      for (final unit in product.units) {
        for (final entry in unit.barcodes) {
          if (entry.barcode.trim() == normalized) {
            return (productName: product.nameAr, unitId: unit.unitId);
          }
        }
      }
    }
    return null;
  }

  void upsertProduct(WatadProduct product) {
    final existing = state.products.cast<WatadProduct?>().firstWhere(
          (p) => p?.id == product.id,
          orElse: () => null,
        );
    final updated = existing != null
        ? [
            for (final p in state.products)
              if (p.id == product.id) product else p,
          ]
        : [product, ...state.products];
    state = state.copyWith(products: updated);

    if (existing == null) {
      ref.read(auditLogProvider.notifier).record(
            module: AuditModule.products,
            action: AuditAction.created,
            severity: AuditSeverity.info,
            entityType: 'product',
            entityId: product.id,
            entityCode: product.itemCode,
            entityTitle: product.nameAr,
            summaryAr: 'إنشاء بطاقة صنف جديدة: ${product.nameAr}',
          );
    } else {
      final diffs = AuditDiffEngine.diffProduct(existing, product);
      if (diffs.isNotEmpty) {
        final hasPriceChange = diffs.any(
          (d) =>
              d.fieldKey == 'salePrice' ||
              d.fieldKey == 'wholesalePrice' ||
              d.fieldKey == 'promoPrice' ||
              d.fieldKey == 'lastNetCost',
        );
        final hasCriticalChange = diffs.any(
          (d) =>
              d.fieldKey == 'allowBelowCost' ||
              d.fieldKey == 'salesBlocked' ||
              d.fieldKey == 'isActive',
        );
        ref.read(auditLogProvider.notifier).record(
              module: AuditModule.products,
              action:
                  hasPriceChange ? AuditAction.priceChanged : AuditAction.updated,
              severity: hasCriticalChange
                  ? AuditSeverity.critical
                  : (hasPriceChange
                      ? AuditSeverity.warning
                      : AuditSeverity.info),
              entityType: 'product',
              entityId: product.id,
              entityCode: product.itemCode,
              entityTitle: product.nameAr,
              summaryAr: hasPriceChange
                  ? 'تعديل تسعير أو تكلفة الصنف: ${product.nameAr}'
                  : 'تعديل بيانات الصنف: ${product.nameAr}',
              diffs: diffs,
            );
      }
    }
  }

  void deleteOrDeactivateProduct(String id) {
    final existing = state.products.cast<WatadProduct?>().firstWhere(
          (p) => p?.id == id,
          orElse: () => null,
        );
    if (existing == null) return;
    final toggled = existing.copyWith(isActive: !existing.isActive);
    state = state.copyWith(
      products: [
        for (final p in state.products)
          if (p.id == id) toggled else p,
      ],
    );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.products,
          action: AuditAction.deleted,
          severity: AuditSeverity.warning,
          entityType: 'product',
          entityId: toggled.id,
          entityCode: toggled.itemCode,
          entityTitle: toggled.nameAr,
          summaryAr:
              '${toggled.isActive ? "إعادة تفعيل" : "إيقاف تفعيل"} الصنف: ${toggled.nameAr}',
          diffs: AuditDiffEngine.diffProduct(existing, toggled),
        );
  }

  /// Applies a posted purchase receipt: increments [warehouseId] stock by
  /// [incomingBasePieces], recalculates `averageCost` via AVCO, updates
  /// `lastNetCost` per base piece, and optionally updates base `salePrice`.
  void applyPurchaseReceipt({
    required String productId,
    required String warehouseId,
    required double incomingBasePieces,
    required double incomingTotalNetCost,
    double? newRetailSellingPrice,
  }) {
    final existing = state.products.cast<WatadProduct?>().firstWhere(
          (p) => p?.id == productId,
          orElse: () => null,
        );
    if (existing == null) return;

    final currentTotalStock = existing.totalStock;
    final newAverageCost = PurchaseInvoiceEngine.computeWeightedAverageCost(
      currentStockBase: currentTotalStock,
      currentAverageCost: existing.averageCost,
      incomingBasePieces: incomingBasePieces,
      incomingTotalNetCost: incomingTotalNetCost,
    );
    final newLastNetCost = incomingBasePieces > 0
        ? (incomingTotalNetCost / incomingBasePieces)
        : existing.lastNetCost;

    final hasWh = existing.warehouseStocks.any(
      (w) => w.warehouseId == warehouseId,
    );
    final updatedStocks = hasWh
        ? [
            for (final w in existing.warehouseStocks)
              if (w.warehouseId == warehouseId)
                ProductWarehouseStock(
                  warehouseId: w.warehouseId,
                  currentQty: w.currentQty + incomingBasePieces,
                  minStock: w.minStock,
                  criticalStock: w.criticalStock,
                  maxStock: w.maxStock,
                  reorderQty: w.reorderQty,
                  shelfLocation: w.shelfLocation,
                )
              else
                w,
          ]
        : [
            ...existing.warehouseStocks,
            ProductWarehouseStock(
              warehouseId: warehouseId,
              currentQty: incomingBasePieces,
            ),
          ];

    var updatedUnits = existing.units;
    if (newRetailSellingPrice != null && newRetailSellingPrice > 0) {
      final baseId = existing.baseUnit.id;
      updatedUnits = [
        for (final u in existing.units)
          if (u.id == baseId)
            u.copyWith(salePrice: newRetailSellingPrice)
          else
            u,
      ];
    }

    final updatedProduct = existing.copyWith(
      averageCost: newAverageCost,
      lastNetCost: newLastNetCost,
      warehouseStocks: updatedStocks,
      units: updatedUnits,
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      products: [
        for (final p in state.products)
          if (p.id == productId) updatedProduct else p,
      ],
    );
  }

  /// Revalues `averageCost` and `lastNetCost` (and optional retail `salePrice`)
  /// when a GRN-backed Purchase Invoice posts final net cost WITHOUT
  /// modifying warehouse stock quantity (Zero-Double-Stock guarantee).
  double applyPurchaseCostRevaluation({
    required String productId,
    required double receivedBasePieces,
    required double provisionalTotalCost,
    required double finalInvoiceTotalCost,
    required double newLastNetPieceCost,
    double? updatedSellingPrice,
  }) {
    final existing = state.products.cast<WatadProduct?>().firstWhere(
          (p) => p?.id == productId,
          orElse: () => null,
        );
    if (existing == null) return 0.0;

    final adj = GoodsReceiptEngine.computeCostRevaluationAdjustment(
      currentStockBase: existing.totalStock,
      currentAverageCost: existing.averageCost,
      receivedBasePieces: receivedBasePieces,
      provisionalTotalCost: provisionalTotalCost,
      finalInvoiceTotalCost: finalInvoiceTotalCost,
    );

    var updatedUnits = existing.units;
    if (updatedSellingPrice != null && updatedSellingPrice > 0) {
      final baseId = existing.baseUnit.id;
      updatedUnits = [
        for (final u in existing.units)
          if (u.id == baseId)
            u.copyWith(salePrice: updatedSellingPrice)
          else
            u,
      ];
    }

    final updatedProduct = existing.copyWith(
      averageCost: adj.newAverageCost,
      lastNetCost: newLastNetPieceCost > 0
          ? newLastNetPieceCost
          : existing.lastNetCost,
      units: updatedUnits,
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      products: [
        for (final p in state.products)
          if (p.id == productId) updatedProduct else p,
      ],
    );
    return adj.cogsVarianceForAlreadySoldPieces;
  }

  /// Deducts [outgoingBasePieces] from [warehouseId] when a Supplier Purchase
  /// Return (`مرتجع مورد`) is posted, and adjusts `averageCost` if positive
  /// stock remains.
  void applyPurchaseReturnDeduction({
    required String productId,
    required String warehouseId,
    required double outgoingBasePieces,
    required double outgoingTotalNetCost,
    bool allowNegativeStock = false,
  }) {
    final existing = state.products.cast<WatadProduct?>().firstWhere(
          (p) => p?.id == productId,
          orElse: () => null,
        );
    if (existing == null || outgoingBasePieces <= 0) return;

    final currentTotalStock = existing.totalStock;
    final remainingTotalStock = currentTotalStock - outgoingBasePieces;
    double nextAverageCost = existing.averageCost;
    if (remainingTotalStock > 0.0001) {
      final remainingValue =
          (currentTotalStock * existing.averageCost) - outgoingTotalNetCost;
      nextAverageCost = remainingValue > 0
          ? (remainingValue / remainingTotalStock)
          : existing.averageCost;
    }

    final hasWh = existing.warehouseStocks.any(
      (w) => w.warehouseId == warehouseId,
    );
    final updatedStocks = hasWh
        ? [
            for (final w in existing.warehouseStocks)
              if (w.warehouseId == warehouseId)
                ProductWarehouseStock(
                  warehouseId: w.warehouseId,
                  currentQty: allowNegativeStock
                      ? (w.currentQty - outgoingBasePieces)
                      : (w.currentQty - outgoingBasePieces)
                          .clamp(0.0, double.infinity),
                  minStock: w.minStock,
                  criticalStock: w.criticalStock,
                  maxStock: w.maxStock,
                  reorderQty: w.reorderQty,
                  shelfLocation: w.shelfLocation,
                )
              else
                w,
          ]
        : [
            ...existing.warehouseStocks,
            ProductWarehouseStock(
              warehouseId: warehouseId,
              currentQty: allowNegativeStock ? -outgoingBasePieces : 0.0,
            ),
          ];

    final updatedProduct = existing.copyWith(
      averageCost: nextAverageCost,
      warehouseStocks: updatedStocks,
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      products: [
        for (final p in state.products)
          if (p.id == productId) updatedProduct else p,
      ],
    );
  }

  void _applyWarehouseDeltas({
    required String productId,
    required List<({String warehouseId, double delta})> changes,
  }) {
    final existing = state.products.cast<WatadProduct?>().firstWhere(
          (p) => p?.id == productId,
          orElse: () => null,
        );
    if (existing == null || existing.type == WatadProductType.service) return;

    var stocks = List<ProductWarehouseStock>.from(existing.warehouseStocks);
    for (final change in changes) {
      if (change.delta == 0) continue;
      final idx = stocks.indexWhere((w) => w.warehouseId == change.warehouseId);
      if (idx >= 0) {
        final w = stocks[idx];
        stocks[idx] = ProductWarehouseStock(
          warehouseId: w.warehouseId,
          currentQty: w.currentQty + change.delta,
          minStock: w.minStock,
          criticalStock: w.criticalStock,
          maxStock: w.maxStock,
          reorderQty: w.reorderQty,
          shelfLocation: w.shelfLocation,
        );
      } else {
        stocks.add(
          ProductWarehouseStock(
            warehouseId: change.warehouseId,
            currentQty: change.delta,
          ),
        );
      }
    }

    final updatedProduct = existing.copyWith(
      warehouseStocks: stocks,
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      products: [
        for (final p in state.products)
          if (p.id == productId) updatedProduct else p,
      ],
    );
  }

  /// Applies a POS stock movement to [warehouseId]:
  /// negative [basePiecesDelta] deducts stock on sale, positive restores stock
  /// on customer return.
  void applyPosStockMovement({
    required String productId,
    required String warehouseId,
    required double basePiecesDelta,
  }) {
    if (basePiecesDelta == 0) return;
    _applyWarehouseDeltas(
      productId: productId,
      changes: [(warehouseId: warehouseId, delta: basePiecesDelta)],
    );
  }

  /// Atomically shifts [quantity] from [sourceWarehouseId] to
  /// [destinationWarehouseId] without altering the product's AVCO.
  void applyInterWarehouseTransfer({
    required String productId,
    required String sourceWarehouseId,
    required String destinationWarehouseId,
    required double quantity,
  }) {
    if (quantity <= 0 || sourceWarehouseId == destinationWarehouseId) return;
    _applyWarehouseDeltas(
      productId: productId,
      changes: [
        (warehouseId: sourceWarehouseId, delta: -quantity),
        (warehouseId: destinationWarehouseId, delta: quantity),
      ],
    );
  }

  /// Deducts [quantity] of wasted/damaged stock from [warehouseId] without
  /// altering unit average cost.
  void applyWasteDeduction({
    required String productId,
    required String warehouseId,
    required double quantity,
  }) {
    if (quantity <= 0) return;
    _applyWarehouseDeltas(
      productId: productId,
      changes: [(warehouseId: warehouseId, delta: -quantity)],
    );
  }

  /// Applies a posted barcode stocktake variance delta (`counted - system`)
  /// to [warehouseId] without altering AVCO.
  void applyStocktakeDelta({
    required String productId,
    required String warehouseId,
    required double varianceDelta,
  }) {
    if (varianceDelta == 0) return;
    _applyWarehouseDeltas(
      productId: productId,
      changes: [(warehouseId: warehouseId, delta: varianceDelta)],
    );
  }

  /// Clones category, brand, units, costs, warehouse thresholds, and POS
  /// controls into a fresh draft with a newly generated numeric `itemCode`
  /// and cleared barcodes.
  WatadProduct createDuplicateDraft(WatadProduct source) {
    final newId = 'prod_draft_${++_seq}';
    final newCode = generateNextItemCode();
    return source.copyWith(
      id: newId,
      itemCode: newCode,
      nameAr: '${source.nameAr} (نسخة)',
      receiptShortName: source.receiptShortName,
      nameEn: source.nameEn.isEmpty ? '' : '${source.nameEn} (Copy)',
      units: [
        for (final u in source.units)
          u.copyWith(
            id: '${u.id}_copy_$_seq',
            barcodes: const <ProductBarcodeEntry>[],
          ),
      ],
      warehouseStocks: [
        for (final w in source.warehouseStocks)
          ProductWarehouseStock(
            warehouseId: w.warehouseId,
            currentQty: 0,
            minStock: w.minStock,
            criticalStock: w.criticalStock,
            maxStock: w.maxStock,
            reorderQty: w.reorderQty,
            shelfLocation: w.shelfLocation,
          ),
      ],
      updatedAt: DateTime.now(),
    );
  }

  // --- Filter & Selection Actions ---

  ItemCodeGenerationMode get codeMode => state.codeMode;

  void setCodeMode(ItemCodeGenerationMode mode) {
    if (state.codeMode == mode) return;
    state = state.copyWith(codeMode: mode);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setCategoryFilter(String? categoryId) {
    state = state.copyWith(
      categoryIdFilter: categoryId,
      clearCategory: categoryId == null,
    );
  }

  void setMerchandiseFilter(MerchandiseFilterSelection selection) {
    state = state.copyWith(
      merchandiseFilter: selection,
      categoryIdFilter:
          selection.groupId ?? selection.departmentId ?? selection.sectorId,
      clearCategory: selection.isEmpty,
    );
  }

  void setSectorFilter(WatadSectorNature? sector) {
    state = state.copyWith(
      sectorFilter: sector,
      clearSector: sector == null,
    );
  }

  void setBrandFilter(String? brandId) {
    state = state.copyWith(
      brandIdFilter: brandId,
      clearBrand: brandId == null,
    );
  }

  void setSupplierFilter(String? supplierName) {
    state = state.copyWith(
      supplierFilter: supplierName,
      clearSupplier: supplierName == null,
    );
  }

  void toggleSort(ProductsSortColumn column) {
    if (state.sortColumn == column) {
      state = state.copyWith(sortAscending: !state.sortAscending);
    } else {
      state = state.copyWith(sortColumn: column, sortAscending: true);
    }
  }

  void setTypeFilter(WatadProductType? type) {
    state = state.copyWith(
      typeFilter: type,
      clearType: type == null,
    );
  }

  void setQuickFilter(ProductsQuickFilter filter) {
    state = state.copyWith(quickFilter: filter);
  }

  void clearFilters() {
    state = state.copyWith(
      searchQuery: '',
      clearCategory: true,
      clearSector: true,
      clearBrand: true,
      clearSupplier: true,
      clearType: true,
      quickFilter: ProductsQuickFilter.all,
    );
  }

  void selectProduct(String? id) {
    state = state.copyWith(
      selectedProductId: id,
      clearSelectedProduct: id == null,
    );
  }

  /// Helper to filter and sort products using live categories for hierarchy
  /// roll-up, sector nature checks, and active magazine offers.
  List<WatadProduct> filteredProducts(
    List<WatadCategoryNode> categories, {
    Map<String, ActiveProductOffer> activeOffers = const {},
  }) {
    final resolver = MerchandiseHierarchyResolver(categories);
    final q = state.searchQuery.trim().toLowerCase();

    final list = state.products.where((p) {
      if (!state.merchandiseFilter.isEmpty) {
        final ok = resolver.matchesFilter(
          productCategoryId: p.categoryId,
          sectorId: state.merchandiseFilter.sectorId,
          departmentId: state.merchandiseFilter.departmentId,
          groupId: state.merchandiseFilter.groupId,
        );
        if (!ok) return false;
      } else if (state.categoryIdFilter != null) {
        final node = resolver.byId(state.categoryIdFilter);
        final ok = resolver.matchesFilter(
          productCategoryId: p.categoryId,
          sectorId: node?.level == WatadCategoryLevel.division ? node!.id : null,
          departmentId:
              node?.level == WatadCategoryLevel.department ? node!.id : null,
          groupId: node?.level == WatadCategoryLevel.group ? node!.id : null,
        );
        if (!ok) return false;
      }
      if (state.sectorFilter != null) {
        final defaults = resolver.resolveInheritedDefaults(p.categoryId);
        if (defaults.sectorNature != state.sectorFilter) {
          return false;
        }
      }
      if (state.brandIdFilter != null && p.brandId != state.brandIdFilter) {
        return false;
      }
      if (state.supplierFilter != null &&
          !p.suppliers.any((s) => s.supplierName == state.supplierFilter)) {
        return false;
      }
      if (state.typeFilter != null && p.type != state.typeFilter) {
        return false;
      }

      switch (state.quickFilter) {
        case ProductsQuickFilter.all:
          break;
        case ProductsQuickFilter.lowAndCritical:
          final h = p.stockHealthStatus;
          if (h == StockHealthStatus.healthy) return false;
        case ProductsQuickFilter.activePromo:
          final hasCampaignPromo = activeOffers.containsKey(p.id);
          final hasUnitPromo = p.units.any((u) => p.isPromoActive(u));
          if (!hasCampaignPromo && !hasUnitPromo) return false;
        case ProductsQuickFilter.belowCost:
          if (activeOffers.containsKey(p.id)) {
            if (!(activeOffers[p.id]!.isBelowCost)) return false;
          } else if (!p.units.any((u) => p.isBelowCost(u) && !p.isPromoActive(u))) {
            return false;
          }
        case ProductsQuickFilter.multiFlavor:
          if (p.totalBarcodesCount <= 1 &&
              !p.units.any((u) => u.barcodes.any((b) => b.variantLabel != null))) {
            return false;
          }
        case ProductsQuickFilter.inactive:
          if (p.isActive) return false;
      }

      if (q.isEmpty) return true;

      if (p.itemCode.toLowerCase().contains(q) ||
          p.nameAr.toLowerCase().contains(q) ||
          p.nameEn.toLowerCase().contains(q) ||
          (p.pluCode?.toLowerCase().contains(q) ?? false)) {
        return true;
      }

      // Search by Sector, Department, Group name or Group numeric code
      final path = resolver.resolvePath(p.categoryId);
      if ((path.sector?.nameAr.toLowerCase().contains(q) ?? false) ||
          (path.department?.nameAr.toLowerCase().contains(q) ?? false) ||
          (path.group?.nameAr.toLowerCase().contains(q) ?? false) ||
          (path.group?.code.toLowerCase().contains(q) ?? false)) {
        return true;
      }

      for (final s in p.suppliers) {
        if (s.supplierName.toLowerCase().contains(q)) {
          return true;
        }
      }

      for (final u in p.units) {
        for (final b in u.barcodes) {
          if (b.barcode.toLowerCase().contains(q) ||
              (b.variantLabel?.toLowerCase().contains(q) ?? false)) {
            return true;
          }
        }
      }
      return false;
    }).toList();

    if (state.sortColumn != null) {
      final asc = state.sortAscending ? 1 : -1;
      list.sort((a, b) {
        final cmp = switch (state.sortColumn!) {
          ProductsSortColumn.itemCode => a.itemCode.compareTo(b.itemCode),
          ProductsSortColumn.name => a.nameAr.compareTo(b.nameAr),
          ProductsSortColumn.supplier =>
            a.primarySupplierName.compareTo(b.primarySupplierName),
          ProductsSortColumn.cost => a.averageCost.compareTo(b.averageCost),
          ProductsSortColumn.price => a
              .effectiveSalePrice(a.baseUnit)
              .compareTo(b.effectiveSalePrice(b.baseUnit)),
          ProductsSortColumn.stock => a.totalStock.compareTo(b.totalStock),
        };
        return cmp * asc;
      });
    }

    return list;
  }
}

final productsProvider = NotifierProvider<ProductsNotifier, ProductsState>(
  ProductsNotifier.new,
);

double maxCostOf(WatadProduct p) => math.max(p.averageCost, p.lastNetCost);
