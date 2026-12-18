import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../master_data/models/master_data_models.dart';
import '../../../master_data/presentation/widgets/watad_merchandise_picker.dart';
import '../../../master_data/providers/brands_tags_provider.dart';
import '../../../master_data/providers/categories_provider.dart';
import '../../models/product_models.dart';
import '../../providers/products_provider.dart';
import '../product_editor_draft.dart';
import '../widgets/product_image_card.dart';

/// Tab 1: الأساسيات والهوية والصورة
class TabBasics extends ConsumerStatefulWidget {
  const TabBasics({
    super.key,
    required this.controller,
  });

  final ProductEditorController controller;

  @override
  ConsumerState<TabBasics> createState() => _TabBasicsState();
}

class _TabBasicsState extends ConsumerState<TabBasics> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameArCtrl;
  late final TextEditingController _receiptNameCtrl;
  late final TextEditingController _nameEnCtrl;
  late final TextEditingController _internalNotesCtrl;
  late final TextEditingController _cashierNotesCtrl;

  @override
  void initState() {
    super.initState();
    final d = widget.controller.draft;
    _codeCtrl = TextEditingController(text: d.itemCode);
    _nameArCtrl = TextEditingController(text: d.nameAr);
    _receiptNameCtrl = TextEditingController(text: d.receiptShortName);
    _nameEnCtrl = TextEditingController(text: d.nameEn);
    _internalNotesCtrl = TextEditingController(text: d.internalNotes);
    _cashierNotesCtrl = TextEditingController(text: d.cashierNotes);
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameArCtrl.dispose();
    _receiptNameCtrl.dispose();
    _nameEnCtrl.dispose();
    _internalNotesCtrl.dispose();
    _cashierNotesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final categories = ref.watch(categoriesProvider);
    widget.controller.updateCategories(categories);
    final brandsState = ref.watch(brandsTagsProvider);
    final productsState = ref.watch(productsProvider);
    final productsNotifier = ref.read(productsProvider.notifier);

    final draft = widget.controller.draft;
    if (_codeCtrl.text != draft.itemCode) {
      _codeCtrl.text = draft.itemCode;
    }
    final currentCat = categories.cast<WatadCategoryNode?>().firstWhere(
          (c) => c?.id == draft.categoryId,
          orElse: () => null,
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'الهوية والترقيم الرقمي'),
          const SizedBox(height: 16),
          Wrap(
            spacing: 14,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 210,
                child: WatadTextField(
                  controller: _codeCtrl,
                  label: 'الكود الرقمي للصنف',
                  hintText: '10001',
                  isRequired: true,
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: widget.controller.setItemCode,
                ),
              ),
              SizedBox(
                height: spacing.controlHeight + 4,
                child: OutlinedButton.icon(
                  onPressed: () {
                    widget.controller.regenerateItemCode(
                      categoryCode: currentCat?.code,
                    );
                    _codeCtrl.text = widget.controller.draft.itemCode;
                  },
                  icon: const Icon(Icons.autorenew_outlined, size: 15),
                  label: const Text('توليد كود'),
                ),
              ),
              SizedBox(
                height: spacing.controlHeight + 4,
                child: OutlinedButton(
                  onPressed: () {
                    final nextMode = productsState.codeMode ==
                            ItemCodeGenerationMode.pureSequential
                        ? ItemCodeGenerationMode.groupPrefixed
                        : ItemCodeGenerationMode.pureSequential;
                    productsNotifier.setCodeMode(nextMode);
                  },
                  child: Text(
                    productsState.codeMode ==
                            ItemCodeGenerationMode.pureSequential
                        ? 'النمط: تسلسلي صافي'
                        : 'النمط: مسبوق بالمجموعة',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          WatadLabeledField(
            label: 'نوع الصنف',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in WatadProductType.values)
                  InkWell(
                    onTap: () => widget.controller.setProductType(t),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: draft.type == t
                            ? t.colorKey.resolve(colors).tintBg
                            : colors.surface,
                        border: Border.all(
                          color: draft.type == t
                              ? t.colorKey.resolve(colors).primary
                              : colors.border,
                          width: draft.type == t ? 1.5 : 1,
                        ),
                        borderRadius:
                            BorderRadius.circular(spacing.borderRadius),
                      ),
                      child: Text(
                        t.labelAr,
                        style: textTheme.labelSmall?.copyWith(
                          color: draft.type == t
                              ? t.colorKey.resolve(colors).primary
                              : colors.textSecondary,
                          fontWeight: draft.type == t
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          WatadTextField(
            controller: _nameArCtrl,
            label: 'الاسم الكامل (عربي)',
            hintText: 'مثال: شيبسي عائلي 100 جم',
            isRequired: true,
            onChanged: (v) {
              widget.controller.setNameAr(v);
              if (_receiptNameCtrl.text !=
                  widget.controller.draft.receiptShortName) {
                _receiptNameCtrl.text =
                    widget.controller.draft.receiptShortName;
              }
            },
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: WatadTextField(
                  controller: _receiptNameCtrl,
                  label: 'اسم مختصر للريسيت (${draft.receiptShortName.length} / 32)',
                  hintText: 'يطبع على فاتورة الكاشير',
                  onChanged: widget.controller.setReceiptShortName,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: WatadTextField(
                  controller: _nameEnCtrl,
                  label: 'الاسم بالإنجليزية (اختياري)',
                  hintText: 'Chipsy Family 100g',
                  onChanged: widget.controller.setNameEn,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const WatadFormSection(title: 'التصنيف والماركة والوسوم'),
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
          WatadDropdownField<String?>(
            label: 'العلامة التجارية (الماركة)',
            value: brandsState.brands.any((b) => b.id == draft.brandId)
                ? draft.brandId
                : null,
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('بدون علامة تجارية'),
              ),
              for (final b in brandsState.brands)
                DropdownMenuItem<String?>(
                  value: b.id,
                  child: Text(b.nameAr),
                ),
            ],
            onChanged: widget.controller.setBrand,
          ),
          const SizedBox(height: 16),
          WatadLabeledField(
            label: 'الوسوم الذكية (Tags)',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in brandsState.tags) ...[
                  Builder(
                    builder: (context) {
                      final selected = draft.tagIds.contains(tag.id);
                      final pal = tag.semanticColorKey.resolve(colors);
                      return InkWell(
                        onTap: () => widget.controller.toggleTag(tag.id),
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? pal.tintBg : colors.surface,
                            border: Border.all(
                              color: selected ? pal.primary : colors.border,
                              width: selected ? 1.5 : 1,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            tag.name,
                            style: textTheme.labelSmall?.copyWith(
                              color:
                                  selected ? pal.primary : colors.textSecondary,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const WatadFormSection(title: 'صورة الصنف والملاحظات'),
          const SizedBox(height: 16),
          ProductImageCard(
            imagePath: draft.imagePath,
            onChanged: widget.controller.setImagePath,
          ),
          const SizedBox(height: 16),
          WatadTextField(
            controller: _internalNotesCtrl,
            label: 'ملاحظات إدارية ومخزنية',
            hintText: 'ملاحظات داخلية للإدارة والمخازن...',
            maxLines: 3,
            onChanged: widget.controller.setInternalNotes,
          ),
          const SizedBox(height: 16),
          WatadTextField(
            controller: _cashierNotesCtrl,
            label: 'ملاحظة تظهر للكاشير عند البيع',
            hintText: 'مثال: تأكد من مسح باركود النكهة الفعلية...',
            onChanged: widget.controller.setCashierNotes,
          ),
        ],
      ),
    );
  }
}
