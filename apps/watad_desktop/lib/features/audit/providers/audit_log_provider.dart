import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_controller.dart';
import '../models/audit_models.dart';

enum AuditDatePreset {
  all('الكل'),
  today('اليوم'),
  last7Days('آخر 7 أيام'),
  thisMonth('هذا الشهر');

  const AuditDatePreset(this.labelAr);
  final String labelAr;
}

@immutable
class AuditLogFilter {
  const AuditLogFilter({
    this.searchQuery = '',
    this.module,
    this.action,
    this.severity,
    this.actorName,
    this.datePreset = AuditDatePreset.all,
    this.internalNotesOnly = false,
  });

  final String searchQuery;
  final AuditModule? module;
  final AuditAction? action;
  final AuditSeverity? severity;
  final String? actorName;
  final AuditDatePreset datePreset;
  final bool internalNotesOnly;

  bool get hasActiveFilters =>
      searchQuery.trim().isNotEmpty ||
      module != null ||
      action != null ||
      severity != null ||
      (actorName != null && actorName!.isNotEmpty) ||
      datePreset != AuditDatePreset.all ||
      internalNotesOnly;

  AuditLogFilter copyWith({
    String? searchQuery,
    AuditModule? module,
    bool clearModule = false,
    AuditAction? action,
    bool clearAction = false,
    AuditSeverity? severity,
    bool clearSeverity = false,
    String? actorName,
    bool clearActorName = false,
    AuditDatePreset? datePreset,
    bool? internalNotesOnly,
  }) {
    return AuditLogFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      module: clearModule ? null : (module ?? this.module),
      action: clearAction ? null : (action ?? this.action),
      severity: clearSeverity ? null : (severity ?? this.severity),
      actorName: clearActorName ? null : (actorName ?? this.actorName),
      datePreset: datePreset ?? this.datePreset,
      internalNotesOnly: internalNotesOnly ?? this.internalNotesOnly,
    );
  }
}

@immutable
class AuditLogKpis {
  const AuditLogKpis({
    required this.totalEvents,
    required this.todayEvents,
    required this.criticalEvents,
    required this.priceAndCreditEvents,
    required this.internalNotesCount,
  });

  final int totalEvents;
  final int todayEvents;
  final int criticalEvents;
  final int priceAndCreditEvents;
  final int internalNotesCount;
}

class AuditLogFilterNotifier extends Notifier<AuditLogFilter> {
  @override
  AuditLogFilter build() => const AuditLogFilter();

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setModule(AuditModule? module) {
    state = state.copyWith(module: module, clearModule: module == null);
  }

  void setAction(AuditAction? action) {
    state = state.copyWith(action: action, clearAction: action == null);
  }

  void setSeverity(AuditSeverity? severity) {
    state = state.copyWith(severity: severity, clearSeverity: severity == null);
  }

  void setActorName(String? actorName) {
    state = state.copyWith(
      actorName: actorName,
      clearActorName: actorName == null || actorName.isEmpty,
    );
  }

  void setDatePreset(AuditDatePreset preset) {
    state = state.copyWith(datePreset: preset);
  }

  void setInternalNotesOnly(bool value) {
    state = state.copyWith(internalNotesOnly: value);
  }

  void resetAll() {
    state = const AuditLogFilter();
  }
}

/// Strictly append-only Global Audit Log Notifier.
/// Intentionally exposes ONLY read, [record], and [addInternalNote]
/// (no delete, clear, or update operations).
class AuditLogNotifier extends Notifier<List<AuditEvent>> {
  int _seq = 1000;

  @override
  List<AuditEvent> build() => _buildSeedEvents();

  ({String id, String name, String roleAr, String branchName, String terminalCode})
      _resolveActor() {
    final user = ref.read(authControllerProvider).currentUser;
    if (user == null) {
      return (
        id: 'u_tariq',
        name: 'طارق إبراهيم',
        roleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
      );
    }
    return (
      id: user.id,
      name: user.fullName,
      roleAr: user.role.labelAr,
      branchName: user.branchName,
      terminalCode: user.terminalCode,
    );
  }

  String _nextId() {
    _seq += 1;
    return 'aud_${DateTime.now().microsecondsSinceEpoch}_$_seq';
  }

