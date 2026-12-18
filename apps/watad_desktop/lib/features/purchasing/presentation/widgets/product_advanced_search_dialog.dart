import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../../master_data/providers/categories_provider.dart';
import '../../../master_data/providers/units_provider.dart';
import '../../../products/models/product_models.dart';
import '../../../products/providers/products_provider.dart';
import '../../utils/purchase_order_line_factory.dart';

/// High-speed keyboard-driven modal (`F3`) for searching large product catalogs
/// by name, numeric code, or barcode, with Category & Supplier filters.
class ProductAdvancedSearchDialog extends ConsumerStatefulWidget {
  const ProductAdvancedSearchDialog({
    super.key,
    this.supplierName,
    required this.warehouseId,
  });

  final String? supplierName;
  final String warehouseId;

  @override
  ConsumerState<ProductAdvancedSearchDialog> createState() =>
      _ProductAdvancedSearchDialogState();
}

class _ProductAdvancedSearchDialogState
    extends ConsumerState<ProductAdvancedSearchDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _supplierOnly = false;
  MerchandiseFilterSelection _merchandiseFilter =
      const MerchandiseFilterSelection();
  int _highlightedIndex = 0;

  @override
  void initState() {
    super.initState();
    _supplierOnly =
        widget.supplierName != null && widget.supplierName!.trim().isNotEmpty;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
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

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = allProducts.where((p) {
      if (!p.isActive) return false;
      if (_supplierOnly &&
          widget.supplierName != null &&
          widget.supplierName!.isNotEmpty) {
        final hasSup = p.suppliers.any(
          (s) => s.supplierName == widget.supplierName,
        );
        if (!hasSup) return false;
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
      if (q.isNotEmpty) {
        final matchName = p.nameAr.toLowerCase().contains(q) ||
            p.nameEn.toLowerCase().contains(q);
        final matchCode = p.itemCode.toLowerCase().contains(q);
        final matchBarcode = p.units.any(
          (u) => u.barcodes.any((b) => b.barcode.toLowerCase().contains(q)),
        );
        if (!matchName && !matchCode && !matchBarcode) return false;
      }
      return true;
    }).toList();

    final safeIdx =
        filtered.isEmpty ? 0 : _highlightedIndex.clamp(0, filtered.length - 1);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          side: BorderSide(color: colors.borderStrong, width: 1),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860, maxHeight: 580),
          child: Column(
            children: [
              // Header
              Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(
                    bottom: BorderSide(color: colors.border, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 18, color: colors.indigo.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'بحث متقدم في الأصناف (F3)',
                        style: textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      '↑↓ للتنقل • Enter للإضافة • Esc للإغلاق',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),

              // Search & Filter Bar
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.canvas,
                  border: Border(
                    bottom: BorderSide(color: colors.border, width: 1),
                  ),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 320,
                      child: Focus(
                        onKeyEvent: (_, event) {
                          if (event is KeyDownEvent && filtered.isNotEmpty) {
                            if (event.logicalKey ==
                                LogicalKeyboardKey.arrowDown) {
                              setState(() {
                                _highlightedIndex =
                                    (safeIdx + 1) % filtered.length;
                              });
                              return KeyEventResult.handled;
                            }
                            if (event.logicalKey ==
                                LogicalKeyboardKey.arrowUp) {
                              setState(() {
                                _highlightedIndex =
                                    (safeIdx - 1 + filtered.length) %
                                    filtered.length;
                              });
                              return KeyEventResult.handled;
                            }
                          }
                          return KeyEventResult.ignored;
                        },
                        child: WatadTextField(
                          controller: _searchCtrl,
                          focusNode: _searchFocus,
                          hintText: 'ابحث بالاسم، الكود، أو الباركود...',
                          prefixIcon: const Icon(Icons.search, size: 16),
                          onChanged: (_) =>
                              setState(() => _highlightedIndex = 0),
                          onSubmitted: (_) {
                            if (filtered.isNotEmpty) {
                              Navigator.of(context).pop(filtered[safeIdx]);
                            }
                          },
                        ),
                      ),
                    ),
                    WatadMerchandiseFilterBar(
                      selection: _merchandiseFilter,
                      compact: true,
                      onChanged: (sel) => setState(() {
                        _merchandiseFilter = sel;
                        _highlightedIndex = 0;
                      }),
                    ),
                    if (widget.supplierName != null &&
                        widget.supplierName!.isNotEmpty)
                      FilterChip(
                        selected: _supplierOnly,
                        label: const Text('أصناف المورد فقط'),
                        onSelected: (v) => setState(() {
                          _supplierOnly = v;
                          _highlightedIndex = 0;
                        }),
                      ),
                  ],
                ),
              ),

              // Virtualized Results
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'لا توجد أصناف مطابقة للبحث.',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: filtered.length,
                        itemExtent: 64,
                        itemBuilder: (context, index) {
                          final p = filtered[index];
                          final path = resolver.resolvePath(p.categoryId);
                          final isSelected = index == safeIdx;
                          final u = PurchaseOrderLineFactory
                              .selectDefaultPurchaseUnit(p);
                          final uomLabel =
                              PurchaseOrderLineFactory.formatUnitLabel(
                            u,
                            unitNamesById: unitNames,
                          );
                          double stockInWh = 0;
                          for (final ws in p.warehouseStocks) {
                            if (ws.warehouseId == widget.warehouseId) {
                              stockInWh = ws.currentQty;
                              break;
                            }
                          }
                          final unitCost = p.lastNetCost * u.conversionFactor;

                          return InkWell(
                            onTap: () => Navigator.of(context).pop(p),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected ? colors.indigo.tintBg : null,
                                border: Border(
                                  bottom: BorderSide(
                                    color: colors.border,
                                    width: 1,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 72,
                                    child: Text(
                                      p.itemCode,
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: colors.indigo.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.nameAr,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.labelMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (path.group != null)
                                          Text(
                                            '${path.group!.nameAr} • ${path.parentBreadcrumb}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: colors.textMuted,
                                              fontSize: 10.5,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 110,
                                    child: Text(
                                      uomLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 90,
                                    child: Text(
                                      'رصيد: ${WatadProduct.formatNumber(stockInWh, decimals: 0)}',
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: colors.textMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 110,
                                    child: Text(
                                      'تكلفة: ${WatadProduct.formatNumber(unitCost)}',
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: colors.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 100,
                                    child: Text(
                                      'بيع: ${WatadProduct.formatNumber(p.baseUnit.salePrice)} ج.م',
                                      textAlign: TextAlign.end,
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
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
