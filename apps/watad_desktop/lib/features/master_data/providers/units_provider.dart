import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/master_data_models.dart';

class UnitsNotifier extends Notifier<List<WatadUnit>> {
  int _seq = 20;

  @override
  List<WatadUnit> build() {
    return const [
      WatadUnit(
        id: 'uom_1',
        code: 'PCS',
        nameAr: 'قطعة',
        shortSymbol: 'ق',
        unitKind: WatadUnitKind.count,
        allowFractions: false,
      ),
      WatadUnit(
        id: 'uom_2',
        code: 'BOX',
        nameAr: 'علبة',
        shortSymbol: 'علبة',
        unitKind: WatadUnitKind.count,
        allowFractions: false,
      ),
      WatadUnit(
        id: 'uom_3',
        code: 'DOZ',
        nameAr: 'دستة',
        shortSymbol: 'دستة',
        unitKind: WatadUnitKind.count,
        allowFractions: false,
      ),
      WatadUnit(
        id: 'uom_4',
        code: 'CTN',
        nameAr: 'كرتونة',
        shortSymbol: 'كرتونة',
        unitKind: WatadUnitKind.count,
        allowFractions: false,
      ),
      WatadUnit(
        id: 'uom_5',
        code: 'KG',
        nameAr: 'كيلوجرام',
        shortSymbol: 'كجم',
        unitKind: WatadUnitKind.weight,
        allowFractions: true,
      ),
      WatadUnit(
        id: 'uom_6',
        code: 'GR',
        nameAr: 'جرام',
        shortSymbol: 'جم',
        unitKind: WatadUnitKind.weight,
        allowFractions: true,
      ),
      WatadUnit(
        id: 'uom_7',
        code: 'LTR',
        nameAr: 'لتر',
        shortSymbol: 'لتر',
        unitKind: WatadUnitKind.volume,
        allowFractions: true,
      ),
    ];
  }

  String? saveUnit(WatadUnit input, {bool isNew = false}) {
    final code = input.code.trim().toUpperCase();
    final nameAr = input.nameAr.trim();
    final symbol = input.shortSymbol.trim();
    if (code.isEmpty || nameAr.isEmpty || symbol.isEmpty) {
      return 'يرجى إدخال الكود، الاسم العربي، واختصار الإيصال.';
    }

    final duplicate = state.any(
      (u) => u.id != input.id && u.code.toLowerCase() == code.toLowerCase(),
    );
    if (duplicate) {
      return 'كود الوحدة ($code) مسجل مسبقاً.';
    }

    final id = isNew ? 'uom_${++_seq}' : input.id;
    final saved = input.copyWith(
      id: id,
      code: code,
      nameAr: nameAr,
      shortSymbol: symbol,
    );

    if (isNew) {
      state = [...state, saved];
    } else {
      state = [
        for (final u in state)
          if (u.id == id) saved else u,
      ];
    }
    return null;
  }

  void toggleActive(String id) {
    state = [
      for (final u in state)
        if (u.id == id) u.copyWith(isActive: !u.isActive) else u,
    ];
  }

  void deleteUnit(String id) {
    state = state.where((u) => u.id != id).toList(growable: false);
  }
}

final unitsProvider = NotifierProvider<UnitsNotifier, List<WatadUnit>>(
  UnitsNotifier.new,
);
