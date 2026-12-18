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

/// Result item returned from shortage or catalog picker dialogs.
@immutable
class PickedPurchaseProduct {
  const PickedPurchaseProduct({
    required this.product,
    required this.unit,
    required this.quantity,
  });

  final WatadProduct product;
  final ProductUnitConfig unit;
  final double quantity;
}

/// Dialog listing all low/critical stock items for the selected supplier &
/// warehouse, with editable suggested carton quantities.
class SupplierShortagesDialog extends ConsumerStatefulWidget {
  const SupplierShortagesDialog({
    super.key,
    required this.supplierName,
    required this.warehouseName,
    required this.suggestions,
  });

  final String supplierName;
  final String warehouseName;
  final List<SupplierShortageSuggestion> suggestions;

  @override
  ConsumerState<SupplierShortagesDialog> createState() =>
      _SupplierShortagesDialogState();
}

class _SupplierShortagesDialogState
    extends ConsumerState<SupplierShortagesDialog> {
  late final Set<String> _selectedIds;
  late final Map<String, TextEditingController> _qtyControllers;

  @override
  void initState() {
    super.initState();
    _selectedIds = {
      for (final s in widget.suggestions) s.product.id,
    };
    _qtyControllers = {
      for (final s in widget.suggestions)
        s.product.id: TextEditingController(
          text: s.suggestedOrderUnits.toString(),
        ),
    };
  }

  @override
  void dispose() {
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final units = ref.watch(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};
    final allSelected =
        widget.suggestions.isNotEmpty &&
        _selectedIds.length == widget.suggestions.length;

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
          constraints: const BoxConstraints(maxWidth: 780, maxHeight: 560),
          child: Column(
            children: [
              // Header
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(
                    bottom: BorderSide(color: colors.border, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: colors.amber.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'نواقص المورد: ${widget.supplierName}',
                            style: textTheme.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'المخزن: ${widget.warehouseName} • ${widget.suggestions.length} صنف تحت حد الطلب',
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                      tooltip: 'إغلاق',
                    ),
                  ],
                ),
              ),

              if (widget.suggestions.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 36,
                          color: colors.emerald.primary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'لا توجد نواقص لهذا المورد في المخزن المحدد.',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                // Select All Bar
                Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: colors.canvas,
                    border: Border(
                      bottom: BorderSide(color: colors.border, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Checkbox(
                        value: allSelected,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _selectedIds.addAll(
                                widget.suggestions.map((s) => s.product.id),
                              );
                            } else {
                              _selectedIds.clear();
                            }
                          });
                        },
                      ),
                      Text(
                        'تحديد الكل (${_selectedIds.length} / ${widget.suggestions.length})',
                        style: textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

                // List
                Expanded(
                  child: ListView.separated(
                    itemCount: widget.suggestions.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      color: colors.border,
                    ),
                    itemBuilder: (context, index) {
                      final s = widget.suggestions[index];
                      final isChecked = _selectedIds.contains(s.product.id);
                      final pal = s.isCritical ? colors.rose : colors.amber;
                      final uomLabel = PurchaseOrderLineFactory.formatUnitLabel(
                        s.preferredUom,
                        unitNamesById: unitNames,
                      );

                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: isChecked,
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    _selectedIds.add(s.product.id);
                                  } else {
                                    _selectedIds.remove(s.product.id);
                                  }
                                });
                              },
                            ),
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.product.nameAr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'كود ${s.product.itemCode} • $uomLabel',
                                    style: context.tabularStyle(
                                      textTheme.labelSmall?.copyWith(
                                        color: colors.textMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: pal.tintBg,
                                border: Border.all(
                                  color: pal.tintBorder,
                                  width: 1,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${s.isCritical ? 'حرج' : 'منخفض'}: ${WatadProduct.formatNumber(s.currentStockBase, decimals: 0)} / حد ${WatadProduct.formatNumber(s.minStockBase, decimals: 0)}',
                                style: context.tabularStyle(
                                  textTheme.labelSmall?.copyWith(
                                    color: pal.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 86,
                              height: 32,
                              child: TextField(
                                controller: _qtyControllers[s.product.id],
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[\d.]'),
                                  ),
                                ],
                                style: context.tabularStyle(
                                  textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  filled: true,
                                  fillColor: colors.canvas,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(4),
                                    borderSide: BorderSide(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],

              // Footer
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(
                    top: BorderSide(color: colors.border, width: 1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('إلغاء'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _selectedIds.isEmpty
                          ? null
                          : () {
                              final picked = <PickedPurchaseProduct>[];
                              for (final s in widget.suggestions) {
                                if (!_selectedIds.contains(s.product.id)) {
                                  continue;
                                }
                                final qty =
                                    double.tryParse(
                                      _qtyControllers[s.product.id]?.text ?? '',
                                    ) ??
                                    s.suggestedOrderUnits.toDouble();
                                if (qty <= 0) continue;
                                picked.add(
                                  PickedPurchaseProduct(
                                    product: s.product,
                                    unit: s.preferredUom,
                                    quantity: qty,
                                  ),
                                );
                              }
                              Navigator.of(context).pop(picked);
                            },
                      icon: const Icon(Icons.playlist_add_check, size: 16),
                      label: Text('إضافة المحدد للأمر (${_selectedIds.length})'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bulk catalog picker dialog defaulting to the selected supplier's products
/// with an option to toggle all active system products.
class SupplierCatalogPickerDialog extends ConsumerStatefulWidget {
  const SupplierCatalogPickerDialog({
    super.key,
    this.supplierName,
    required this.warehouseId,
    required this.existingProductIds,
  });

  final String? supplierName;
  final String warehouseId;
  final Set<String> existingProductIds;

  @override
  ConsumerState<SupplierCatalogPickerDialog> createState() =>
      _SupplierCatalogPickerDialogState();
}

class _SupplierCatalogPickerDialogState
    extends ConsumerState<SupplierCatalogPickerDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  late bool _showAllProducts;
  MerchandiseFilterSelection _merchandiseFilter =
      const MerchandiseFilterSelection();
  final Set<String> _selectedIds = {};
  final Map<String, TextEditingController> _qtyControllers = {};

  @override
  void initState() {
    super.initState();
    _showAllProducts =
        widget.supplierName == null || widget.supplierName!.trim().isEmpty;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _qtyCtrlFor(String productId) {
    return _qtyControllers.putIfAbsent(
      productId,
      () => TextEditingController(text: '1'),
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

    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = allProducts.where((p) {
      if (!p.isActive) return false;
      if (!_showAllProducts &&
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
      if (query.isNotEmpty) {
        final matchName = p.nameAr.toLowerCase().contains(query);
        final matchCode = p.itemCode.toLowerCase().contains(query);
        final matchBarcode = p.units.any(
          (u) => u.barcodes.any(
            (b) => b.barcode.toLowerCase().contains(query),
          ),
        );
        if (!matchName && !matchCode && !matchBarcode) return false;
      }
      return true;
    }).toList();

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
          constraints: const BoxConstraints(maxWidth: 840, maxHeight: 600),
          child: Column(
            children: [
              // Header
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(
                    bottom: BorderSide(color: colors.border, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 18,
                      color: colors.indigo.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.supplierName != null &&
                                widget.supplierName!.isNotEmpty &&
                                !_showAllProducts
                            ? 'كتالوج المورد: ${widget.supplierName}'
                            : 'كتالوج أصناف النظام',
                        style: textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                      tooltip: 'إغلاق',
                    ),
                  ],
                ),
              ),

              // Filter toolbar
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
                      width: 280,
                      child: WatadTextField(
                        controller: _searchCtrl,
                        hintText: 'بحث بالاسم، الكود، أو الباركود...',
                        prefixIcon: const Icon(Icons.search, size: 16),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    WatadMerchandiseFilterBar(
                      selection: _merchandiseFilter,
                      compact: true,
                      onChanged: (sel) =>
                          setState(() => _merchandiseFilter = sel),
                    ),
                    if (widget.supplierName != null &&
                        widget.supplierName!.isNotEmpty)
                      FilterChip(
                        selected: _showAllProducts,
                        label: const Text('كل أصناف النظام'),
                        onSelected: (v) =>
                            setState(() => _showAllProducts = v),
                      ),
                  ],
                ),
              ),

              // List
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'لا توجد أصناف مطابقة.',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          color: colors.border,
                        ),
                        itemBuilder: (context, index) {
                          final p = filtered[index];
                          final u =
                              PurchaseOrderLineFactory.selectDefaultPurchaseUnit(
                            p,
                          );
                          final uomLabel =
                              PurchaseOrderLineFactory.formatUnitLabel(
                            u,
                            unitNamesById: unitNames,
                          );
                          final isSelected = _selectedIds.contains(p.id);
                          final alreadyInOrder =
                              widget.existingProductIds.contains(p.id);

                          double stockInWh = 0;
                          for (final ws in p.warehouseStocks) {
                            if (ws.warehouseId == widget.warehouseId) {
                              stockInWh = ws.currentQty;
                              break;
                            }
                          }

                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: isSelected,
                                  onChanged: (v) {
                                    setState(() {
                                      if (v == true) {
                                        _selectedIds.add(p.id);
                                      } else {
                                        _selectedIds.remove(p.id);
                                      }
                                    });
                                  },
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              p.nameAr,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.labelMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          if (alreadyInOrder) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 5,
                                                vertical: 1,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colors.blue.tintBg,
                                                border: Border.all(
                                                  color: colors.blue.tintBorder,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(3),
                                              ),
                                              child: Text(
                                                'مضاف',
                                                style: textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: colors.blue.primary,
                                                  fontSize: 10,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        'كود ${p.itemCode} • $uomLabel • الرصيد: ${WatadProduct.formatNumber(stockInWh, decimals: 0)}',
                                        style: context.tabularStyle(
                                          textTheme.labelSmall?.copyWith(
                                            color: colors.textMuted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '${WatadProduct.formatNumber(p.lastOrderCost * u.conversionFactor)} ج.م',
                                  style: context.tabularStyle(
                                    textTheme.labelSmall?.copyWith(
                                      color: colors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  width: 80,
                                  height: 32,
                                  child: TextField(
                                    controller: _qtyCtrlFor(p.id),
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'[\d.]'),
                                      ),
                                    ],
                                    onChanged: (_) {
                                      if (!_selectedIds.contains(p.id)) {
                                        setState(() => _selectedIds.add(p.id));
                                      }
                                    },
                                    style: context.tabularStyle(
                                      textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 6,
                                      ),
                                      filled: true,
                                      fillColor: colors.canvas,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(4),
                                        borderSide: BorderSide(
                                          color: colors.border,
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              // Footer
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(
                    top: BorderSide(color: colors.border, width: 1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('إلغاء'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _selectedIds.isEmpty
                          ? null
                          : () {
                              final picked = <PickedPurchaseProduct>[];
                              for (final p in allProducts) {
                                if (!_selectedIds.contains(p.id)) continue;
                                final u = PurchaseOrderLineFactory
                                    .selectDefaultPurchaseUnit(p);
                                final qty =
                                    double.tryParse(
                                      _qtyControllers[p.id]?.text ?? '1',
                                    ) ??
                                    1;
                                if (qty <= 0) continue;
                                picked.add(
                                  PickedPurchaseProduct(
                                    product: p,
                                    unit: u,
                                    quantity: qty,
                                  ),
                                );
                              }
                              Navigator.of(context).pop(picked);
                            },
                      icon: const Icon(Icons.add, size: 16),
                      label: Text('إضافة (${_selectedIds.length}) صنف'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quick dialog for editing a single line's note.
Future<String?> showPurchaseLineNoteDialog(
  BuildContext context, {
  required String productName,
  String? initialNote,
}) {
  final ctrl = TextEditingController(text: initialNote ?? '');
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      final colors = ctx.watadColors;
      final spacing = ctx.watadSpacing;
      return Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: colors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            side: BorderSide(color: colors.borderStrong, width: 1),
          ),
          title: Text('ملاحظة بند: $productName'),
          content: SizedBox(
            width: 380,
            child: WatadTextField(
              controller: ctrl,
              hintText: 'مثال: بونص متفق عليه أو نكهة محددة...',
              maxLines: 2,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('حفظ الملاحظة'),
            ),
          ],
        ),
      );
    },
  );
}
