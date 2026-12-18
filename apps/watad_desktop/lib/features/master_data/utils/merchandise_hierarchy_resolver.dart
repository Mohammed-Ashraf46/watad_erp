import 'package:flutter/foundation.dart';
import '../models/master_data_models.dart';

/// Resolved 3-level merchandise hierarchy path (`القطاع ← القسم ← المجموعة`).
@immutable
class ResolvedMerchandisePath {
  const ResolvedMerchandisePath({
    this.sector,
    this.department,
    this.group,
  });

  final WatadCategoryNode? sector;
  final WatadCategoryNode? department;
  final WatadCategoryNode? group;

  bool get isCompleteLeaf =>
      sector != null && department != null && group != null;

  String get fullBreadcrumb {
    final parts = <String>[
      if (sector != null) sector!.nameAr,
      if (department != null) department!.nameAr,
      if (group != null) group!.nameAr,
    ];
    return parts.join(' › ');
  }

  String get parentBreadcrumb {
    final parts = <String>[
      if (sector != null) sector!.nameAr,
      if (department != null) department!.nameAr,
    ];
    return parts.join(' › ');
  }
}

/// Inherited defaults resolved by walking Group -> Department -> Sector.
@immutable
class ResolvedInheritedDefaults {
  const ResolvedInheritedDefaults({
    required this.sectorNature,
    this.defaultVatPercent,
    this.targetMarginPercent,
  });

  final WatadSectorNature sectorNature;
  final double? defaultVatPercent;
  final double? targetMarginPercent;
}

/// Pure O(1)-indexed 3-level Merchandise Hierarchy Resolver
/// (`القطاع -> القسم -> المجموعة`) serving Master Data, Products & Purchasing.
class MerchandiseHierarchyResolver {
  MerchandiseHierarchyResolver(List<WatadCategoryNode> nodes) {
    for (final n in nodes) {
      _byId[n.id] = n;
      final codeKey = n.code.trim().toLowerCase();
      if (codeKey.isNotEmpty) {
        _byCode.putIfAbsent(codeKey, () => n);
        if (n.level == WatadCategoryLevel.group) {
          _groupByCode.putIfAbsent(codeKey, () => n);
        }
      }
      switch (n.level) {
        case WatadCategoryLevel.division:
          _sectors.add(n);
        case WatadCategoryLevel.department:
          _departments.add(n);
        case WatadCategoryLevel.group:
          _groups.add(n);
      }
    }
    _sectors.sort(_compareByCode);
    _departments.sort(_compareByCode);
    _groups.sort(_compareByCode);
  }

  final Map<String, WatadCategoryNode> _byId = {};
  final Map<String, WatadCategoryNode> _byCode = {};
  final Map<String, WatadCategoryNode> _groupByCode = {};
  final List<WatadCategoryNode> _sectors = [];
  final List<WatadCategoryNode> _departments = [];
  final List<WatadCategoryNode> _groups = [];

  static int _compareByCode(WatadCategoryNode a, WatadCategoryNode b) {
    final ai = int.tryParse(a.code.trim());
    final bi = int.tryParse(b.code.trim());
    if (ai != null && bi != null) return ai.compareTo(bi);
    return a.code.compareTo(b.code);
  }

  WatadCategoryNode? byId(String? id) => id == null ? null : _byId[id];

  /// Walks parent pointers safely to resolve `(sector, department, group)`.
  ResolvedMerchandisePath resolvePath(String? categoryId) {
    if (categoryId == null || categoryId.isEmpty) {
      return const ResolvedMerchandisePath();
    }
    WatadCategoryNode? sector;
    WatadCategoryNode? department;
    WatadCategoryNode? group;

    var current = _byId[categoryId];
    var guard = 0;
    while (current != null && guard < 6) {
      switch (current.level) {
        case WatadCategoryLevel.division:
          sector ??= current;
        case WatadCategoryLevel.department:
          department ??= current;
        case WatadCategoryLevel.group:
          group ??= current;
      }
      current = current.parentId != null ? _byId[current.parentId] : null;
      guard++;
    }

    return ResolvedMerchandisePath(
      sector: sector,
      department: department,
      group: group,
    );
  }

