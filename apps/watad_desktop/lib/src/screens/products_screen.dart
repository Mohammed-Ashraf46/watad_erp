import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../features/master_data/models/master_data_models.dart';
import '../../features/master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../features/master_data/providers/brands_tags_provider.dart';
import '../../features/master_data/providers/categories_provider.dart';
import '../../features/master_data/providers/units_provider.dart';
import '../../features/master_data/providers/warehouses_provider.dart';
import '../../features/partners/providers/partners_provider.dart';
import '../../features/printing/providers/print_providers.dart';
import '../../features/products/models/product_models.dart';
import '../../features/products/providers/products_provider.dart';
import '../../features/products/widgets/product_quick_peek_drawer.dart';
import '../../features/promotions/models/promotion_models.dart';
import '../../features/promotions/providers/promotions_provider.dart';
import '../../features/purchasing/presentation/widgets/watad_floating_toast.dart';
import '../workspace/workspace_notifier.dart';

/// Production-grade Master Products List (`دليل الأصناف والمنتجات`) with
/// Supplier column & filter, column sorting, promo/below-cost row highlights,
/// and Quick Peek Drawer.
class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _horizontalScrollController = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(productsProvider).searchQuery;
  }

  @override
  void dispose() {
    _toast.dismiss();
    _searchController.dispose();
    _horizontalScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final state = ref.watch(productsProvider);
    final notifier = ref.read(productsProvider.notifier);
    final categories = ref.watch(categoriesProvider);
    final units = ref.watch(unitsProvider);
    final warehouses = ref.watch(warehousesProvider);
    final brands = ref.watch(brandsTagsProvider).brands;
    ref.watch(partnersProvider);
    final activeOffers = ref.watch(activeProductOffersProvider);
    final partnerSuppliers =
        ref.read(partnersProvider.notifier).activeSupplierNames;
    final workspace = ref.read(workspaceProvider.notifier);

    final catMap = {for (final c in categories) c.id: c};
    final unitMap = {for (final u in units) u.id: u};
    final brandMap = {for (final b in brands) b.id: b};

    final all = state.products;
    final suppliers = (<String>{
      ...partnerSuppliers,
      ...state.distinctSuppliers,
    }.toList()
      ..sort());
    final filtered = notifier.filteredProducts(
      categories,
      activeOffers: activeOffers,
    );

    final lowCount = all
        .where((p) => p.stockHealthStatus != StockHealthStatus.healthy)
        .length;
    final promoCount = all
        .where(
          (p) =>
              activeOffers.containsKey(p.id) ||
              p.units.any((u) => p.isPromoActive(u)),
        )
        .length;
    final belowCostCount = all
        .where(
          (p) => activeOffers.containsKey(p.id)
              ? activeOffers[p.id]!.isBelowCost
              : p.units.any((u) => p.isBelowCost(u) && !p.isPromoActive(u)),
        )
        .length;

    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, viewport) {
            final useScrollLayout =
                viewport.maxHeight < 620 || viewport.maxWidth < 720;

            final header = Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'دليل الأصناف والمنتجات',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.panel,
                        border: Border.all(color: colors.border, width: 1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${filtered.length} صنف',
                        style: context.tabularStyle(textTheme.labelSmall),
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: spacing.controlHeight + 2,
                  child: FilledButton.icon(
                    onPressed: () => workspace.openProductEditorTab(
                      titleOverride: 'صنف جديد',
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('إضافة صنف جديد'),
                  ),
                ),
              ],
            );

            final kpiStrip = LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 820
                    ? 4
                    : (constraints.maxWidth >= 480 ? 2 : 1);
                final gap = spacing.sm;
                final itemW = (constraints.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    _KpiFilterCard(
                      width: itemW,
                      label: 'إجمالي الأصناف',
                      value: '${all.length}',
                      palette: colors.blue,
                      selected: state.quickFilter == ProductsQuickFilter.all,
                      onTap: () =>
                          notifier.setQuickFilter(ProductsQuickFilter.all),
                    ),
                    _KpiFilterCard(
                      width: itemW,
                      label: 'نواقص وحرج',
                      value: '$lowCount',
                      palette: colors.amber,
                      selected: state.quickFilter ==
                          ProductsQuickFilter.lowAndCritical,
                      onTap: () => notifier.setQuickFilter(
                        state.quickFilter ==
                                ProductsQuickFilter.lowAndCritical
                            ? ProductsQuickFilter.all
                            : ProductsQuickFilter.lowAndCritical,
                      ),
                    ),
                    _KpiFilterCard(
                      width: itemW,
                      label: 'عروض نشطة',
                      value: '$promoCount',
                      palette: colors.emerald,
                      selected:
                          state.quickFilter == ProductsQuickFilter.activePromo,
                      onTap: () => notifier.setQuickFilter(
                        state.quickFilter == ProductsQuickFilter.activePromo
                            ? ProductsQuickFilter.all
                            : ProductsQuickFilter.activePromo,
                      ),
                    ),
                    _KpiFilterCard(
                      width: itemW,
                      label: 'أقل من التكلفة',
                      value: '$belowCostCount',
                      palette: colors.rose,
                      selected:
                          state.quickFilter == ProductsQuickFilter.belowCost,
                      onTap: () => notifier.setQuickFilter(
                        state.quickFilter == ProductsQuickFilter.belowCost
                            ? ProductsQuickFilter.all
                            : ProductsQuickFilter.belowCost,
                      ),
                    ),
                  ],
                );
              },
            );

            final filterToolbar = Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 300,
                  height: 40,
                  child: TextField(
                    controller: _searchController,
                    onChanged: notifier.setSearchQuery,
                    textAlignVertical: TextAlignVertical.center,
                    style: textTheme.bodySmall?.copyWith(height: 1.35),
                    decoration: InputDecoration(
                      hintText: 'بحث بالكود، الاسم، المورد، الباركود، أو النكهة...',
                      prefixIcon: const Icon(Icons.search, size: 16),
                      suffixIcon: state.searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                notifier.setSearchQuery('');
                              },
                              icon: const Icon(Icons.close, size: 14),
                            )
                          : null,
                    ),
                  ),
                ),
                WatadMerchandiseFilterBar(
                  selection: state.merchandiseFilter,
                  onChanged: notifier.setMerchandiseFilter,
                  compact: true,
                ),
                _CompactFilterDropdown<String?>(
                  value: suppliers.contains(state.supplierFilter)
                      ? state.supplierFilter
                      : null,
                  hint: 'المورد',
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('كل الموردين'),
                    ),
                    for (final s in suppliers)
                      DropdownMenuItem<String?>(
                        value: s,
                        child: Text(s),
                      ),
                  ],
                  onChanged: notifier.setSupplierFilter,
                ),
                _CompactFilterDropdown<WatadSectorNature?>(
                  value: state.sectorFilter,
                  hint: 'القطاع',
                  items: [
                    const DropdownMenuItem<WatadSectorNature?>(
                      value: null,
                      child: Text('كل القطاعات'),
                    ),
                    for (final s in WatadSectorNature.values)
                      DropdownMenuItem<WatadSectorNature?>(
                        value: s,
                        child: Text(s.labelAr),
                      ),
                  ],
                  onChanged: notifier.setSectorFilter,
                ),
                _CompactFilterDropdown<String?>(
                  value: state.brandIdFilter,
                  hint: 'العلامة',
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('كل العلامات'),
                    ),
                    for (final b in brands)
                      DropdownMenuItem<String?>(
                        value: b.id,
                        child: Text(b.nameAr),
                      ),
                  ],
                  onChanged: notifier.setBrandFilter,
                ),
                _CompactFilterDropdown<WatadProductType?>(
                  value: state.typeFilter,
                  hint: 'النوع',
                  items: [
                    const DropdownMenuItem<WatadProductType?>(
                      value: null,
                      child: Text('كل الأنواع'),
                    ),
                    for (final t in WatadProductType.values)
                      DropdownMenuItem<WatadProductType?>(
                        value: t,
                        child: Text(t.labelAr),
                      ),
                  ],
                  onChanged: notifier.setTypeFilter,
                ),
                if (state.hasActiveFilters)
                  TextButton.icon(
                    onPressed: () {
                      _searchController.clear();
                      notifier.clearFilters();
                    },
                    icon: const Icon(Icons.filter_alt_off_outlined, size: 15),
                    label: const Text('مسح الفلاتر'),
                  ),
              ],
            );

            final quickPills = SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final qf in ProductsQuickFilter.values) ...[
                    InkWell(
                      onTap: () => notifier.setQuickFilter(qf),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: state.quickFilter == qf
                              ? colors.accentSubtle
                              : colors.surface,
                          border: Border.all(
                            color: state.quickFilter == qf
                                ? colors.accent
                                : colors.border,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          qf.labelAr,
                          style: textTheme.labelSmall?.copyWith(
                            color: state.quickFilter == qf
                                ? colors.accent
                                : colors.textSecondary,
                            fontWeight: state.quickFilter == qf
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            );

            final tableBox = RepaintBoundary(
              child: Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.border, width: 1),
                  borderRadius: BorderRadius.circular(spacing.borderRadius),
                ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final tableWidth = constraints.maxWidth < 1140
                      ? 1140.0
                      : constraints.maxWidth;

                  return Scrollbar(
                    controller: _horizontalScrollController,
                    thumbVisibility: constraints.maxWidth < 1140,
                    child: SingleChildScrollView(
                      controller: _horizontalScrollController,
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: tableWidth,
                        child: Column(
                          children: [
                            Container(
                              height: spacing.rowHeight,
                              color: colors.tableHeader,
                              padding: EdgeInsets.symmetric(
                                horizontal: spacing.md,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 96,
                                    child: _SortableHeader(
                                      label: 'الكود الرقمي',
                                      column: ProductsSortColumn.itemCode,
                                      activeColumn: state.sortColumn,
                                      ascending: state.sortAscending,
                                      onTap: () => notifier
                                          .toggleSort(ProductsSortColumn.itemCode),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 3,
                                    child: _SortableHeader(
                                      label: 'الصنف والتصنيف',
                                      column: ProductsSortColumn.name,
                                      activeColumn: state.sortColumn,
                                      ascending: state.sortAscending,
                                      onTap: () => notifier
                                          .toggleSort(ProductsSortColumn.name),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 2,
                                    child: _SortableHeader(
                                      label: 'المورد',
                                      column: ProductsSortColumn.supplier,
                                      activeColumn: state.sortColumn,
                                      ascending: state.sortAscending,
                                      onTap: () => notifier
                                          .toggleSort(ProductsSortColumn.supplier),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    width: 165,
                                    child: Text(
                                      'الوحدات والباركود',
                                      style: textTheme.labelSmall,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    width: 135,
                                    child: _SortableHeader(
                                      label: 'التكلفة (متوسط / آخر)',
                                      column: ProductsSortColumn.cost,
                                      activeColumn: state.sortColumn,
                                      ascending: state.sortAscending,
                                      isEnd: true,
                                      onTap: () => notifier
                                          .toggleSort(ProductsSortColumn.cost),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    width: 155,
                                    child: _SortableHeader(
                                      label: 'سعر البيع والهامش',
                                      column: ProductsSortColumn.price,
                                      activeColumn: state.sortColumn,
                                      ascending: state.sortAscending,
                                      isEnd: true,
                                      onTap: () => notifier
                                          .toggleSort(ProductsSortColumn.price),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    width: 105,
                                    child: _SortableHeader(
                                      label: 'إجمالي الرصيد',
                                      column: ProductsSortColumn.stock,
                                      activeColumn: state.sortColumn,
                                      ascending: state.sortAscending,
                                      isEnd: true,
                                      onTap: () => notifier
                                          .toggleSort(ProductsSortColumn.stock),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    width: 112,
                                    child: Text(
                                      'إجراءات',
                                      textAlign: TextAlign.center,
                                      style: textTheme.labelSmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: colors.border,
                            ),
                            Expanded(
                              child: filtered.isEmpty
                                  ? Center(
                                      child: Text(
                                        'لا توجد أصناف مطابقة لعبارة البحث',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: colors.textMuted,
                                        ),
                                      ),
                                    )
                                  : ListView.separated(
                                      itemCount: filtered.length,
                                      separatorBuilder: (_, _) => Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: colors.border,
                                      ),
                                      itemBuilder: (context, idx) {
                                        final item = filtered[idx];
                                        final resolver = ref.read(
                                          merchandiseHierarchyProvider,
                                        );
                                        final path = resolver
                                            .resolvePath(item.categoryId);
                                        final cat = catMap[item.categoryId];
                                        final baseUom =
                                            unitMap[item.baseUnit.unitId];
                                        final brand = item.brandId != null
                                            ? brandMap[item.brandId]
                                            : null;
                                        return _ProductTableRow(
                                          product: item,
                                          campaignOffer: activeOffers[item.id],
                                          categoryLabel: path.group != null
                                              ? '${path.group!.code} ${path.group!.nameAr}'
                                              : (cat != null
                                                  ? '${cat.code} ${cat.nameAr}'
                                                  : item.categoryId),
                                          categoryParentBreadcrumb:
                                              path.parentBreadcrumb,
                                          brandName: brand?.nameAr,
                                          baseUnitName:
                                              baseUom?.nameAr ?? 'وحدة',
                                          isAlt: idx.isOdd,
                                          isSelected:
                                              state.selectedProductId == item.id,
                                          onTap: () =>
                                              notifier.selectProduct(item.id),
                                          onDoubleTap: () =>
                                              workspace.openProductEditorTab(
                                            productId: item.id,
                                            titleOverride:
                                                'تعديل: ${item.nameAr}',
                                          ),
                                          onDuplicate: () =>
                                              workspace.openProductEditorTab(
                                            productId: item.id,
                                            isDuplicate: true,
                                            titleOverride:
                                                'استنساخ: ${item.nameAr}',
                                          ),
                                          onSendToPrint: () {
                                            final offer = activeOffers[item.id];
                                            ref
                                                .read(printQueueProvider.notifier)
                                                .addProduct(
                                                  item,
                                                  activeOffer: offer,
                                                  sourceTag: 'دليل الأصناف',
                                                );
                                            _toast.show(
                                              context,
                                              message:
                                                  'تمت الإضافة لقائمة الطباعة: ${item.nameAr}',
                                              tone: WatadToastTone.success,
                                              actionLabel: 'فتح الاستوديو',
                                              onAction: () =>
                                                  workspace.openPrintStudioTab(),
                                            );
                                          },
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              ),
            );

            if (useScrollLayout) {
              return SingleChildScrollView(
                padding: EdgeInsets.all(spacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    SizedBox(height: spacing.md),
                    kpiStrip,
                    SizedBox(height: spacing.md),
                    filterToolbar,
                    const SizedBox(height: 8),
                    quickPills,
                    SizedBox(height: spacing.md),
                    SizedBox(height: 360, child: tableBox),
                  ],
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.all(spacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  SizedBox(height: spacing.md),
                  kpiStrip,
                  SizedBox(height: spacing.md),
                  filterToolbar,
                  const SizedBox(height: 8),
                  quickPills,
                  SizedBox(height: spacing.md),
                  Expanded(child: tableBox),
                ],
              ),
            );
          },
        ),
        if (state.selectedProduct != null)
          Positioned.fill(
            child: ProductQuickPeekDrawer(
              product: state.selectedProduct!,
              categories: categories,
              units: units,
              warehouses: warehouses,
              onClose: () => notifier.selectProduct(null),
              onEditInTab: () {
                final prod = state.selectedProduct!;
                notifier.selectProduct(null);
                workspace.openProductEditorTab(
                  productId: prod.id,
                  titleOverride: 'تعديل: ${prod.nameAr}',
                );
              },
              onDuplicate: () {
                final prod = state.selectedProduct!;
                notifier.selectProduct(null);
                workspace.openProductEditorTab(
                  productId: prod.id,
                  isDuplicate: true,
                  titleOverride: 'استنساخ: ${prod.nameAr}',
                );
              },
            ),
          ),
      ],
    );
  }
}

class _SortableHeader extends StatelessWidget {
  const _SortableHeader({
    required this.label,
    required this.column,
    required this.activeColumn,
    required this.ascending,
    required this.onTap,
    this.isEnd = false,
  });

  final String label;
  final ProductsSortColumn column;
  final ProductsSortColumn? activeColumn;
  final bool ascending;
  final VoidCallback onTap;
  final bool isEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final isActive = activeColumn == column;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(3),
      child: Row(
        mainAxisAlignment:
            isEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: isActive ? colors.accent : colors.textSecondary,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  ),
            ),
          ),
          if (isActive) ...[
            const SizedBox(width: 3),
            Icon(
              ascending ? Icons.arrow_upward : Icons.arrow_downward,
              size: 12,
              color: colors.accent,
            ),
          ],
        ],
      ),
    );
  }
}

class _KpiFilterCard extends StatelessWidget {
  const _KpiFilterCard({
    required this.width,
    required this.label,
    required this.value,
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final String label;
  final String value;
  final WatadSemanticPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        width: width,
        padding: EdgeInsets.symmetric(
          horizontal: spacing.md,
          vertical: spacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: selected ? palette.tintBg : colors.surface,
          border: Border.all(
            color: selected ? palette.primary : colors.border,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 24,
              decoration: BoxDecoration(
                color: palette.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  Text(
                    value,
                    style: context.tabularStyle(
                      Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactFilterDropdown<T> extends StatelessWidget {
  const _CompactFilterDropdown({
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final String hint;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          hint: Text(hint, style: Theme.of(context).textTheme.labelSmall),
          items: items,
          onChanged: onChanged,
          dropdownColor: colors.panel,
          elevation: 0,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }
}

class _ProductTableRow extends StatefulWidget {
  const _ProductTableRow({
    required this.product,
    this.campaignOffer,
    required this.categoryLabel,
    this.categoryParentBreadcrumb = '',
    required this.brandName,
    required this.baseUnitName,
    required this.isAlt,
    required this.isSelected,
    required this.onTap,
    required this.onDoubleTap,
    required this.onDuplicate,
    required this.onSendToPrint,
  });

  final WatadProduct product;
  final ActiveProductOffer? campaignOffer;
  final String categoryLabel;
  final String categoryParentBreadcrumb;
  final String? brandName;
  final String baseUnitName;
  final bool isAlt;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final VoidCallback onDuplicate;
  final VoidCallback onSendToPrint;

  @override
  State<_ProductTableRow> createState() => _ProductTableRowState();
}

class _ProductTableRowState extends State<_ProductTableRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = widget.product;
    final offer = widget.campaignOffer;
    final base = p.baseUnit;
    final hasUnitPromo = p.isPromoActive(base);
    final isPromo = offer != null || hasUnitPromo;
    final effectivePrice =
        offer != null ? offer.promoPrice : p.effectiveSalePrice(base);
    final costRef = p.lastNetCost > 0 ? p.lastNetCost : p.averageCost;
    final margin = effectivePrice <= 0
        ? 0.0
        : ((effectivePrice - costRef * base.conversionFactor) /
                effectivePrice) *
            100.0;
    final isBelowCost = effectivePrice < costRef * base.conversionFactor - 0.001;
    final health = p.stockHealthStatus;
    final healthPal = health.colorKey.resolve(colors);

    final Color bg;
    if (widget.isSelected) {
      bg = colors.accentSubtle;
    } else if (isPromo) {
      final baseAlpha = isDark ? 26 : 18;
      bg = colors.emerald.primary
          .withAlpha(_hovered ? baseAlpha + 12 : baseAlpha);
    } else if (isBelowCost) {
      final baseAlpha = isDark ? 18 : 10;
      bg = colors.rose.primary.withAlpha(_hovered ? baseAlpha + 10 : baseAlpha);
    } else if (_hovered) {
      bg = colors.tableRowHover;
    } else {
      bg = widget.isAlt ? colors.tableRowAlt : colors.surface;
    }

    final BorderDirectional? startIndicator;
    if (isPromo) {
      startIndicator = BorderDirectional(
        start: BorderSide(color: colors.emerald.primary, width: 3),
      );
    } else if (isBelowCost) {
      startIndicator = BorderDirectional(
        start: BorderSide(color: colors.rose.primary, width: 3),
      );
    } else {
      startIndicator = null;
    }

    final supplierTooltip = p.suppliers.isEmpty
        ? 'غير محدد'
        : p.suppliers.map((s) => s.supplierName).join(' • ');

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        onDoubleTap: widget.onDoubleTap,
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            color: bg,
            border: startIndicator,
          ),
          padding: EdgeInsets.symmetric(horizontal: spacing.md),
          child: Row(
            children: [
              // 1. الكود الرقمي
              SizedBox(
                width: 96,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.panel,
                      border: Border.all(color: colors.border, width: 1),
                      borderRadius: BorderRadius.circular(4),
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
                ),
              ),
              const SizedBox(width: 10),
              // 2. الصنف والتصنيف
              Expanded(
                flex: 3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            p.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (offer != null) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message:
                                'عرض نشط: ${offer.campaignName} (${offer.campaignCode})',
                            child: _MiniTag('عرض مجلة', colors.emerald),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      widget.categoryLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (widget.categoryParentBreadcrumb.isNotEmpty ||
                        widget.brandName != null)
                      Text(
                        [
                          if (widget.categoryParentBreadcrumb.isNotEmpty)
                            widget.categoryParentBreadcrumb,
                          if (widget.brandName != null) widget.brandName!,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // 3. المورد
              Expanded(
                flex: 2,
                child: Tooltip(
                  message: supplierTooltip,
                  child: Row(
                    children: [
                      Icon(
                        Icons.local_shipping_outlined,
                        size: 13,
                        color: colors.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          p.primarySupplierName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      if (p.extraSuppliersCount > 0) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: colors.panel,
                            border: Border.all(
                              color: colors.borderStrong,
                              width: 1,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            '+${p.extraSuppliersCount}',
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: colors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // 4. الوحدات والباركود
              SizedBox(
                width: 165,
                child: Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    _MiniTag(
                      '${p.units.length} وحدة (${widget.baseUnitName})',
                      colors.blue,
                    ),
                    _MiniTag(
                      '${p.totalBarcodesCount} باركود',
                      p.totalBarcodesCount > 1 ? colors.indigo : colors.teal,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // 5. التكلفة (متوسط / آخر)
              SizedBox(
                width: 135,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      WatadProduct.formatNumber(p.averageCost),
                      style: context.tabularStyle(textTheme.bodySmall),
                    ),
                    Text(
                      'آخر: ${WatadProduct.formatNumber(p.lastNetCost)}',
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // 6. سعر البيع والهامش
              SizedBox(
                width: 155,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isPromo) ...[
                          _MiniTag('عرض', colors.emerald),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            '${WatadProduct.formatNumber(effectivePrice)} ج.م',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.tabularStyle(
                              textTheme.bodySmall?.copyWith(
                                color: isBelowCost
                                    ? colors.rose.primary
                                    : (isPromo
                                        ? colors.emerald.primary
                                        : colors.textPrimary),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (isPromo)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              WatadProduct.formatNumber(base.salePrice),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: colors.textMuted,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '(${margin.toStringAsFixed(1)}%)',
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: isBelowCost
                                    ? colors.rose.primary
                                    : colors.emerald.primary,
                              ),
                            ),
                          ),
                        ],
                      )
                    else if (isBelowCost)
                      _MiniTag('أقل من التكلفة', colors.rose)
                    else
                      Text(
                        'هامش ${margin.toStringAsFixed(1)}%',
                        style: context.tabularStyle(
                          textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: colors.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // 7. إجمالي الرصيد
              SizedBox(
                width: 105,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _MiniTag(
                      p.type == WatadProductType.service
                          ? 'خدمي'
                          : WatadProduct.formatNumber(
                              p.totalStock,
                              decimals: p.totalStock % 1 == 0 ? 0 : 2,
                            ),
                      healthPal,
                    ),
                    if (p.type != WatadProductType.service)
                      Text(
                        widget.baseUnitName,
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 9.5,
                          color: colors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // 8. إجراءات
              SizedBox(
                width: 112,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: widget.onSendToPrint,
                      tooltip: 'إرسال للطباعة',
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      constraints: const BoxConstraints.tightFor(
                        width: 30,
                        height: 30,
                      ),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.print_outlined,
                        size: 16,
                        color: colors.indigo.primary,
                      ),
                    ),
                    IconButton(
                      onPressed: widget.onDoubleTap,
                      tooltip: 'تعديل في تبويب',
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      constraints: const BoxConstraints.tightFor(
                        width: 30,
                        height: 30,
                      ),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: colors.textSecondary,
                      ),
                    ),
                    IconButton(
                      onPressed: widget.onDuplicate,
                      tooltip: 'استنساخ الصنف',
                      style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      constraints: const BoxConstraints.tightFor(
                        width: 30,
                        height: 30,
                      ),
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.copy_outlined,
                        size: 15,
                        color: colors.textMuted,
                      ),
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

class _MiniTag extends StatelessWidget {
  const _MiniTag(this.label, this.palette);

  final String label;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.tabularStyle(
          Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 10,
                color: palette.primary,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}