  /// Appends an immutable audit event to the top of the chronological log.
  AuditEvent record({
    required AuditModule module,
    required AuditAction action,
    AuditSeverity severity = AuditSeverity.info,
    required String entityType,
    required String entityId,
    required String entityCode,
    required String entityTitle,
    required String summaryAr,
    List<AuditFieldDiff> diffs = const <AuditFieldDiff>[],
    String? note,
    bool isInternalNote = false,
    String? overrideActorId,
    String? overrideActorName,
    String? overrideActorRoleAr,
    String? overrideBranchName,
    String? overrideTerminalCode,
  }) {
    final actor = _resolveActor();
    final event = AuditEvent(
      id: _nextId(),
      timestamp: DateTime.now(),
      module: module,
      action: action,
      severity: severity,
      actorId: overrideActorId ?? actor.id,
      actorName: overrideActorName ?? actor.name,
      actorRoleAr: overrideActorRoleAr ?? actor.roleAr,
      branchName: overrideBranchName ?? actor.branchName,
      terminalCode: overrideTerminalCode ?? actor.terminalCode,
      entityType: entityType,
      entityId: entityId,
      entityCode: entityCode,
      entityTitle: entityTitle,
      summaryAr: summaryAr,
      diffs: List<AuditFieldDiff>.unmodifiable(diffs),
      note: note,
      isInternalNote: isInternalNote,
    );
    state = <AuditEvent>[event, ...state];
    return event;
  }

  /// Appends an internal chatter note attached to any ERP document or entity.
  AuditEvent? addInternalNote({
    required AuditModule module,
    required String entityType,
    required String entityId,
    required String entityCode,
    required String entityTitle,
    required String noteText,
  }) {
    final trimmed = noteText.trim();
    if (trimmed.isEmpty) return null;
    return record(
      module: module,
      action: AuditAction.noteAdded,
      severity: AuditSeverity.info,
      entityType: entityType,
      entityId: entityId,
      entityCode: entityCode,
      entityTitle: entityTitle,
      summaryAr: 'إضافة ملاحظة داخلية على $entityTitle',
      note: trimmed,
      isInternalNote: true,
    );
  }

