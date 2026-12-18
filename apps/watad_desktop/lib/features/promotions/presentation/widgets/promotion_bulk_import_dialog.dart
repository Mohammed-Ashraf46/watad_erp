import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../../master_data/providers/categories_provider.dart';
import '../../../master_data/providers/units_provider.dart';
import '../../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../../partners/providers/partners_provider.dart';
import '../../../products/models/product_models.dart';
import '../../../products/providers/products_provider.dart';

/// Result returned when importing a filtered batch of products into a promotion.
@immutable
class BulkPromotionImportResult {
  const BulkPromotionImportResult({
    required this.products,
    required this.discountPercent,
    required this.minQty,
    required this.maxQty,
  });

  final List<WatadProduct> products;
  final double discountPercent;
  final double minQty;
  final double maxQty;
}

/// Modal allowing category (`القطاع ← القسم ← المجموعة`) & supplier bulk import
/// with a uniform discount % and optional `minQty` / `maxQty` rules.
class PromotionBulkImportDialog extends ConsumerStatefulWidget {
  const PromotionBulkImportDialog({
    super.key,
    required this.existingProductIds,
  });

  final Set<String> existingProductIds;

  @override
  ConsumerState<PromotionBulkImportDialog> createState() =>
      _PromotionBulkImportDialogState();
}