  /// All Level 1 Sectors (`القطاع`) sorted by numeric code.
  List<WatadCategoryNode> sectors() => List.unmodifiable(_sectors);

  /// All Level 2 Departments (`القسم`) under [sectorId], or all if null.
  List<WatadCategoryNode> departmentsFor(String? sectorId) {
    if (sectorId == null || sectorId.isEmpty) {
      return List.unmodifiable(_departments);
    }
    return _departments
        .where((d) => d.parentId == sectorId)
        .toList(growable: false);
  }

  /// All Level 3 Groups (`المجموعة`) filtered by [departmentId] if set, else
  /// all leaf groups under [sectorId], else all leaf groups.
  List<WatadCategoryNode> groupsFor({
    String? sectorId,
    String? departmentId,
  }) {
    if (departmentId != null && departmentId.isNotEmpty) {
      return _groups
          .where((g) => g.parentId == departmentId)
          .toList(growable: false);
    }
    if (sectorId != null && sectorId.isNotEmpty) {
      return _groups.where((g) {
        final dept = g.parentId != null ? _byId[g.parentId] : null;
        return dept?.parentId == sectorId;
      }).toList(growable: false);
    }
    return List.unmodifiable(_groups);
  }

  /// Exact O(1) lookup among Level 3 leaf Groups (`المجموعة`) by code.
  WatadCategoryNode? findGroupByCode(String rawCode) {
    final key = rawCode.trim().toLowerCase();
    if (key.isEmpty) return null;
    return _groupByCode[key];
  }

  /// Exact O(1) lookup across any category level by code.
  WatadCategoryNode? findAnyByCode(String rawCode) {
    final key = rawCode.trim().toLowerCase();
    if (key.isEmpty) return null;
    return _byCode[key];
  }

  /// Subtree Roll-Up Matching for cascading 3-level filters:
  /// - If [groupId] is set: matches `productCategoryId == groupId`.
  /// - Else if [departmentId] is set: matches if resolved `department.id == departmentId`
  ///   or `productCategoryId == departmentId`.
  /// - Else if [sectorId] is set: matches if resolved `sector.id == sectorId`
  ///   or `productCategoryId == sectorId`.
  /// - Else: `true`.
  bool matchesFilter({
    required String? productCategoryId,
    String? sectorId,
    String? departmentId,
    String? groupId,
  }) {
    if (groupId != null && groupId.isNotEmpty) {
      return productCategoryId == groupId;
    }
    if (departmentId != null && departmentId.isNotEmpty) {
      if (productCategoryId == departmentId) return true;
      final path = resolvePath(productCategoryId);
      return path.department?.id == departmentId;
    }
    if (sectorId != null && sectorId.isNotEmpty) {
      if (productCategoryId == sectorId) return true;
      final path = resolvePath(productCategoryId);
      return path.sector?.id == sectorId;
    }
    return true;
  }

  /// Walks Group -> Department -> Sector to resolve inherited nature, VAT,
  /// and target margin %.
  ResolvedInheritedDefaults resolveInheritedDefaults(String categoryId) {
    final path = resolvePath(categoryId);
    final chain = <WatadCategoryNode>[
      if (path.group != null) path.group!,
      if (path.department != null) path.department!,
      if (path.sector != null) path.sector!,
    ];
    if (chain.isEmpty) {
      return const ResolvedInheritedDefaults(
        sectorNature: WatadSectorNature.food,
        defaultVatPercent: 14.0,
        targetMarginPercent: 15.0,
      );
    }

    final nature = chain.first.sectorNature;
    double? vat;
    double? margin;
    for (final node in chain) {
      vat ??= node.defaultVatPercent;
      margin ??= node.targetMarginPercent;
    }
    return ResolvedInheritedDefaults(
      sectorNature: nature,
      defaultVatPercent: vat,
      targetMarginPercent: margin,
    );
  }
}