  static List<AuditEvent> _buildSeedEvents() {
    final now = DateTime.now();
    DateTime ago({int days = 0, int hours = 0, int minutes = 0}) =>
        now.subtract(Duration(days: days, hours: hours, minutes: minutes));

    return <AuditEvent>[
      AuditEvent(
        id: 'aud_seed_01',
        timestamp: ago(minutes: 12),
        module: AuditModule.purchasing,
        action: AuditAction.approved,
        severity: AuditSeverity.info,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'purchase_order',
        entityId: 'po_1',
        entityCode: 'PO000000001',
        entityTitle: 'أمر شراء PO000000001 - شركة جهينة',
        summaryAr: 'اعتماد وإرسال أمر الشراء إلى شركة جهينة للصناعات الغذائية',
        diffs: const [
          AuditFieldDiff(
            fieldKey: 'status',
            fieldLabelAr: 'حالة الأمر',
            oldValue: 'مسودة',
            newValue: 'مُرسَل للمورد',
            isSensitive: true,
          ),
        ],
      ),
      AuditEvent(
        id: 'aud_seed_02',
        timestamp: ago(minutes: 28),
        module: AuditModule.products,
        action: AuditAction.priceChanged,
        severity: AuditSeverity.warning,
        actorId: 'u_karim',
        actorName: 'كريم مصطفى',
        actorRoleAr: 'مدير مخزون ومشتريات',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-INV-02',
        entityType: 'product',
        entityId: 'prod_1',
        entityCode: '10001',
        entityTitle: 'لبن جهينة كامل الدسم 1 لتر',
        summaryAr: 'تعديل سعر البيع الافتراضي للصنف بعد تحديث تسعيرة المورد',
        diffs: const [
          AuditFieldDiff(
            fieldKey: 'salePrice',
            fieldLabelAr: 'سعر البيع الافتراضي',
            oldValue: '42.00 ج.م',
            newValue: '44.50 ج.م',
            isSensitive: true,
          ),
          AuditFieldDiff(
            fieldKey: 'lastNetCost',
            fieldLabelAr: 'آخر صافي تكلفة',
            oldValue: '37.50 ج.م',
            newValue: '39.20 ج.م',
            isSensitive: true,
          ),
        ],
      ),
      AuditEvent(
        id: 'aud_seed_03',
        timestamp: ago(minutes: 45),
        module: AuditModule.security,
        action: AuditAction.login,
        severity: AuditSeverity.info,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'security_session',
        entityId: 'sec_u_tariq',
        entityCode: 'EMP-1001',
        entityTitle: 'طارق إبراهيم (PC-ADMIN-01)',
        summaryAr: 'تسجيل دخول إلى النظام عبر اسم المستخدم وكلمة المرور',
      ),
      AuditEvent(
        id: 'aud_seed_04',
        timestamp: ago(hours: 1, minutes: 15),
        module: AuditModule.purchasing,
        action: AuditAction.noteAdded,
        severity: AuditSeverity.info,
        actorId: 'u_karim',
        actorName: 'كريم مصطفى',
        actorRoleAr: 'مدير مخزون ومشتريات',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-INV-02',
        entityType: 'purchase_order',
        entityId: 'po_2',
        entityCode: 'PO000000002',
        entityTitle: 'أمر شراء PO000000002 - المراعي مصر',
        summaryAr: 'إضافة ملاحظة داخلية على أمر شراء المراعي مصر',
        note: 'تم التأكيد تليفونياً مع مندوب المراعي على تسليم الثلاجات قبل الساعة 11 صباحاً.',
        isInternalNote: true,
      ),
      AuditEvent(
        id: 'aud_seed_05',
        timestamp: ago(hours: 2),
        module: AuditModule.partners,
        action: AuditAction.updated,
        severity: AuditSeverity.critical,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'partner',
        entityId: 'prt_3',
        entityCode: 'CUS-2001',
        entityTitle: 'سوبر ماركت النور - التجمع',
        summaryAr: 'رفع الحد الائتماني للعميل وتعديل فترة السماح',
        diffs: const [
          AuditFieldDiff(
            fieldKey: 'creditLimit',
            fieldLabelAr: 'الحد الائتماني',
            oldValue: '25000.00 ج.م',
            newValue: '40000.00 ج.م',
            isSensitive: true,
          ),
          AuditFieldDiff(
            fieldKey: 'paymentDays',
            fieldLabelAr: 'أيام الاستحقاق',
            oldValue: '15 يوم',
            newValue: '21 يوم',
            isSensitive: true,
          ),
        ],
      ),
      AuditEvent(
        id: 'aud_seed_06',
        timestamp: ago(hours: 3, minutes: 10),
        module: AuditModule.purchasing,
        action: AuditAction.exported,
        severity: AuditSeverity.info,
        actorId: 'u_karim',
        actorName: 'كريم مصطفى',
        actorRoleAr: 'مدير مخزون ومشتريات',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-INV-02',
        entityType: 'purchase_order',
        entityId: 'po_1',
        entityCode: 'PO000000001',
        entityTitle: 'أمر شراء PO000000001 - شركة جهينة',
        summaryAr: 'نسخ ومشاركة ملخص أمر الشراء عبر واتساب للمورد',
      ),
      AuditEvent(
        id: 'aud_seed_07',
        timestamp: ago(hours: 4),
        module: AuditModule.products,
        action: AuditAction.updated,
        severity: AuditSeverity.critical,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'product',
        entityId: 'prod_3',
        entityCode: '10003',
        entityTitle: 'جبنة دومتي بلس تتراباك 500 جم',
        summaryAr: 'تفعيل السماح بالبيع أقل من التكلفة مؤقتاً لحملة الويك إند',
        diffs: const [
          AuditFieldDiff(
            fieldKey: 'allowBelowCost',
            fieldLabelAr: 'السماح بالبيع أقل من التكلفة',
            oldValue: 'لا',
            newValue: 'نعم',
            isSensitive: true,
          ),
          AuditFieldDiff(
            fieldKey: 'promoPrice',
            fieldLabelAr: 'سعر العرض الترويجي',
            oldValue: '0.00 ج.م',
            newValue: '46.00 ج.م',
          ),
        ],
      ),
      AuditEvent(
        id: 'aud_seed_08',
        timestamp: ago(hours: 5, minutes: 20),
        module: AuditModule.security,
        action: AuditAction.sessionLocked,
        severity: AuditSeverity.info,
        actorId: 'u_ahmed',
        actorName: 'أحمد محمود',
        actorRoleAr: 'كاشير أول',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'POS-01',
        entityType: 'security_session',
        entityId: 'sec_u_ahmed',
        entityCode: 'EMP-1003',
        entityTitle: 'أحمد محمود (POS-01)',
        summaryAr: 'قفل شاشة نقطة البيع مؤقتاً أثناء استلام الوردية',
      ),
      AuditEvent(
        id: 'aud_seed_09',
        timestamp: ago(hours: 5, minutes: 25),
        module: AuditModule.security,
        action: AuditAction.sessionUnlocked,
        severity: AuditSeverity.info,
        actorId: 'u_ahmed',
        actorName: 'أحمد محمود',
        actorRoleAr: 'كاشير أول',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'POS-01',
        entityType: 'security_session',
        entityId: 'sec_u_ahmed',
        entityCode: 'EMP-1003',
        entityTitle: 'أحمد محمود (POS-01)',
        summaryAr: 'إعادة فتح الجلسة بنجاح باستخدام رمز PIN السريع',
      ),
      AuditEvent(
        id: 'aud_seed_10',
        timestamp: ago(days: 1, hours: 2),
        module: AuditModule.purchasing,
        action: AuditAction.statusChanged,
        severity: AuditSeverity.warning,
        actorId: 'u_karim',
        actorName: 'كريم مصطفى',
        actorRoleAr: 'مدير مخزون ومشتريات',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-INV-02',
        entityType: 'purchase_order',
        entityId: 'po_3',
        entityCode: 'PO000000003',
        entityTitle: 'أمر شراء PO000000003 - الضحى للأغذية',
        summaryAr: 'إغلاق أمر الشراء بعجز كمية (Close Short) لعدم توفر باقي الكمية لدى المورد',
        note: 'تم استلام 85% فقط من كمية الأرز وإغلاق المتبقي بناءً على إفادة المورد.',
        diffs: const [
          AuditFieldDiff(
            fieldKey: 'status',
            fieldLabelAr: 'حالة الأمر',
            oldValue: 'مستلم جزئياً',
            newValue: 'مغلق بعجز',
            isSensitive: true,
          ),
        ],
      ),
      AuditEvent(
        id: 'aud_seed_11',
        timestamp: ago(days: 1, hours: 5),
        module: AuditModule.masterData,
        action: AuditAction.updated,
        severity: AuditSeverity.info,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'warehouse',
        entityId: 'wh_1',
        entityCode: 'WH-01',
        entityTitle: 'المخزن الرئيسي الجاف',
        summaryAr: 'تحديث بيانات وسعة المخزن الرئيسي الجاف',
        diffs: const [
          AuditFieldDiff(
            fieldKey: 'location',
            fieldLabelAr: 'العنوان',
            oldValue: 'الدور الأرضي - شرق',
            newValue: 'الدور الأرضي - البوابة الخلفية',
          ),
        ],
      ),
      AuditEvent(
        id: 'aud_seed_12',
        timestamp: ago(days: 1, hours: 7),
        module: AuditModule.partners,
        action: AuditAction.updated,
        severity: AuditSeverity.critical,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'partner',
        entityId: 'prt_2',
        entityCode: 'SUP-1002',
        entityTitle: 'شركة المراعي مصر',
        summaryAr: 'تحديث سياسة الدفع وفترة الاستحقاق للمورد',
        diffs: const [
          AuditFieldDiff(
            fieldKey: 'paymentDays',
            fieldLabelAr: 'أيام الاستحقاق',
            oldValue: '15 يوم',
            newValue: '30 يوم',
            isSensitive: true,
          ),
        ],
      ),
      AuditEvent(
        id: 'aud_seed_13',
        timestamp: ago(days: 2, hours: 1),
        module: AuditModule.products,
        action: AuditAction.created,
        severity: AuditSeverity.info,
        actorId: 'u_karim',
        actorName: 'كريم مصطفى',
        actorRoleAr: 'مدير مخزون ومشتريات',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-INV-02',
        entityType: 'product',
        entityId: 'prod_2',
        entityCode: '10002',
        entityTitle: 'أرز الضحى مصري فاخر 1 كجم',
        summaryAr: 'إنشاء بطاقة صنف جديدة وتعيين الباركود الأساسي ووحدات القياس',
      ),
      AuditEvent(
        id: 'aud_seed_14',
        timestamp: ago(days: 2, hours: 4),
        module: AuditModule.products,
        action: AuditAction.noteAdded,
        severity: AuditSeverity.info,
        actorId: 'u_karim',
        actorName: 'كريم مصطفى',
        actorRoleAr: 'مدير مخزون ومشتريات',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-INV-02',
        entityType: 'product',
        entityId: 'prod_1',
        entityCode: '10001',
        entityTitle: 'لبن جهينة كامل الدسم 1 لتر',
        summaryAr: 'إضافة ملاحظة داخلية على لبن جهينة كامل الدسم 1 لتر',
        note: 'يرجى الالتزام بترتيب FEFO في ثلاجة العرض الأمامية قبل استلام تشغيلة الغد.',
        isInternalNote: true,
      ),
      AuditEvent(
        id: 'aud_seed_15',
        timestamp: ago(days: 3, hours: 2),
        module: AuditModule.purchasing,
        action: AuditAction.cancelled,
        severity: AuditSeverity.critical,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'purchase_order',
        entityId: 'po_7',
        entityCode: 'PO000000007',
        entityTitle: 'أمر شراء PO000000007 - المتحدة للتجارة',
        summaryAr: 'إلغاء أمر الشراء بسبب تأخر التوريد أكثر من 5 أيام',
        note: 'تم التحويل إلى المورد البديل بنفس الأسعار.',
        diffs: const [
          AuditFieldDiff(
            fieldKey: 'status',
            fieldLabelAr: 'حالة الأمر',
            oldValue: 'مُرسَل للمورد',
            newValue: 'ملغي',
            isSensitive: true,
          ),
        ],
      ),
      AuditEvent(
        id: 'aud_seed_16',
        timestamp: ago(days: 4, hours: 3),
        module: AuditModule.masterData,
        action: AuditAction.created,
        severity: AuditSeverity.info,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'category',
        entityId: 'cat_101',
        entityCode: 'CAT-101',
        entityTitle: 'الألبان والأجبان الطازجة',
        summaryAr: 'إضافة تصنيف رئيسي جديد لشجرة الأصناف',
      ),
      AuditEvent(
        id: 'aud_seed_17',
        timestamp: ago(days: 5, hours: 1),
        module: AuditModule.partners,
        action: AuditAction.noteAdded,
        severity: AuditSeverity.info,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'partner',
        entityId: 'prt_1',
        entityCode: 'SUP-1001',
        entityTitle: 'شركة جهينة للصناعات الغذائية',
        summaryAr: 'إضافة ملاحظة داخلية على شركة جهينة للصناعات الغذائية',
        note: 'اتفاقية بونص ربع سنوي 2.5% عند تجاوز مشتريات بقيمة 500,000 ج.م.',
        isInternalNote: true,
      ),
      AuditEvent(
        id: 'aud_seed_18',
        timestamp: ago(days: 6, hours: 2),
        module: AuditModule.purchasing,
        action: AuditAction.created,
        severity: AuditSeverity.info,
        actorId: 'u_karim',
        actorName: 'كريم مصطفى',
        actorRoleAr: 'مدير مخزون ومشتريات',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-INV-02',
        entityType: 'purchase_order',
        entityId: 'po_4',
        entityCode: 'PO000000004',
        entityTitle: 'أمر شراء PO000000004 - إيديتا للصناعات',
        summaryAr: 'إنشاء أمر شراء جديد من توصيات النواقص الآلية',
      ),
      AuditEvent(
        id: 'aud_seed_19',
        timestamp: ago(days: 9, hours: 3),
        module: AuditModule.products,
        action: AuditAction.deleted,
        severity: AuditSeverity.warning,
        actorId: 'u_tariq',
        actorName: 'طارق إبراهيم',
        actorRoleAr: 'مدير النظام',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'PC-ADMIN-01',
        entityType: 'product',
        entityId: 'prod_4',
        entityCode: '10004',
        entityTitle: 'شاي ليبتون خرز 250 جم',
        summaryAr: 'إيقاف تفعيل الصنف مؤقتاً لحين جرد المخزن',
        diffs: const [
          AuditFieldDiff(
            fieldKey: 'isActive',
            fieldLabelAr: 'الحالة (نشط)',
            oldValue: 'نعم',
            newValue: 'لا',
            isSensitive: true,
          ),
        ],
      ),
      AuditEvent(
        id: 'aud_seed_20',
        timestamp: ago(days: 12, hours: 4),
        module: AuditModule.security,
        action: AuditAction.logout,
        severity: AuditSeverity.info,
        actorId: 'u_ahmed',
        actorName: 'أحمد محمود',
        actorRoleAr: 'كاشير أول',
        branchName: 'الفرع الرئيسي - مدينة نصر',
        terminalCode: 'POS-01',
        entityType: 'security_session',
        entityId: 'sec_u_ahmed',
        entityCode: 'EMP-1003',
        entityTitle: 'أحمد محمود (POS-01)',
        summaryAr: 'تسجيل خروج من النظام بعد إغلاق وردية الكاشير',
      ),
    ];
  }
}