class _PromotionBulkImportDialogState
    extends ConsumerState<PromotionBulkImportDialog> {
  MerchandiseFilterSelection _merchandiseFilter =
      const MerchandiseFilterSelection();
  String? _supplierFilter;
  final TextEditingController _discountCtrl = TextEditingController(text: '10');
  final TextEditingController _minQtyCtrl = TextEditingController(text: '0');
  final TextEditingController _maxQtyCtrl = TextEditingController(text: '0');
  final Set<String> _deselectedIds = {};
  bool _includeExisting = false;

  @override
  void dispose() {
    _discountCtrl.dispose();
    _minQtyCtrl.dispose();
    _maxQtyCtrl.dispose();
    super.dispose();
  }

  List<WatadProduct> _matchingProducts(
    List<WatadProduct> allProducts,
    MerchandiseHierarchyResolver resolver,
  ) {
    return allProducts.where((p) {
      if (!p.isActive) return false;
      if (!_includeExisting && widget.existingProductIds.contains(p.id)) {
        return false;
      }
      if (!_merchandiseFilter.isEmpty &&
          !resolver.matchesFilter(
            productCategoryId: p.categoryId,
            sectorId: _merchandiseFilter.sectorId,
            departmentId: _merchandiseFilter.departmentId,
            groupId: _merchandiseFilter.groupId,
          )) {
        return false;
      }
      if (_supplierFilter != null &&
          !p.suppliers.any((s) => s.supplierName == _supplierFilter)) {
        return false;
      }
      return true;
    }).toList();
  }

  void _submit(List<WatadProduct> candidates) {
    final disc =
        (double.tryParse(_discountCtrl.text.trim()) ?? 0.0).clamp(0.0, 99.0);
    final minQ =
        (double.tryParse(_minQtyCtrl.text.trim()) ?? 0.0).clamp(0.0, 99999.0);
    final maxQ =
        (double.tryParse(_maxQtyCtrl.text.trim()) ?? 0.0).clamp(0.0, 99999.0);

    final selected = [
      for (final p in candidates)
        if (!_deselectedIds.contains(p.id)) p,
    ];
    if (selected.isEmpty) return;

    Navigator.of(context).pop(
      BulkPromotionImportResult(
        products: selected,
        discountPercent: disc,
        minQty: minQ,
        maxQty: maxQ,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final allProducts = ref.watch(productsProvider).products;
    final resolver = ref.watch(merchandiseHierarchyProvider);
    final units = ref.watch(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};
    ref.watch(partnersProvider);
    final suppliers = (<String>{
      ...ref.read(partnersProvider.notifier).activeSupplierNames,
      ...ref.read(productsProvider).distinctSuppliers,
    }.toList()
      ..sort());

    final candidates = _matchingProducts(allProducts, resolver);
    final selectedCount =
        candidates.where((p) => !_deselectedIds.contains(p.id)).length;
    final discPct =
        (double.tryParse(_discountCtrl.text.trim()) ?? 0.0).clamp(0.0, 99.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
        },
        child: Dialog(
          backgroundColor: colors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            side: BorderSide(color: colors.borderStrong, width: 1),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860, maxHeight: 650),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: colors.panel,
                    border: Border(bottom: BorderSide(color: colors.border)),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(spacing.borderRadius),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: colors.emerald.tintBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.emerald.tintBorder),
                        ),
                        child: Icon(
                          Icons.library_add_outlined,
                          size: 16,
                          color: colors.emerald.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'استيراد مجمع للأصناف حسب التصنيف أو المورد',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),

                // Filters + Discount Parameters
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.canvas,
                    border: Border(bottom: BorderSide(color: colors.border)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          WatadMerchandiseFilterBar(
                            selection: _merchandiseFilter,
                            onChanged: (sel) => setState(() {
                              _merchandiseFilter = sel;
                            }),
                            compact: true,
                          ),
                          SizedBox(
                            width: 240,
                            child: WatadDropdownField<String?>(
                              label: 'تصفية بالمورد',
                              value: suppliers.contains(_supplierFilter)
                                  ? _supplierFilter
                                  : null,
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('كل الموردين'),
                                ),
                                for (final s in suppliers)
                                  DropdownMenuItem<String?>(
                                    value: s,
                                    child: Text(
                                      s,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() {
                                _supplierFilter = v;
                              }),
                            ),
                          ),
                          SizedBox(
                            width: 150,
                            child: WatadTextField(
                              label: 'نسبة الخصم الموحدة %',
                              controller: _discountCtrl,
                              hintText: '10',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[\d.]'),
                                ),
                              ],
                              textStyle: context.tabularStyle(
                                textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          SizedBox(
                            width: 130,
                            child: WatadTextField(
                              label: 'أقل كمية (اختياري)',
                              controller: _minQtyCtrl,
                              hintText: '0',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[\d.]'),
                                ),
                              ],
                              textStyle: context.tabularStyle(
                                textTheme.bodyMedium,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 130,
                            child: WatadTextField(
                              label: 'أقصى كمية (اختياري)',
                              controller: _maxQtyCtrl,
                              hintText: '0',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[\d.]'),
                                ),
                              ],
                              textStyle: context.tabularStyle(
                                textTheme.bodyMedium,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Checkbox(
                            value: _includeExisting,
                            onChanged: (v) => setState(() {
                              _includeExisting = v ?? false;
                            }),
                          ),
                          GestureDetector(
                            onTap: () => setState(() {
                              _includeExisting = !_includeExisting;
                            }),
                            child: Text(
                              'شمل الأصناف المضافة مسبقاً وتحديث أسعارها',
                              style: textTheme.labelMedium,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.emerald.tintBg,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: colors.emerald.tintBorder,
                              ),
                            ),
                            child: Text(
                              'المحدد للاستيراد: $selectedCount من ${candidates.length} صنف',
                              style: context.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  color: colors.emerald.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Candidate List
                Expanded(
                  child: candidates.isEmpty
                      ? Center(
                          child: Text(
                            'لا توجد أصناف مطابقة للفلاتر الحالية.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        )
                      : RepaintBoundary(
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: candidates.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: colors.border),
                            itemBuilder: (_, idx) {
                              final p = candidates[idx];
                              final base = p.baseUnit;
                              final checked = !_deselectedIds.contains(p.id);
                              final regular = base.salePrice;
                              final promo = double.parse(
                                (regular * (1.0 - discPct / 100.0))
                                    .toStringAsFixed(2),
                              );
                              final cost = p.lastNetCost > 0
                                  ? p.lastNetCost
                                  : p.averageCost;
                              final belowCost = promo < cost - 0.001;

                              return CheckboxListTile(
                                value: checked,
                                dense: true,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                onChanged: (val) => setState(() {
                                  if (val == true) {
                                    _deselectedIds.remove(p.id);
                                  } else {
                                    _deselectedIds.add(p.id);
                                  }
                                }),
                                title: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.panel,
                                        borderRadius: BorderRadius.circular(4),
                                        border:
                                            Border.all(color: colors.border),
                                      ),
                                      child: Text(
                                        p.itemCode,
                                        style: context.tabularStyle(
                                          textTheme.labelSmall?.copyWith(
                                            color: colors.accent,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        p.nameAr,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      unitNames[base.unitId] ?? base.unitId,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: colors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Row(
                                  children: [
                                    Text(
                                      'العادي: ${WatadProduct.formatNumber(regular)} ج.م  •  سعر العرض المقترح: ${WatadProduct.formatNumber(promo)} ج.م',
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: belowCost
                                              ? colors.rose.primary
                                              : colors.emerald.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (belowCost) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        '(أقل من التكلفة ${WatadProduct.formatNumber(cost)})',
                                        style: context.tabularStyle(
                                          textTheme.labelSmall?.copyWith(
                                            color: colors.rose.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                ),

                // Footer Actions
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.panel,
                    border: Border(top: BorderSide(color: colors.border)),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(spacing.borderRadius),
                    ),
                  ),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: candidates.isEmpty
                            ? null
                            : () => setState(() {
                                  if (_deselectedIds.isEmpty) {
                                    _deselectedIds.addAll(
                                      candidates.map((e) => e.id),
                                    );
                                  } else {
                                    _deselectedIds.clear();
                                  }
                                }),
                        child: Text(
                          _deselectedIds.isEmpty
                              ? 'إلغاء تحديد الكل'
                              : 'تحديد الكل',
                        ),
                      ),
                      const Spacer(),
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('إلغاء'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: selectedCount == 0
                            ? null
                            : () => _submit(candidates),
                        icon: const Icon(Icons.download_done_rounded, size: 16),
                        label: Text(
                          'استيراد ($selectedCount صنف) وتطبيق خصم ${discPct.toStringAsFixed(0)}%',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
