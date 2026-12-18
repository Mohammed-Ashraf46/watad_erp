import 'package:flutter/foundation.dart';

/// Immutable, JSON-serializable saved report layout preset storing column
/// visibility/order, grouping mode, and active sort specification.
@immutable
class WatadReportPreset {
  const WatadReportPreset({
    required this.id,
    required this.reportId,
    required this.name,
    required this.visibleColumnIds,
    this.groupByKey,
    this.sortColumnId,
    this.sortAscending = true,
    this.isBuiltIn = false,
  });

  final String id;
  final String reportId;
  final String name;
  final List<String> visibleColumnIds;
  final String? groupByKey;
  final String? sortColumnId;
  final bool sortAscending;
  final bool isBuiltIn;

  WatadReportPreset copyWith({
    String? id,
    String? reportId,
    String? name,
    List<String>? visibleColumnIds,
    String? groupByKey,
    bool clearGroupBy = false,
    String? sortColumnId,
    bool clearSortColumn = false,
    bool? sortAscending,
    bool? isBuiltIn,
  }) {
    return WatadReportPreset(
      id: id ?? this.id,
      reportId: reportId ?? this.reportId,
      name: name ?? this.name,
      visibleColumnIds: visibleColumnIds ?? this.visibleColumnIds,
      groupByKey: clearGroupBy ? null : (groupByKey ?? this.groupByKey),
      sortColumnId:
          clearSortColumn ? null : (sortColumnId ?? this.sortColumnId),
      sortAscending: sortAscending ?? this.sortAscending,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'reportId': reportId,
        'name': name,
        'visibleColumnIds': visibleColumnIds,
        'groupByKey': groupByKey,
        'sortColumnId': sortColumnId,
        'sortAscending': sortAscending,
        'isBuiltIn': isBuiltIn,
      };

  factory WatadReportPreset.fromJson(Map<String, dynamic> json) {
    return WatadReportPreset(
      id: json['id'] as String,
      reportId: json['reportId'] as String,
      name: json['name'] as String,
      visibleColumnIds: [
        for (final id in (json['visibleColumnIds'] as List<dynamic>? ?? const []))
          id.toString(),
      ],
      groupByKey: json['groupByKey'] as String?,
      sortColumnId: json['sortColumnId'] as String?,
      sortAscending: json['sortAscending'] as bool? ?? true,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
    );
  }
}
