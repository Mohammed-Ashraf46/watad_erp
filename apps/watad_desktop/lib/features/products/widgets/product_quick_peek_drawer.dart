import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../printing/providers/print_providers.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../reports/providers/item_movement_report_provider.dart';
import '../../workspace/navigation_registry.dart';
import '../models/product_models.dart';

/// Slide-over detail drawer (`440px` width) for inspecting a [WatadProduct]'s
/// 4 costs, multi-flavor unit barcodes, warehouse stock breakdown, and POS controls.
class ProductQuickPeekDrawer extends ConsumerStatefulWidget {
  const ProductQuickPeekDrawer({
    super.key,
    required this.product,
    required this.categories,
    required this.units,
    required this.warehouses,
    required this.onClose,
    required this.onEditInTab,
    required this.onDuplicate,
  });

  final WatadProduct product;
  final List<WatadCategoryNode> categories;
  final List<WatadUnit> units;
  final List<WatadWarehouse> warehouses;
  final VoidCallback onClose;
  final VoidCallback onEditInTab;
  final VoidCallback onDuplicate;

  @override
  ConsumerState<ProductQuickPeekDrawer> createState() =>
      _ProductQuickPeekDrawerState();
}

class _ProductQuickPeekDrawerState extends ConsumerState<ProductQuickPeekDrawer> {
  final FocusNode _focusNode = FocusNode();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _toast.dismiss();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final p = widget.product;
    final resolver = MerchandiseHierarchyResolver(widget.categories);
    final resolvedPath = resolver.resolvePath(p.categoryId);
    final activeOffer = ref.watch(
      activeProductOffersProvider.select((m) => m[p.id]),
    );
    final cat = resolver.byId(p.categoryId);
    final unitMap = {for (final u in widget.units) u.id: u};
    final whMap = {for (final w in widget.warehouses) w.id: w};
    final typePalette = p.type.colorKey.resolve(colors);
    final sectorPalette =
        (cat?.sectorNature.colorKey ?? MasterSemanticColor.blue)
            .resolve(colors);

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onClose();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(440.0, constraints.maxWidth * 0.94);

          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: widget.onClose,
                  child: Container(color: colors.scrim),
                ),
              ),
              PositionedDirectional(
                top: 0,
                bottom: 0,
                end: 0,
                width: width,
                child: Material(
                  color: colors.panel,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.panel,
                      border: BorderDirectional(
                        start: BorderSide(color: colors.borderStrong, width: 1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            border: Border(
                              bottom: BorderSide(color: colors.border, width: 1),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: typePalette.tintBg,
                                  border: Border.all(
                                    color: typePalette.tintBorder,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    spacing.borderRadius,
                                  ),
                                ),
                                child: Icon(
                                  Icons.inventory_2_outlined,
                                  size: 20,
                                  color: typePalette.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.nameAr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        _ChipPill(
                                          label: p.itemCode,
                                          palette: colors.blue,
                                          tabular: true,
                                        ),
                                        _ChipPill(
                                          label: p.type.labelAr,
                                          palette: typePalette,
                                        ),
                                        if (cat != null)
                                          _ChipPill(
                                            label: cat.sectorNature.labelAr,
                                            palette: sectorPalette,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 4,
                                      runSpacing: 4,
                                      children: [
                                        if (resolvedPath.sector != null)
                                          _ChipPill(
                                            label:
                                                'القطاع: ${resolvedPath.sector!.nameAr}',
                                            palette: colors.indigo,
                                          ),
                                        if (resolvedPath.department != null)
                                          _ChipPill(
                                            label:
                                                'القسم: ${resolvedPath.department!.nameAr}',
                                            palette: colors.teal,
                                          ),
                                        if (resolvedPath.group != null)
                                          _ChipPill(
                                            label:
                                                'المجموعة: ${resolvedPath.group!.nameAr}',
                                            palette: colors.emerald,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.local_shipping_outlined,
                                          size: 13,
                                          color: colors.textMuted,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            p.extraSuppliersCount > 0
                                                ? '${p.primarySupplierName} (+${p.extraSuppliersCount})'
                                                : p.primarySupplierName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: colors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              WatadAuditHistoryButton(
                                module: AuditModule.products,
                                entityType: 'product',
                                entityId: p.id,
                                entityCode: p.itemCode,
                                entityTitle: p.nameAr,
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                onPressed: widget.onClose,
                                tooltip: 'إغلاق (Esc)',
                                icon: const Icon(Icons.close, size: 18),
                              ),
                            ],
                          ),
                        ),
                        // Body
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (activeOffer != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    margin: const EdgeInsets.only(bottom: 12),
                                    decoration: BoxDecoration(
                                      color: colors.emerald.tintBg,
                                      borderRadius: BorderRadius.circular(
                                        spacing.borderRadius,
                                      ),
                                      border: Border.all(
                                        color: colors.emerald.tintBorder,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.local_offer_outlined,
                                              size: 15,
                                              color: colors.emerald.primary,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'عرض نشط: ${activeOffer.campaignName} (${activeOffer.campaignCode})',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.labelMedium
                                                    ?.copyWith(
                                                  color: colors.emerald.primary,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Text(
                                              'سعر العرض: ${WatadProduct.formatNumber(activeOffer.promoPrice)} ج.م',
                                              style: context.tabularStyle(
                                                textTheme.bodySmall?.copyWith(
                                                  color: colors.emerald.primary,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              WatadProduct.formatNumber(
                                                activeOffer.regularPrice,
                                              ),
                                              style: context.tabularStyle(
                                                textTheme.labelSmall?.copyWith(
                                                  color: colors.textMuted,
                                                  decoration: TextDecoration
                                                      .lineThrough,
                                                ),
                                              ),
                                            ),
                                            const Spacer(),
                                            Text(
                                              '-${activeOffer.discountPercent.toStringAsFixed(1)}%',
                                              style: context.tabularStyle(
                                                textTheme.labelSmall?.copyWith(
                                                  color: colors.emerald.primary,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (activeOffer.minQty > 0 ||
                                            activeOffer.maxQty > 0) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            [
                                              if (activeOffer.minQty > 0)
                                                'الحد الأدنى للعرض: ${WatadProduct.formatNumber(activeOffer.minQty, decimals: 0)}',
                                              if (activeOffer.maxQty > 0)
                                                'الحد الأقصى للعرض: ${WatadProduct.formatNumber(activeOffer.maxQty, decimals: 0)}',
                                            ].join('  •  '),
                                            style: context.tabularStyle(
                                              textTheme.labelSmall?.copyWith(
                                                color: colors.textSecondary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                                Text(
                                  'مؤشرات التكلفة (للوحدة الأساسية)',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                // 4 Costs 2x2 Grid
                                Row(
                                  children: [
                                    Expanded(
                                      child: _CostBox(
                                        label: 'متوسط التكلفة',
                                        value: p.averageCost,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _CostBox(
                                        label: 'آخر تكلفة صافية',
                                        value: p.lastNetCost,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _CostBox(
                                        label: 'آخر طلبية',
                                        value: p.lastOrderCost,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _CostBox(
                                        label: 'التكلفة القياسية',
                                        value: p.standardCost,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  'الوحدات والباركودات (${p.totalBarcodesCount})',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                for (final unitCfg in p.units) ...[
                                  _UnitBarcodesCard(
                                    product: p,
                                    unitConfig: unitCfg,
                                    unitName:
                                        unitMap[unitCfg.unitId]?.nameAr ??
                                            unitCfg.unitId,
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                const SizedBox(height: 10),
                                Text(
                                  'توزيع الأرصدة بالمخازن',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (p.warehouseStocks.isEmpty)
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      border: Border.all(
                                        color: colors.border,
                                        width: 1,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        spacing.borderRadius,
                                      ),
                                    ),
                                    child: Text(
                                      'لا توجد أرصدة مخزنية مسجلة لهذا الصنف.',
                                      style: textTheme.labelSmall,
                                    ),
                                  )
                                else
                                  Container(
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      border: Border.all(
                                        color: colors.border,
                                        width: 1,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        spacing.borderRadius,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        for (var i = 0;
                                            i < p.warehouseStocks.length;
                                            i++) ...[
                                          _WarehouseStockRow(
                                            stock: p.warehouseStocks[i],
                                            warehouseName: whMap[p
                                                        .warehouseStocks[i]
                                                        .warehouseId]
                                                    ?.name ??
                                                p.warehouseStocks[i].warehouseId,
                                          ),
                                          if (i < p.warehouseStocks.length - 1)
                                            Divider(
                                              height: 1,
                                              thickness: 1,
                                              color: colors.border,
                                            ),
                                        ],
                                      ],
                                    ),
                                  ),
                                if (p.internalNotes.isNotEmpty ||
                                    p.cashierNotes.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  Text(
                                    'ملاحظات',
                                    style: textTheme.labelMedium?.copyWith(
                                      color: colors.textSecondary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      border: Border.all(
                                        color: colors.border,
                                        width: 1,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        spacing.borderRadius,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (p.internalNotes.isNotEmpty)
                                          Text(
                                            'داخلي: ${p.internalNotes}',
                                            style: textTheme.labelSmall,
                                          ),
                                        if (p.cashierNotes.isNotEmpty)
                                          Text(
                                            'كاشير: ${p.cashierNotes}',
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: colors.amber.primary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                Text(
                                  'ضوابط الكاشير',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colors.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _ChipPill(
                                      label: p.posControls.allowManualDiscount
                                          ? 'يسمح بالخصم اليدوي'
                                          : 'يمنع الخصم اليدوي',
                                      palette: p.posControls.allowManualDiscount
                                          ? colors.emerald
                                          : colors.amber,
                                    ),
                                    _ChipPill(
                                      label: p.posControls.allowBelowCost
                                          ? 'يسمح بالبيع أقل من التكلفة'
                                          : 'يمنع البيع أقل من التكلفة',
                                      palette: p.posControls.allowBelowCost
                                          ? colors.rose
                                          : colors.blue,
                                    ),
                                    if (p.trackExpiry)
                                      _ChipPill(
                                        label:
                                            'تتبع صلاحية (${p.expiryAlertDays} يوم)',
                                        palette: colors.teal,
                                        tabular: true,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Sticky Footer
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            border: Border(
                              top: BorderSide(color: colors.border, width: 1),
                            ),
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () {
                                  ref
                                      .read(selectedItemMovementProductIdProvider
                                          .notifier)
                                      .select(p.id);
                                  ref
                                      .read(itemMovementReportProvider.notifier)
                                      .setProductId(p.id);
                                  widget.onClose();
                                  ref
                                      .read(workspaceProvider.notifier)
                                      .openNavScreen(
                                        WatadNavigationRegistry
                                            .itemMovementReportItem,
                                      );
                                },
                                icon: const Icon(
                                  Icons.timeline_outlined,
                                  size: 15,
                                ),
                                label: const Text('حركة الصنف'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  ref
                                      .read(printQueueProvider.notifier)
                                      .addProduct(
                                        p,
                                        activeOffer: activeOffer,
                                        sourceTag: 'كارت الصنف',
                                      );
                                  _toast.show(
                                    context,
                                    message: 'تمت الإضافة لقائمة الطباعة',
                                    tone: WatadToastTone.success,
                                    actionLabel: 'فتح الاستوديو',
                                    onAction: () {
                                      widget.onClose();
                                      ref
                                          .read(workspaceProvider.notifier)
                                          .openPrintStudioTab();
                                    },
                                  );
                                },
                                icon: const Icon(Icons.print_outlined, size: 15),
                                label: const Text('إرسال للطباعة'),
                              ),
                              OutlinedButton.icon(
                                onPressed: widget.onDuplicate,
                                icon: const Icon(Icons.copy_outlined, size: 15),
                                label: const Text('استنساخ'),
                              ),
                              FilledButton.icon(
                                onPressed: widget.onEditInTab,
                                icon: const Icon(Icons.edit_outlined, size: 15),
                                label: const Text('تعديل في تبويب كامل'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CostBox extends StatelessWidget {
  const _CostBox({
    required this.label,
    required this.value,
  });

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 2),
          Text(
            '${WatadProduct.formatNumber(value)} ج.م',
            style: context.tabularStyle(
              textTheme.bodySmall?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnitBarcodesCard extends StatelessWidget {
  const _UnitBarcodesCard({
    required this.product,
    required this.unitConfig,
    required this.unitName,
  });

  final WatadProduct product;
  final ProductUnitConfig unitConfig;
  final String unitName;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final price = product.effectiveSalePrice(unitConfig);
    final margin = product.profitMarginPercent(unitConfig);
    final isPromo = product.isPromoActive(unitConfig);
    final belowCost = product.isBelowCost(unitConfig) && !isPromo;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                unitConfig.isBaseUnit
                    ? '$unitName (أساسية)'
                    : '$unitName × ${unitConfig.conversionFactor.toStringAsFixed(0)}',
                style: context.tabularStyle(
                  textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const Spacer(),
              Text(
                '${price.toStringAsFixed(2)} ج.م',
                style: context.tabularStyle(
                  textTheme.bodySmall?.copyWith(
                    color: belowCost
                        ? colors.rose.primary
                        : (isPromo ? colors.emerald.primary : colors.textPrimary),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _ChipPill(
                label: '${margin.toStringAsFixed(1)}%',
                palette: belowCost ? colors.rose : colors.teal,
                tabular: true,
              ),
            ],
          ),
          if (unitConfig.barcodes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final b in unitConfig.barcodes)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colors.panel,
                      border: Border.all(color: colors.borderStrong, width: 1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      b.variantLabel != null && b.variantLabel!.isNotEmpty
                          ? '${b.barcode} • ${b.variantLabel}'
                          : b.barcode,
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _WarehouseStockRow extends StatelessWidget {
  const _WarehouseStockRow({
    required this.stock,
    required this.warehouseName,
  });

  final ProductWarehouseStock stock;
  final String warehouseName;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final isCritical =
        stock.criticalStock > 0 && stock.currentQty <= stock.criticalStock;
    final isLow = !isCritical &&
        stock.minStock > 0 &&
        stock.currentQty <= stock.minStock;
    final pal = isCritical
        ? colors.rose
        : (isLow ? colors.amber : colors.emerald);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  warehouseName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (stock.shelfLocation != null &&
                    stock.shelfLocation!.isNotEmpty)
                  Text(
                    stock.shelfLocation!,
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: colors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          _ChipPill(
            label: stock.currentQty % 1 == 0
                ? stock.currentQty.toStringAsFixed(0)
                : stock.currentQty.toStringAsFixed(2),
            palette: pal,
            tabular: true,
          ),
        ],
      ),
    );
  }
}

class _ChipPill extends StatelessWidget {
  const _ChipPill({
    required this.label,
    required this.palette,
    this.tabular = false,
  });

  final String label;
  final WatadSemanticPalette palette;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: 10,
          color: palette.primary,
          fontWeight: FontWeight.w700,
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: tabular ? context.tabularStyle(style) : style,
      ),
    );
  }
}