final auditLogProvider =
    NotifierProvider<AuditLogNotifier, List<AuditEvent>>(AuditLogNotifier.new);

final auditLogFilterProvider =
    NotifierProvider<AuditLogFilterNotifier, AuditLogFilter>(
  AuditLogFilterNotifier.new,
);

/// Events scoped to a specific document/entity, newest first.
final entityAuditEventsProvider = Provider.family<List<AuditEvent>,
    ({String entityType, String entityId})>((ref, key) {
  final events = ref.watch(auditLogProvider);
  return events
      .where(
        (e) => e.entityType == key.entityType && e.entityId == key.entityId,
      )
      .toList(growable: false);
});

/// Total audit event count for a specific document/entity.
final entityAuditCountProvider =
    Provider.family<int, ({String entityType, String entityId})>((ref, key) {
  return ref.watch(entityAuditEventsProvider(key)).length;
});

/// Filtered global audit log feed for [AuditLogScreen].
final filteredAuditEventsProvider = Provider<List<AuditEvent>>((ref) {
  final events = ref.watch(auditLogProvider);
  final filter = ref.watch(auditLogFilterProvider);
  final now = DateTime.now();
  final todayStart = DateTime(now.year, now.month, now.day);
  final weekStart = todayStart.subtract(const Duration(days: 7));
  final monthStart = DateTime(now.year, now.month, 1);
  final q = filter.searchQuery.trim().toLowerCase();

  return events.where((e) {
    if (filter.module != null && e.module != filter.module) return false;
    if (filter.action != null && e.action != filter.action) return false;
    if (filter.severity != null && e.severity != filter.severity) return false;
    if (filter.actorName != null &&
        filter.actorName!.isNotEmpty &&
        e.actorName != filter.actorName) {
      return false;
    }
    if (filter.internalNotesOnly && !e.isInternalNote) return false;

    switch (filter.datePreset) {
      case AuditDatePreset.all:
        break;
      case AuditDatePreset.today:
        if (e.timestamp.isBefore(todayStart)) return false;
      case AuditDatePreset.last7Days:
        if (e.timestamp.isBefore(weekStart)) return false;
      case AuditDatePreset.thisMonth:
        if (e.timestamp.isBefore(monthStart)) return false;
    }

    if (q.isNotEmpty) {
      final hay = [
        e.entityCode,
        e.entityTitle,
        e.actorName,
        e.summaryAr,
        e.note ?? '',
        e.module.labelAr,
        e.action.labelAr,
      ].join(' ').toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return true;
  }).toList(growable: false);
});

/// Compact KPI metrics for the top strip on [AuditLogScreen].
final auditLogKpiProvider = Provider<AuditLogKpis>((ref) {
  final events = ref.watch(auditLogProvider);
  final now = DateTime.now();
  final todayStart = DateTime(now.year, now.month, now.day);

  var todayEvents = 0;
  var criticalEvents = 0;
  var priceAndCreditEvents = 0;
  var internalNotesCount = 0;

  for (final e in events) {
    if (!e.timestamp.isBefore(todayStart)) todayEvents++;
    if (e.severity == AuditSeverity.critical) criticalEvents++;
    if (e.action == AuditAction.priceChanged ||
        e.diffs.any(
          (d) =>
              d.fieldKey == 'salePrice' ||
              d.fieldKey == 'creditLimit' ||
              d.fieldKey == 'allowBelowCost',
        )) {
      priceAndCreditEvents++;
    }
    if (e.isInternalNote) internalNotesCount++;
  }

  return AuditLogKpis(
    totalEvents: events.length,
    todayEvents: todayEvents,
    criticalEvents: criticalEvents,
    priceAndCreditEvents: priceAndCreditEvents,
    internalNotesCount: internalNotesCount,
  );
});
