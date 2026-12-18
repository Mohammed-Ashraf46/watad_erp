import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/master_data_models.dart';

@immutable
class BrandsTagsState {
  const BrandsTagsState({
    required this.brands,
    required this.tags,
  });

  final List<WatadBrand> brands;
  final List<WatadTag> tags;

  BrandsTagsState copyWith({
    List<WatadBrand>? brands,
    List<WatadTag>? tags,
  }) {
    return BrandsTagsState(
      brands: brands ?? this.brands,
      tags: tags ?? this.tags,
    );
  }
}

class BrandsTagsNotifier extends Notifier<BrandsTagsState> {
  int _brandSeq = 20;
  int _tagSeq = 20;

  @override
  BrandsTagsState build() {
    return const BrandsTagsState(
      brands: [
        WatadBrand(id: 'br_1', code: 'BRD-01', nameAr: 'المراعي', nameEn: 'Almarai', countryOrNote: 'السعودية / مصر', mockProductCount: 94),
        WatadBrand(id: 'br_2', code: 'BRD-02', nameAr: 'جهينة', nameEn: 'Juhayna', countryOrNote: 'مصر', mockProductCount: 118),
        WatadBrand(id: 'br_3', code: 'BRD-03', nameAr: 'إريال', nameEn: 'Ariel', countryOrNote: 'P&G', mockProductCount: 32),
        WatadBrand(id: 'br_4', code: 'BRD-04', nameAr: 'تورنيدو', nameEn: 'Tornado', countryOrNote: 'العربي جروب', mockProductCount: 41),
        WatadBrand(id: 'br_5', code: 'BRD-05', nameAr: 'كريستال', nameEn: 'Crystal', countryOrNote: 'أرما للزيوت', mockProductCount: 22),
        WatadBrand(id: 'br_6', code: 'BRD-06', nameAr: 'الضحى', nameEn: 'El Doha', countryOrNote: 'مصر', mockProductCount: 54),
        WatadBrand(id: 'br_7', code: 'BRD-07', nameAr: 'شيبسي', nameEn: 'Chipsy', countryOrNote: 'بيبسيكو مصر', mockProductCount: 68),
      ],
      tags: [
        WatadTag(id: 'tag_1', name: 'مجلة الشهر', semanticColorKey: MasterSemanticColor.emerald, description: 'أصناف عروض المجلة الشهرية', mockProductCount: 45),
        WatadTag(id: 'tag_2', name: 'عرض خاص', semanticColorKey: MasterSemanticColor.rose, description: 'خصومات فورية على الكاشير', mockProductCount: 28),
        WatadTag(id: 'tag_3', name: 'مستورد', semanticColorKey: MasterSemanticColor.indigo, description: 'منتجات مستوردة بعملة أجنبية', mockProductCount: 63),
        WatadTag(id: 'tag_4', name: 'صيامي', semanticColorKey: MasterSemanticColor.teal, description: 'منتجات نباتية صيامي', mockProductCount: 39),
        WatadTag(id: 'tag_5', name: 'تصفية صلاحية', semanticColorKey: MasterSemanticColor.amber, description: 'أصناف قريبة الانتهاء بأسعار مخفضة', mockProductCount: 14),
        WatadTag(id: 'tag_6', name: 'الأكثر مبيعاً', semanticColorKey: MasterSemanticColor.blue, description: 'أصناف سريعة الدوران', mockProductCount: 82),
      ],
    );
  }

  String? addOrUpdateBrand(WatadBrand input, {bool isNew = false}) {
    final nameAr = input.nameAr.trim();
    if (nameAr.isEmpty) return 'يرجى إدخال اسم العلامة التجارية.';
    final code = input.code.trim().isEmpty
        ? 'BRD-${(++_brandSeq).toString().padLeft(2, '0')}'
        : input.code.trim().toUpperCase();

    final id = isNew ? 'br_${++_brandSeq}' : input.id;
    final saved = input.copyWith(id: id, code: code, nameAr: nameAr);

    final updated = isNew
        ? [saved, ...state.brands]
        : [
            for (final b in state.brands)
              if (b.id == id) saved else b,
          ];
    state = state.copyWith(brands: updated);
    return null;
  }

  void toggleBrandActive(String id) {
    state = state.copyWith(
      brands: [
        for (final b in state.brands)
          if (b.id == id) b.copyWith(isActive: !b.isActive) else b,
      ],
    );
  }

  String? addOrUpdateTag(WatadTag input, {bool isNew = false}) {
    final name = input.name.trim();
    if (name.isEmpty) return 'يرجى إدخال اسم الوسم.';

    final dup = state.tags.any(
      (t) => t.id != input.id && t.name.toLowerCase() == name.toLowerCase(),
    );
    if (dup) return 'الوسم ($name) موجود بالفعل.';

    final id = isNew ? 'tag_${++_tagSeq}' : input.id;
    final saved = input.copyWith(id: id, name: name);

    final updated = isNew
        ? [saved, ...state.tags]
        : [
            for (final t in state.tags)
              if (t.id == id) saved else t,
          ];
    state = state.copyWith(tags: updated);
    return null;
  }

  void toggleTagActive(String id) {
    state = state.copyWith(
      tags: [
        for (final t in state.tags)
          if (t.id == id) t.copyWith(isActive: !t.isActive) else t,
      ],
    );
  }

  void updateTagColor(String id, MasterSemanticColor color) {
    state = state.copyWith(
      tags: [
        for (final t in state.tags)
          if (t.id == id) t.copyWith(semanticColorKey: color) else t,
      ],
    );
  }
}

final brandsTagsProvider =
    NotifierProvider<BrandsTagsNotifier, BrandsTagsState>(
  BrandsTagsNotifier.new,
);
