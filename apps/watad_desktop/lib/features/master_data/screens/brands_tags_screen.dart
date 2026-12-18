import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../models/master_data_models.dart';
import '../providers/brands_tags_provider.dart';

enum _BrandsTagsTab {
  brands('العلامات التجارية'),
  tags('الوسوم الذكية (Tags)');

  const _BrandsTagsTab(this.labelAr);
  final String labelAr;
}

/// Screen 4: Brands & Smart Tags (`العلامات التجارية والوسوم`) with segmented
/// switcher and inline Quick-Add bar (`Enter` to add immediately).
class BrandsTagsScreen extends ConsumerStatefulWidget {
  const BrandsTagsScreen({super.key});

  @override
  ConsumerState<BrandsTagsScreen> createState() => _BrandsTagsScreenState();
}

class _BrandsTagsScreenState extends ConsumerState<BrandsTagsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _quickCodeCtrl = TextEditingController();
  final TextEditingController _quickNameCtrl = TextEditingController();
  final TextEditingController _quickNoteCtrl = TextEditingController();

  _BrandsTagsTab _tab = _BrandsTagsTab.brands;
  MasterSemanticColor _quickTagColor = MasterSemanticColor.emerald;
  String _query = '';
  String? _error;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _quickCodeCtrl.dispose();
    _quickNameCtrl.dispose();
    _quickNoteCtrl.dispose();
    super.dispose();
  }

  void _submitQuickAdd() {
    final notifier = ref.read(brandsTagsProvider.notifier);
    String? err;
    if (_tab == _BrandsTagsTab.brands) {
      err = notifier.addOrUpdateBrand(
        WatadBrand(
          id: '',
          code: _quickCodeCtrl.text,
          nameAr: _quickNameCtrl.text,
          countryOrNote: _quickNoteCtrl.text.trim(),
        ),
        isNew: true,
      );
    } else {
      err = notifier.addOrUpdateTag(
        WatadTag(
          id: '',
          name: _quickNameCtrl.text,
          semanticColorKey: _quickTagColor,
          description: _quickNoteCtrl.text.trim(),
        ),
        isNew: true,
      );
    }

    if (err != null) {
      setState(() => _error = err);
      return;
    }

    setState(() {
      _error = null;
      _quickCodeCtrl.clear();
      _quickNameCtrl.clear();
      _quickNoteCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(brandsTagsProvider);
    final notifier = ref.read(brandsTagsProvider.notifier);
    final q = _query.trim().toLowerCase();

    final filteredBrands = state.brands.where((b) {
      if (q.isEmpty) return true;
      return b.code.toLowerCase().contains(q) ||
          b.nameAr.toLowerCase().contains(q) ||
          b.nameEn.toLowerCase().contains(q);
    }).toList(growable: false);

    final filteredTags = state.tags.where((t) {
      if (q.isEmpty) return true;
      return t.name.toLowerCase().contains(q) ||
          t.description.toLowerCase().contains(q);
    }).toList(growable: false);

    return Padding(
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('العلامات التجارية والوسوم', style: textTheme.titleLarge),
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: colors.panel,
                      border: Border.all(color: colors.border, width: 1),
                      borderRadius: BorderRadius.circular(spacing.borderRadius),
                    ),
                    child: Wrap(
                      spacing: 2,
                      runSpacing: 2,
                      children: [
                        for (final t in _BrandsTagsTab.values)
                          InkWell(
                            onTap: () => setState(() {
                              _tab = t;
                              _error = null;
                            }),
                            borderRadius: BorderRadius.circular(
                              spacing.borderRadius - 1,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _tab == t
                                    ? colors.accent
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(
                                  spacing.borderRadius - 1,
                                ),
                              ),
                              child: Text(
                                t.labelAr,
                                style: textTheme.labelSmall?.copyWith(
                                  color: _tab == t
                                      ? colors.onAccent
                                      : colors.textSecondary,
                                  fontWeight: _tab == t
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(
                width: 240,
                height: spacing.controlHeight,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  style: textTheme.bodySmall,
                  decoration: const InputDecoration(
                    hintText: 'تصفية...',
                    prefixIcon: Icon(Icons.search, size: 16),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          // Inline Quick-Add Bar
          Container(
            padding: EdgeInsets.all(spacing.md),
            decoration: BoxDecoration(
              color: colors.panel,
              border: Border.all(color: colors.borderStrong, width: 1),
              borderRadius: BorderRadius.circular(spacing.borderRadius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.rose.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Wrap(
                  spacing: 14,
                  runSpacing: 16,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    if (_tab == _BrandsTagsTab.brands)
                      SizedBox(
                        width: 120,
                        child: WatadTextField(
                          controller: _quickCodeCtrl,
                          label: 'الكود (اختياري)',
                          hintText: 'BRD-08',
                          onSubmitted: (_) => _submitQuickAdd(),
                        ),
                      ),
                    SizedBox(
                      width: 210,
                      child: WatadTextField(
                        controller: _quickNameCtrl,
                        label: _tab == _BrandsTagsTab.brands
                            ? 'اسم العلامة التجارية'
                            : 'اسم الوسم (Tag)',
                        hintText: _tab == _BrandsTagsTab.brands
                            ? 'مثال: المراعي'
                            : 'مثال: عرض خاص',
                        isRequired: true,
                        onSubmitted: (_) => _submitQuickAdd(),
                      ),
                    ),
                    SizedBox(
                      width: 210,
                      child: WatadTextField(
                        controller: _quickNoteCtrl,
                        label: _tab == _BrandsTagsTab.brands
                            ? 'بلد المنشأ / الشركة'
                            : 'وصف مختصر',
                        hintText: _tab == _BrandsTagsTab.brands
                            ? 'مصر'
                            : 'وصف الاستخدام...',
                        onSubmitted: (_) => _submitQuickAdd(),
                      ),
                    ),
                    if (_tab == _BrandsTagsTab.tags)
                      WatadLabeledField(
                        label: 'اللون',
                        child: SizedBox(
                          height: spacing.controlHeight + 4,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final c in MasterSemanticColor.values)
                                Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: InkWell(
                                    onTap: () =>
                                        setState(() => _quickTagColor = c),
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: c.resolve(colors).primary,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: _quickTagColor == c
                                              ? colors.textPrimary
                                              : Colors.transparent,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    SizedBox(
                      height: spacing.controlHeight + 4,
                      child: FilledButton.icon(
                        onPressed: _submitQuickAdd,
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(
                          _tab == _BrandsTagsTab.brands
                              ? 'إضافة علامة'
                              : 'إضافة وسم',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: spacing.md),
          // List / Table
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: _tab == _BrandsTagsTab.brands
                  ? ListView.separated(
                      itemCount: filteredBrands.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.border,
                      ),
                      itemBuilder: (context, idx) {
                        final b = filteredBrands[idx];
                        final statusPal =
                            b.isActive ? colors.emerald : colors.rose;
                        return Container(
                          height: spacing.rowHeight,
                          color: idx.isOdd ? colors.tableRowAlt : colors.surface,
                          padding: EdgeInsets.symmetric(horizontal: spacing.md),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: Text(
                                  b.code,
                                  style: context.tabularStyle(
                                    textTheme.bodySmall?.copyWith(
                                      color: colors.accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  b.nameAr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  b.countryOrNote,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  '${b.mockProductCount} صنف',
                                  textAlign: TextAlign.end,
                                  style: context.tabularStyle(textTheme.labelSmall),
                                ),
                              ),
                              const SizedBox(width: 12),
                              InkWell(
                                onTap: () => notifier.toggleBrandActive(b.id),
                                borderRadius: BorderRadius.circular(4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusPal.tintBg,
                                    border: Border.all(
                                      color: statusPal.tintBorder,
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    b.isActive ? 'نشط' : 'موقوف',
                                    style: textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      color: statusPal.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  : ListView.separated(
                      itemCount: filteredTags.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.border,
                      ),
                      itemBuilder: (context, idx) {
                        final t = filteredTags[idx];
                        final pal = t.semanticColorKey.resolve(colors);
                        final statusPal =
                            t.isActive ? colors.emerald : colors.rose;
                        return Container(
                          height: spacing.rowHeight,
                          color: idx.isOdd ? colors.tableRowAlt : colors.surface,
                          padding: EdgeInsets.symmetric(horizontal: spacing.md),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Container(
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
                                      t.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: pal.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: Text(
                                  t.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  '${t.mockProductCount} صنف',
                                  textAlign: TextAlign.end,
                                  style: context.tabularStyle(textTheme.labelSmall),
                                ),
                              ),
                              const SizedBox(width: 12),
                              InkWell(
                                onTap: () => notifier.toggleTagActive(t.id),
                                borderRadius: BorderRadius.circular(4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusPal.tintBg,
                                    border: Border.all(
                                      color: statusPal.tintBorder,
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    t.isActive ? 'نشط' : 'موقوف',
                                    style: textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      color: statusPal.primary,
                                      fontWeight: FontWeight.w700,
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
          ),
        ],
      ),
    );
  }
}
