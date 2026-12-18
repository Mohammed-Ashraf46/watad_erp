import '../../partners/models/partner_models.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/models/purchase_order_models.dart';
import '../models/audit_models.dart';

/// Pure utility computing human-readable Arabic field-level diffs between two
/// snapshots of Watad ERP domain entities.
abstract final class AuditDiffEngine {
  static String _fmtMoney(double value) => '${value.toStringAsFixed(2)} ج.م';

  static String _fmtNum(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(2);

  static String _fmtPct(double value) => '${_fmtNum(value)}%';

  static String _fmtBool(bool value) => value ? 'نعم' : 'لا';

  static String _fmtDate(DateTime? value) {
    if (value == null) return 'غير محدد';
    final y = value.year.toString().padLeft(4, '0');
    final m = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static void _compareString(
    List<AuditFieldDiff> diffs,
    String key,
    String label,
    String before,
    String after, {
    bool isSensitive = false,
  }) {
    if (before.trim() == after.trim()) return;
    diffs.add(
      AuditFieldDiff(
        fieldKey: key,
        fieldLabelAr: label,
        oldValue: before.trim().isEmpty ? 'فارغ' : before.trim(),
        newValue: after.trim().isEmpty ? 'فارغ' : after.trim(),
        isSensitive: isSensitive,
      ),
    );
  }

  static void _compareDouble(
    List<AuditFieldDiff> diffs,
    String key,
    String label,
    double before,
    double after,
    String Function(double) format, {
    bool isSensitive = false,
  }) {
    if ((before - after).abs() < 0.0001) return;
    diffs.add(
      AuditFieldDiff(
        fieldKey: key,
        fieldLabelAr: label,
        oldValue: format(before),
        newValue: format(after),
        isSensitive: isSensitive,
      ),
    );
  }

  static void _compareBool(
    List<AuditFieldDiff> diffs,
    String key,
    String label,
    bool before,
    bool after, {
    bool isSensitive = false,
  }) {
    if (before == after) return;
    diffs.add(
      AuditFieldDiff(
        fieldKey: key,
        fieldLabelAr: label,
        oldValue: _fmtBool(before),
        newValue: _fmtBool(after),
        isSensitive: isSensitive,
      ),
    );
  }

  /// Computes field-level diffs between [before] and [after] for [WatadProduct].
  static List<AuditFieldDiff> diffProduct(
    WatadProduct before,
    WatadProduct after,
  ) {
    final diffs = <AuditFieldDiff>[];
    _compareString(diffs, 'nameAr', 'اسم الصنف', before.nameAr, after.nameAr);
    _compareString(
      diffs,
      'receiptShortName',
      'اسم الإيصال',
      before.receiptShortName,
      after.receiptShortName,
    );
    _compareString(
      diffs,
      'categoryId',
      'التصنيف',
      before.categoryId,
      after.categoryId,
    );
    _compareDouble(
      diffs,
      'averageCost',
      'متوسط التكلفة',
      before.averageCost,
      after.averageCost,
      _fmtMoney,
      isSensitive: true,
    );
    _compareDouble(
      diffs,
      'lastNetCost',
      'آخر صافي تكلفة',
      before.lastNetCost,
      after.lastNetCost,
      _fmtMoney,
      isSensitive: true,
    );
    _compareDouble(
      diffs,
      'standardCost',
      'التكلفة القياسية',
      before.standardCost,
      after.standardCost,
      _fmtMoney,
      isSensitive: true,
    );
    _compareDouble(
      diffs,
      'vatPercent',
      'ضريبة القيمة المضافة',
      before.vatPercent,
      after.vatPercent,
      _fmtPct,
      isSensitive: true,
    );
    _compareBool(
      diffs,
      'isActive',
      'الحالة (نشط)',
      before.isActive,
      after.isActive,
      isSensitive: true,
    );
    _compareBool(
      diffs,
      'salesBlocked',
      'إيقاف البيع',
      before.posControls.salesBlocked,
      after.posControls.salesBlocked,
      isSensitive: true,
    );
    _compareBool(
      diffs,
      'purchasesBlocked',
      'إيقاف الشراء',
      before.posControls.purchasesBlocked,
      after.posControls.purchasesBlocked,
      isSensitive: true,
    );
    _compareBool(
      diffs,
      'allowBelowCost',
      'السماح بالبيع أقل من التكلفة',
      before.posControls.allowBelowCost,
      after.posControls.allowBelowCost,
      isSensitive: true,
    );

    final oldBase = before.units.isNotEmpty ? before.units.first : null;
    final newBase = after.units.isNotEmpty ? after.units.first : null;
    if (oldBase != null && newBase != null) {
      _compareDouble(
        diffs,
        'salePrice',
        'سعر البيع الافتراضي',
        oldBase.salePrice,
        newBase.salePrice,
        _fmtMoney,
        isSensitive: true,
      );
      _compareDouble(
        diffs,
        'wholesalePrice',
        'سعر الجملة',
        oldBase.wholesalePrice ?? 0,
        newBase.wholesalePrice ?? 0,
        _fmtMoney,
        isSensitive: true,
      );
      _compareDouble(
        diffs,
        'promoPrice',
        'سعر العرض الترويجي',
        oldBase.promoPrice ?? 0,
        newBase.promoPrice ?? 0,
        _fmtMoney,
      );
    }

    if (before.units.length != after.units.length) {
      diffs.add(
        AuditFieldDiff(
          fieldKey: 'unitsCount',
          fieldLabelAr: 'عدد وحدات القياس',
          oldValue: '${before.units.length}',
          newValue: '${after.units.length}',
        ),
      );
    }

    return diffs;
  }

  /// Computes field-level diffs between [before] and [after] for [WatadPartner].
  static List<AuditFieldDiff> diffPartner(
    WatadPartner before,
    WatadPartner after,
  ) {
    final diffs = <AuditFieldDiff>[];
    _compareString(diffs, 'nameAr', 'الاسم', before.nameAr, after.nameAr);
    _compareString(
      diffs,
      'tradeName',
      'الاسم التجاري',
      before.tradeName,
      after.tradeName,
    );
    _compareString(
      diffs,
      'role',
      'تصنيف الشريك',
      before.role.labelAr,
      after.role.labelAr,
    );
    _compareString(diffs, 'phone', 'الهاتف', before.phone, after.phone);
    _compareString(
      diffs,
      'paymentPolicy',
      'سياسة السداد',
      before.paymentPolicy.labelAr,
      after.paymentPolicy.labelAr,
      isSensitive: true,
    );
    if (before.paymentDays != after.paymentDays) {
      diffs.add(
        AuditFieldDiff(
          fieldKey: 'paymentDays',
          fieldLabelAr: 'أيام الاستحقاق',
          oldValue: '${before.paymentDays} يوم',
          newValue: '${after.paymentDays} يوم',
          isSensitive: true,
        ),
      );
    }
    _compareBool(
      diffs,
      'allowCredit',
      'السماح بالآجل',
      before.allowCredit,
      after.allowCredit,
      isSensitive: true,
    );
    _compareDouble(
      diffs,
      'creditLimit',
      'الحد الائتماني',
      before.creditLimit,
      after.creditLimit,
      _fmtMoney,
      isSensitive: true,
    );
    _compareBool(
      diffs,
      'creditFrozen',
      'تجميد الائتمان',
      before.creditFrozen,
      after.creditFrozen,
      isSensitive: true,
    );
    _compareBool(
      diffs,
      'purchaseBlocked',
      'إيقاف الشراء',
      before.purchaseBlocked,
      after.purchaseBlocked,
      isSensitive: true,
    );
    _compareBool(
      diffs,
      'payoutBlocked',
      'إيقاف الصرف',
      before.payoutBlocked,
      after.payoutBlocked,
      isSensitive: true,
    );
    _compareBool(
      diffs,
      'isActive',
      'الحالة (نشط)',
      before.isActive,
      after.isActive,
      isSensitive: true,
    );
    _compareString(
      diffs,
      'taxRegistrationNo',
      'الرقم الضريبي',
      before.taxRegistrationNo,
      after.taxRegistrationNo,
    );
    _compareDouble(
      diffs,
      'fixedDiscountPercent',
      'الخصم الثابت',
      before.fixedDiscountPercent,
      after.fixedDiscountPercent,
      _fmtPct,
    );
    return diffs;
  }

  /// Computes field-level diffs between [before] and [after] for [PurchaseOrder].
  static List<AuditFieldDiff> diffPurchaseOrder(
    PurchaseOrder before,
    PurchaseOrder after,
  ) {
    final diffs = <AuditFieldDiff>[];
    _compareString(
      diffs,
      'status',
      'حالة الأمر',
      before.status.labelAr,
      after.status.labelAr,
      isSensitive: true,
    );
    _compareString(
      diffs,
      'supplierNameSnapshot',
      'المورد',
      before.supplierNameSnapshot,
      after.supplierNameSnapshot,
    );
    _compareString(
      diffs,
      'warehouseNameSnapshot',
      'المخزن المستلم',
      before.warehouseNameSnapshot,
      after.warehouseNameSnapshot,
    );
    _compareString(
      diffs,
      'expectedDeliveryDate',
      'تاريخ التوريد المتوقع',
      _fmtDate(before.expectedDeliveryDate),
      _fmtDate(after.expectedDeliveryDate),
    );
    _compareString(
      diffs,
      'priority',
      'الأولوية',
      before.priority.labelAr,
      after.priority.labelAr,
    );
    _compareDouble(
      diffs,
      'headerDiscountAmount',
      'خصم الأمر',
      before.headerDiscountAmount,
      after.headerDiscountAmount,
      _fmtMoney,
      isSensitive: true,
    );
    if (before.lines.length != after.lines.length) {
      diffs.add(
        AuditFieldDiff(
          fieldKey: 'linesCount',
          fieldLabelAr: 'عدد البنود',
          oldValue: '${before.lines.length} بند',
          newValue: '${after.lines.length} بند',
        ),
      );
    }
    _compareDouble(
      diffs,
      'netTotal',
      'صافي إجمالي الأمر',
      before.netTotal,
      after.netTotal,
      _fmtMoney,
      isSensitive: true,
    );
    _compareString(diffs, 'notes', 'الملاحظات', before.notes, after.notes);
    return diffs;
  }
}
