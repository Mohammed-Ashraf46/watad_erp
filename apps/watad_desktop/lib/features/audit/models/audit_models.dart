import 'package:flutter/foundation.dart';
import '../../master_data/models/master_data_models.dart';

/// ERP module owning an audited entity or action.
enum AuditModule {
  products('المنتجات والأصناف', MasterSemanticColor.blue),
  partners('الموردون والعملاء', MasterSemanticColor.teal),
  purchasing('أوامر الشراء', MasterSemanticColor.indigo),
  inventory('المخزون والتوريد', MasterSemanticColor.teal),
  masterData('البيانات الأساسية', MasterSemanticColor.amber),
  pos('نقطة البيع', MasterSemanticColor.emerald),
  promotions('العروض والمجلات', MasterSemanticColor.emerald),
  printing('الطباعة والتيكت', MasterSemanticColor.indigo),
  reports('التقارير والتحليلات', MasterSemanticColor.amber),
  security('الأمان والجلسات', MasterSemanticColor.rose),
  system('النظام', MasterSemanticColor.blue);

  const AuditModule(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

/// Canonical audit event action category.
enum AuditAction {
  created('إنشاء', MasterSemanticColor.emerald),
  updated('تعديل', MasterSemanticColor.blue),
  deleted('حذف / أرشفة', MasterSemanticColor.rose),
  statusChanged('تغيير حالة', MasterSemanticColor.indigo),
  approved('اعتماد', MasterSemanticColor.emerald),
  cancelled('إلغاء', MasterSemanticColor.rose),
  priceChanged('تعديل سعر', MasterSemanticColor.amber),
  noteAdded('ملاحظة داخلية', MasterSemanticColor.teal),
  login('تسجيل دخول', MasterSemanticColor.emerald),
  logout('تسجيل خروج', MasterSemanticColor.blue),
  sessionLocked('قفل الجلسة', MasterSemanticColor.amber),
  sessionUnlocked('فتح الجلسة', MasterSemanticColor.teal),
  exported('تصدير / مشاركة', MasterSemanticColor.indigo);

  const AuditAction(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

/// Risk / attention severity level for an audit event.
enum AuditSeverity {
  info('عادي', MasterSemanticColor.blue),
  warning('تنبيه', MasterSemanticColor.amber),
  critical('حرج', MasterSemanticColor.rose);

  const AuditSeverity(this.labelAr, this.colorKey);
  final String labelAr;
  final MasterSemanticColor colorKey;
}

/// Immutable field-level before/after diff entry for an [AuditEvent].
@immutable
class AuditFieldDiff {
  const AuditFieldDiff({
    required this.fieldKey,
    required this.fieldLabelAr,
    required this.oldValue,
    required this.newValue,
    this.isSensitive = false,
  });

  final String fieldKey;
  final String fieldLabelAr;
  final String oldValue;
  final String newValue;
  final bool isSensitive;

  Map<String, dynamic> toJson() => {
        'fieldKey': fieldKey,
        'fieldLabelAr': fieldLabelAr,
        'oldValue': oldValue,
        'newValue': newValue,
        'isSensitive': isSensitive,
      };

  factory AuditFieldDiff.fromJson(Map<String, dynamic> json) {
    return AuditFieldDiff(
      fieldKey: json['fieldKey'] as String,
      fieldLabelAr: json['fieldLabelAr'] as String,
      oldValue: json['oldValue'] as String,
      newValue: json['newValue'] as String,
      isSensitive: json['isSensitive'] as bool? ?? false,
    );
  }
}

/// Immutable, append-only global audit event record.
@immutable
class AuditEvent {
  const AuditEvent({
    required this.id,
    required this.timestamp,
    required this.module,
    required this.action,
    required this.severity,
    required this.actorId,
    required this.actorName,
    required this.actorRoleAr,
    this.branchName = 'الفرع الرئيسي',
    this.terminalCode = 'PC-01',
    required this.entityType,
    required this.entityId,
    required this.entityCode,
    required this.entityTitle,
    required this.summaryAr,
    this.diffs = const <AuditFieldDiff>[],
    this.note,
    this.isInternalNote = false,
  });

  final String id;
  final DateTime timestamp;
  final AuditModule module;
  final AuditAction action;
  final AuditSeverity severity;
  final String actorId;
  final String actorName;
  final String actorRoleAr;
  final String branchName;
  final String terminalCode;
  final String entityType;
  final String entityId;
  final String entityCode;
  final String entityTitle;
  final String summaryAr;
  final List<AuditFieldDiff> diffs;
  final String? note;
  final bool isInternalNote;

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'module': module.name,
        'action': action.name,
        'severity': severity.name,
        'actorId': actorId,
        'actorName': actorName,
        'actorRoleAr': actorRoleAr,
        'branchName': branchName,
        'terminalCode': terminalCode,
        'entityType': entityType,
        'entityId': entityId,
        'entityCode': entityCode,
        'entityTitle': entityTitle,
        'summaryAr': summaryAr,
        'diffs': diffs.map((d) => d.toJson()).toList(),
        'note': note,
        'isInternalNote': isInternalNote,
      };

  factory AuditEvent.fromJson(Map<String, dynamic> json) {
    return AuditEvent(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      module: AuditModule.values.byName(json['module'] as String),
      action: AuditAction.values.byName(json['action'] as String),
      severity: AuditSeverity.values.byName(json['severity'] as String),
      actorId: json['actorId'] as String,
      actorName: json['actorName'] as String,
      actorRoleAr: json['actorRoleAr'] as String,
      branchName: json['branchName'] as String? ?? 'الفرع الرئيسي',
      terminalCode: json['terminalCode'] as String? ?? 'PC-01',
      entityType: json['entityType'] as String,
      entityId: json['entityId'] as String,
      entityCode: json['entityCode'] as String,
      entityTitle: json['entityTitle'] as String,
      summaryAr: json['summaryAr'] as String,
      diffs: (json['diffs'] as List<dynamic>? ?? const [])
          .map((e) => AuditFieldDiff.fromJson(e as Map<String, dynamic>))
          .toList(),
      note: json['note'] as String?,
      isInternalNote: json['isInternalNote'] as bool? ?? false,
    );
  }
}
