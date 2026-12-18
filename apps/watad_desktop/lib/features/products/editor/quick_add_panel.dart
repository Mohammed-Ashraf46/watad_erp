import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../master_data/presentation/widgets/watad_merchandise_picker.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../models/product_models.dart';
import '../providers/products_provider.dart';
import 'product_editor_draft.dart';

/// High-speed Quick Add Mode (`إدخال سريع`) sharing the exact same underlying
/// [ProductEditorController] draft state as Full Mode.
class QuickAddPanel extends ConsumerStatefulWidget {
  const QuickAddPanel({
    super.key,
    required this.controller,
  });

  final ProductEditorController controller;

  @override
  ConsumerState<QuickAddPanel> createState() => _QuickAddPanelState();
}

class _QuickAddPanelState extends ConsumerState<QuickAddPanel> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _flavorCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _minStockCtrl;
  String? _barcodeError;

  @override
  void initState() {
    super.initState();
    final d = widget.controller.draft;
    _codeCtrl = TextEditingController(text: d.itemCode);
    _nameCtrl = TextEditingController(text: d.nameAr);
    _barcodeCtrl = TextEditingController(
      text: d.baseUnit.barcodes.isNotEmpty
          ? d.baseUnit.barcodes.first.barcode
          : '',
    );
    _flavorCtrl = TextEditingController(
      text: d.baseUnit.barcodes.isNotEmpty
          ? (d.baseUnit.barcodes.first.variantLabel ?? '')
          : '',
    );
    _costCtrl = TextEditingController(
      text: d.averageCost > 0 ? d.averageCost.toStringAsFixed(2) : '',
    );
    _priceCtrl = TextEditingController(
      text: d.baseUnit.salePrice > 0 ? d.baseUnit.salePrice.toStringAsFixed(2) : '',
    );
    final posStock = d.warehouseStocks.isNotEmpty ? d.warehouseStocks.first : null;
    _stockCtrl = TextEditingController(
      text: posStock != null && posStock.currentQty > 0
          ? posStock.currentQty.toString()
          : '',
    );
    _minStockCtrl = TextEditingController(
      text: posStock != null && posStock.minStock > 0
          ? posStock.minStock.toString()
          : '',
    );
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _barcodeCtrl.dispose();
    _flavorCtrl.dispose();
    _costCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    super.dispose();
  }

  void _syncBarcode() {
    final code = _barcodeCtrl.text.trim();
    final base = widget.controller.draft.baseUnit;
    if (code.isEmpty) {
      widget.controller.updateUnitConfig(
        base.id,
        base.copyWith(barcodes: const []),
      );
      setState(() => _barcodeError = null);
      return;
    }

    final conflict = ref.read(productsProvider.notifier).findBarcodeConflict(
          code,
          excludeProductId:
              widget.controller.isNewMode ? null : widget.controller.draft.id,
        );
    if (conflict != null) {
      setState(() {
        _barcodeError = 'الباركود مستخدم في "${conflict.productName}"';
      });
      return;
    }
    setState(() => _barcodeError = null);
    widget.controller.updateUnitConfig(
      base.id,
      base.copyWith(
        barcodes: [
          ProductBarcodeEntry(
            barcode: code,
            variantLabel: _flavorCtrl.text.trim().isEmpty
                ? null
                : _flavorCtrl.text.trim(),
            isPrimary: true,
          ),
        ],
      ),
    );
  }

  void _syncDefaultPosStock() {
    final warehouses = ref.read(warehousesProvider);
    final defaultWh = warehouses.firstWhere(
      (w) => w.isDefaultPos,
      orElse: () => warehouses.first,
    );
    final qty = double.tryParse(_stockCtrl.text.trim()) ?? 0;
    final min = double.tryParse(_minStockCtrl.text.trim()) ?? 0;
    final existing = widget.controller.draft.warehouseStocks
        .cast<ProductWarehouseStock?>()
        .firstWhere((w) => w?.warehouseId == defaultWh.id, orElse: () => null);
    widget.controller.upsertWarehouseStock(
      ProductWarehouseStock(
        warehouseId: defaultWh.id,
        currentQty: qty,
        minStock: min,
        criticalStock: existing?.criticalStock ?? 0,
        maxStock: existing?.maxStock ?? 0,
        reorderQty: existing?.reorderQty ?? 0,
        shelfLocation: existing?.shelfLocation,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final categories = ref.watch(categoriesProvider);
    widget.controller.updateCategories(categories);
    final units = ref.watch(unitsProvider);

    final draft = widget.controller.draft;
    final base = draft.baseUnit;
    final margin = draft.profitMarginPercent(base);
    final activeCost = math.max(draft.averageCost, draft.lastNetCost);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'الإدخال السريع للصنف'),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 2,
                child: WatadTextField(
                  controller: _codeCtrl,
                  label: 'الكود الرقمي',
                  hintText: '10001',
                  isRequired: true,
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: widget.controller.setItemCode,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: spacing.controlHeight + 4,
                child: OutlinedButton(
                  onPressed: () {
                    widget.controller.regenerateItemCode();
                    _codeCtrl.text = widget.controller.draft.itemCode;
                  },
                  child: const Text('توليد'),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 4,
                child: WatadTextField(
                  controller: _nameCtrl,
                  label: 'اسم الصنف (عربي)',
                  hintText: 'مثال: لبن جهينة كامل الدسم 1 لتر',
                  isRequired: true,
                  onChanged: widget.controller.setNameAr,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          WatadMerchandisePicker(
            selectedCategoryId:
                widget.controller.isCategoryComplete ? draft.categoryId : null,
            errorText: widget.controller.isCategoryComplete
                ? null
                : 'يرجى اختيار المجموعة (المستوى 3)',
            onIncompleteSelection: widget.controller.markCategoryIncomplete,
            onGroupSelected: (groupId, path) {
              if (path.group != null) {
                widget.controller.selectCategory(
                  path.group!,
                  allCategories: ref.read(categoriesProvider),
                );
              }
            },
          ),
          const SizedBox(height: 16),
          WatadDropdownField<String>(
            label: 'الوحدة الأساسية',
            value: units.any((u) => u.id == base.unitId)
                ? base.unitId
                : units.first.id,
            items: [
              for (final u in units)
                DropdownMenuItem(value: u.id, child: Text(u.nameAr)),
            ],
            onChanged: (id) {
              if (id != null) widget.controller.setBaseUnitId(id);
            },
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 3,
                child: WatadTextField(
                  controller: _barcodeCtrl,
                  label: 'الباركود الأساسي',
                  hintText: 'امسح أو اكتب الباركود...',
                  errorText: _barcodeError,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (_) => _syncBarcode(),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: spacing.controlHeight + 4,
                child: OutlinedButton(
                  onPressed: () {
                    final ean = widget.controller.generateEan13();
                    _barcodeCtrl.text = ean;
                    _syncBarcode();
                  },
                  child: const Text('EAN-13'),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 2,
                child: WatadTextField(
                  controller: _flavorCtrl,
                  label: 'النكهة / الوصف (اختياري)',
                  hintText: 'مثال: جبنة متبلة',
                  onChanged: (_) => _syncBarcode(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: WatadTextField(
                  controller: _costCtrl,
                  label: 'التكلفة الافتتاحية (ج.م)',
                  hintText: '0.00',
                  readOnly: !widget.controller.isNewMode,
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (v) {
                    final parsed = double.tryParse(v.trim()) ?? 0;
                    widget.controller.setOpeningCost(parsed);
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: WatadTextField(
                  controller: _priceCtrl,
                  label: 'سعر البيع (ج.م)',
                  hintText: '0.00',
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (v) {
                    final parsed = double.tryParse(v.trim()) ?? 0;
                    widget.controller.setUnitSalePrice(base.id, parsed);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: activeCost > 0 && base.salePrice < activeCost
                      ? colors.rose.tintBg
                      : colors.emerald.tintBg,
                  border: Border.all(
                    color: activeCost > 0 && base.salePrice < activeCost
                        ? colors.rose.tintBorder
                        : colors.emerald.tintBorder,
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'هامش الربح: ${margin.toStringAsFixed(1)}%',
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      color: activeCost > 0 && base.salePrice < activeCost
                          ? colors.rose.primary
                          : colors.emerald.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              for (final step in [0.25, 0.50, 1.0])
                ActionChip(
                  label: Text(
                    step == 1.0
                        ? 'تقريب 1 ج.م'
                        : 'تقريب ${step.toStringAsFixed(2)}',
                    style: context.tabularStyle(textTheme.labelSmall),
                  ),
                  onPressed: () {
                    widget.controller.roundUnitSalePrice(base.id, step);
                    _priceCtrl.text = widget.controller.draft.baseUnit.salePrice
                        .toStringAsFixed(2);
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: WatadTextField(
                  controller: _stockCtrl,
                  label: 'الرصيد الافتتاحي (صالة العرض)',
                  hintText: '0',
                  readOnly: !widget.controller.isNewMode,
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (_) => _syncDefaultPosStock(),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: WatadTextField(
                  controller: _minStockCtrl,
                  label: 'حد النقص / الطلب (Min)',
                  hintText: '0',
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (_) => _syncDefaultPosStock(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => widget.controller.setQuickMode(false),
              icon: const Icon(Icons.tune_outlined, size: 16),
              label: const Text('عرض كل الخيارات والتبويبات المتقدمة'),
            ),
          ),
        ],
      ),
    );
  }
}
