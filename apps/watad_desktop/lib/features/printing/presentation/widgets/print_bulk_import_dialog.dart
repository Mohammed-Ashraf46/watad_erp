import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../../master_data/providers/categories_provider.dart';
import '../../../master_data/utils/merchandise_hierarchy_resolver.dart';
import '../../../products/models/product_models.dart';
import '../../../products/providers/products_provider.dart';
import '../../../promotions/models/promotion_models.dart';
import '../../../promotions/providers/promotions_provider.dart';

/// Result returned when bulk-importing a category/group into Print Studio.
@immutable
class PrintBulkImportResult {
  const PrintBulkImportResult({
    required this.products,
    required this.copies,
  });

  final List<WatadProduct> products;
  final int copies;
}

/// Modal dialog (`F4`) allowing rapid batch import into the Print Queue by
/// 3-level Merchandise Hierarchy (`القطاع ← القسم ← المجموعة`) plus optional
/// active-offers filter and default copies count.
class PrintBulkImportDialog extends ConsumerStatefulWidget {
  const PrintBulkImportDialog({super.key});

  static Future<PrintBulkImportResult?> show(BuildContext context) {
    return showDialog<PrintBulkImportResult>(
      context: context,
      builder: (_) => const PrintBulkImportDialog(),
    );
  }

  @override
  ConsumerState<PrintBulkImportDialog> createState() =>
      _PrintBulkImportDialogState();
}

class _PrintBulkImportDialogState extends ConsumerState<PrintBulkImportDialog> {
  MerchandiseFilterSelection _filter = const MerchandiseFilterSelection();
  bool _onlyActiveOffers = false;
  final TextEditingController _copiesCtrl = TextEditingController(text: '1');

  @override
  void dispose() {
    _copiesCtrl.dispose();
    super.dispose();
  }

  List<WatadProduct> _matchingProducts(
    List<WatadProduct> allProducts,
    MerchandiseHierarchyResolver resolver,
    Map<String, ActiveProductOffer> activeOffers,
  ) {
    return allProducts.where((p) {
      if (!p.isActive) return false;
      if (!_filter.isEmpty &&
          !resolver.matchesFilter(
            productCategoryId: p.categoryId,
            sectorId: _filter.sectorId,
            departmentId: _filter.departmentId,
            groupId: _filter.groupId,
          )) {
        return false;
      }
      if (_onlyActiveOffers) {
        final hasCampaign = activeOffers.containsKey(p.id);
        final hasUnitPromo = p.units.any((u) => p.isPromoActive(u));
        if (!hasCampaign && !hasUnitPromo) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final allProducts = ref.watch(productsProvider).products;
    final resolver = ref.watch(merchandiseHierarchyProvider);
    final activeOffers = ref.watch(activeProductOffersProvider);
    final matches = _matchingProducts(allProducts, resolver, activeOffers);
    final copies = math.max(1, int.tryParse(_copiesCtrl.text.trim()) ?? 1);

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
            side: BorderSide(color: colors.borderStrong),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740, maxHeight: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 50,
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
                      Icon(
                        Icons.library_add_outlined,
                        size: 18,
                        color: colors.indigo.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'استيراد قسم أو مجموعة كاملة لقائمة الطباعة (F4)',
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

                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.canvas,
                    border: Border(bottom: BorderSide(color: colors.border)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      WatadMerchandiseFilterBar(
                        selection: _filter,
                        compact: true,
                        onChanged: (sel) => setState(() => _filter = sel),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 260,
                            child: WatadToggleRow(
                              label: 'الأصناف التي عليها عروض فقط',
                              useSwitch: true,
                              value: _onlyActiveOffers,
                              onChanged: (v) =>
                                  setState(() => _onlyActiveOffers = v),
                            ),
                          ),
                          SizedBox(
                            width: 150,
                            child: WatadTextField(
                              label: 'عدد النسخ لكل صنف',
                              controller: _copiesCtrl,
                              hintText: '1',
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              textStyle:
                                  context.tabularStyle(textTheme.bodySmall),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: colors.emerald.tintBg,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: colors.emerald.tintBorder,
                              ),
                            ),
                            child: Text(
                              'المطابق: ${matches.length} صنف (${matches.length * copies} نسخة)',
                              style: context.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  color: colors.emerald.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: matches.isEmpty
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            itemCount: matches.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: colors.border),
                            itemBuilder: (_, idx) {
                              final p = matches[idx];
                              final offer = activeOffers[p.id];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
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
                                    if (offer != null) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.emerald.tintBg,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          border: Border.all(
                                            color: colors.emerald.tintBorder,
                                          ),
                                        ),
                                        child: Text(
                                          'عرض ${WatadProduct.formatNumber(offer.promoPrice)} ج.م',
                                          style: context.tabularStyle(
                                            textTheme.labelSmall?.copyWith(
                                              fontSize: 10,
                                              color: colors.emerald.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Text(
                                      '${WatadProduct.formatNumber(p.baseUnit.salePrice)} ج.م',
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: colors.textSecondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                ),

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
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('إلغاء'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: matches.isEmpty
                            ? null
                            : () => Navigator.of(context).pop(
                                  PrintBulkImportResult(
                                    products: matches,
                                    copies: copies,
                                  ),
                                ),
                        icon: const Icon(Icons.download_done_rounded, size: 16),
                        label: Text(
                          'إضافة (${matches.length} صنف × $copies نسخة)',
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
