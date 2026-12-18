import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../auth/state/auth_controller.dart';
import '../../master_data/providers/units_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../engine/promotion_pricing_engine.dart';
import '../models/promotion_models.dart';

/// State notifier managing promotional magazine/flyer campaigns (`PRM000000001`).
class PromotionsNotifier extends Notifier<List<PromotionCampaign>> {
  int _seq = 4;
  int _itemSeq = 100;

  @override
  List<PromotionCampaign> build() {
    final products = ref.read(productsProvider).products;
    final units = ref.read(unitsProvider);
    final unitNames = {for (final u in units) u.id: u.nameAr};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    WatadProduct? findProduct(String id) {
      for (final p in products) {
        if (p.id == id) return p;
      }
      return null;
    }

    PromotionItem? makeSeedItem(
      String productId, {
      required double promoPrice,
      double minQty = 0.0,
      double maxQty = 0.0,
      required String itemId,
    }) {
      final p = findProduct(productId);
      if (p == null) return null;
      final base = p.baseUnit;
      final primaryBarcode =
          base.barcodes.isNotEmpty ? base.barcodes.first.barcode : null;
      final cost = p.lastNetCost > 0 ? p.lastNetCost : p.averageCost;
      return PromotionItem(
        id: itemId,
        productId: p.id,
        productCode: p.itemCode,
        productName: p.nameAr,
        barcode: primaryBarcode,
        unitName: unitNames[base.unitId] ?? base.unitId,
        regularPrice: base.salePrice,
        costPrice: cost,
        promoPrice: promoPrice,
        minQty: minQty,
        maxQty: maxQty,
      );
    }

    final activeItems = [
      makeSeedItem('prod_1', promoPrice: 12.50, itemId: 'pi_seed_1'),
      makeSeedItem(
        'prod_2',
        promoPrice: 39.50,
        minQty: 3,
        itemId: 'pi_seed_2',
      ),
      makeSeedItem(
        'prod_4',
        promoPrice: 159.00,
        maxQty: 2,
        itemId: 'pi_seed_3',
      ),
      makeSeedItem(
        'prod_6',
        promoPrice: 36.50,
        maxQty: 4,
        itemId: 'pi_seed_4',
      ), // below cost loss-leader (cost 38.50)
      makeSeedItem('prod_8', promoPrice: 8.00, itemId: 'pi_seed_5'),
      makeSeedItem(
        'prod_5',
        promoPrice: 355.00,
        itemId: 'pi_seed_6',
      ), // tight < 5% margin
    ].whereType<PromotionItem>().toList();

    final scheduledItems = [
      makeSeedItem('prod_2', promoPrice: 38.00, itemId: 'pi_seed_8'),
      makeSeedItem('prod_8', promoPrice: 7.75, minQty: 4, itemId: 'pi_seed_9'),
      makeSeedItem('prod_4', promoPrice: 155.00, maxQty: 2, itemId: 'pi_seed_10'),
    ].whereType<PromotionItem>().toList();

    final expiredItems = [
      makeSeedItem('prod_1', promoPrice: 13.00, itemId: 'pi_seed_11'),
      makeSeedItem('prod_6', promoPrice: 39.50, itemId: 'pi_seed_12'),
    ].whereType<PromotionItem>().toList();

    final activeStart = today.subtract(const Duration(days: 3));
    final activeEnd = DateTime(
      today.year,
      today.month,
      today.day,
      23,
      59,
      59,
    ).add(const Duration(days: 10));

    final scheduledStart = today.add(const Duration(days: 3));
    final scheduledEnd = DateTime(
      scheduledStart.year,
      scheduledStart.month,
      scheduledStart.day,
      23,
      59,
      59,
    ).add(const Duration(days: 3));

    final expiredStart = today.subtract(const Duration(days: 20));
    final expiredEnd = DateTime(
      today.year,
      today.month,
      today.day,
      23,
      59,
      59,
    ).subtract(const Duration(days: 5));

    return [
      PromotionCampaign(
        id: 'promo_seed_1',
        code: 'PRM000000001',
        name: 'مجلة عروض الشهر — مهرجان التوفير',
        notes: 'مجلة العروض الأساسية لفروع التجزئة شاملة عروض الكميات والأساسيات',
        startDate: activeStart,
        endDate: activeEnd,
        isDraft: false,
        isEnabled: true,
        priority: 10,
        items: activeItems,
        createdAt: activeStart,
        updatedAt: now.subtract(const Duration(hours: 6)),
        createdBy: 'طارق إبراهيم',
      ),
      PromotionCampaign(
        id: 'promo_seed_2',
        code: 'PRM000000002',
        name: 'عروض نهاية الأسبوع الطازجة',
        notes: 'تخفيضات عطلة نهاية الأسبوع على الألبان والزيوت',
        startDate: scheduledStart,
        endDate: scheduledEnd,
        isDraft: false,
        isEnabled: true,
        priority: 5,
        items: scheduledItems,
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(hours: 12)),
        createdBy: 'طارق إبراهيم',
      ),
      PromotionCampaign(
        id: 'promo_seed_3',
        code: 'PRM000000003',
        name: 'مجلة الافتتاح الموسمية',
        notes: 'حملة ترويجية منتهية للأرشيف والمقارنة',
        startDate: expiredStart,
        endDate: expiredEnd,
        isDraft: false,
        isEnabled: true,
        priority: 0,
        items: expiredItems,
        createdAt: expiredStart,
        updatedAt: expiredEnd,
        createdBy: 'طارق إبراهيم',
      ),
    ];
  }

  String _nextCode() {
    var maxNum = 0;
    for (final c in state) {
      final raw = c.code.replaceAll(RegExp(r'[^0-9]'), '');
      final parsed = int.tryParse(raw) ?? 0;
      if (parsed > maxNum) maxNum = parsed;
    }
    final nextNum = maxNum + 1;
    if (nextNum >= _seq) _seq = nextNum + 1;
    return 'PRM${nextNum.toString().padLeft(9, '0')}';
  }

  String nextItemId() =>
      'pi_${DateTime.now().microsecondsSinceEpoch}_${++_itemSeq}';

  String _currentActorName() =>
      ref.read(authControllerProvider).currentUser?.fullName ?? 'طارق إبراهيم';

  PromotionCampaign? byId(String? id) {
    if (id == null) return null;
    for (final c in state) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Creates or updates a draft promotional campaign and appends an audit event.
  PromotionCampaign saveDraft(PromotionCampaign campaign) {
    final existing = byId(campaign.id);
    final now = DateTime.now();
    final saved = campaign.copyWith(
      id: existing?.id ??
          (campaign.id.isNotEmpty
              ? campaign.id
              : 'promo_${now.microsecondsSinceEpoch}'),
      code: campaign.code.isEmpty ? _nextCode() : campaign.code,
      isDraft: true,
      updatedAt: now,
      createdAt: existing?.createdAt ?? now,
      createdBy: existing?.createdBy ?? _currentActorName(),
    );

    if (existing != null) {
      state = [
        for (final c in state)
          if (c.id == saved.id) saved else c,
      ];
    } else {
      state = [saved, ...state];
    }

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.promotions,
          action: existing == null ? AuditAction.created : AuditAction.updated,
          severity: saved.belowCostCount > 0
              ? AuditSeverity.warning
              : AuditSeverity.info,
          entityType: 'promotion_campaign',
          entityId: saved.id,
          entityCode: saved.code,
          entityTitle: saved.name,
          summaryAr: existing == null
              ? 'حفظ مسودة مجلة عروض جديدة ${saved.code} (${saved.items.length} صنف)'
              : 'تحديث مسودة مجلة العروض ${saved.code} (${saved.items.length} صنف)',
          diffs: _buildCampaignDiffs(existing, saved),
        );

    return saved;
  }

  /// Publishes/activates a promotional campaign (`isDraft = false`) and appends
  /// an audit event (marking critical/warning if items are below cost).
  /// Rejects campaigns containing any item with `promoPrice <= 0` or
  /// `promoPrice >= regularPrice`.
  PromotionCampaign publishCampaign(PromotionCampaign campaign) {
    final invalidItems = campaign.items
        .where((i) => i.promoPrice <= 0 || i.isPriceNotDiscounted)
        .toList();
    if (invalidItems.isNotEmpty) {
      throw ArgumentError(
        'لا يمكن اعتماد الحملة: ${invalidItems.first.productName} بسعر عرض غير مخفض (${invalidItems.first.promoPrice.toStringAsFixed(2)} من ${invalidItems.first.regularPrice.toStringAsFixed(2)})',
      );
    }
    final existing = byId(campaign.id);
    final now = DateTime.now();
    final saved = campaign.copyWith(
      id: existing?.id ??
          (campaign.id.isNotEmpty
              ? campaign.id
              : 'promo_${now.microsecondsSinceEpoch}'),
      code: campaign.code.isEmpty ? _nextCode() : campaign.code,
      isDraft: false,
      updatedAt: now,
      createdAt: existing?.createdAt ?? now,
      createdBy: existing?.createdBy ?? _currentActorName(),
    );

    if (existing != null) {
      state = [
        for (final c in state)
          if (c.id == saved.id) saved else c,
      ];
    } else {
      state = [saved, ...state];
    }

    final belowCount = saved.belowCostCount;
    final resolvedStatus = saved.statusAt(now);
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.promotions,
          action: existing == null || existing.isDraft
              ? AuditAction.statusChanged
              : AuditAction.updated,
          severity: belowCount > 0 ? AuditSeverity.warning : AuditSeverity.info,
          entityType: 'promotion_campaign',
          entityId: saved.id,
          entityCode: saved.code,
          entityTitle: saved.name,
          summaryAr:
              'اعتماد ونشر مجلة العروض ${saved.code} (${resolvedStatus.labelAr}) بعدد ${saved.items.length} صنف${belowCount > 0 ? " — تنبيه: $belowCount صنف أقل من التكلفة" : ""}',
          diffs: _buildCampaignDiffs(existing, saved),
        );

    return saved;
  }

  /// Toggles `isEnabled` instantaneously to pause or resume a campaign.
  PromotionCampaign? toggleCampaignEnabled(String id) {
    final existing = byId(id);
    if (existing == null) return null;
    final now = DateTime.now();
    final next = existing.copyWith(
      isEnabled: !existing.isEnabled,
      updatedAt: now,
    );
    state = [
      for (final c in state)
        if (c.id == id) next else c,
    ];

    final oldStatus = existing.statusAt(now).labelAr;
    final newStatus = next.statusAt(now).labelAr;
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.promotions,
          action: AuditAction.statusChanged,
          severity: AuditSeverity.info,
          entityType: 'promotion_campaign',
          entityId: next.id,
          entityCode: next.code,
          entityTitle: next.name,
          summaryAr: next.isEnabled
              ? 'تشغيل واستئناف مجلة العروض ${next.code} ($newStatus)'
              : 'إيقاف مجلة العروض ${next.code} مؤقتاً',
          diffs: [
            AuditFieldDiff(
              fieldKey: 'status',
              fieldLabelAr: 'الحالة',
              oldValue: oldStatus,
              newValue: newStatus,
            ),
          ],
        );

    return next;
  }

  /// Duplicates an existing campaign into a fresh draft starting today.
  PromotionCampaign? duplicateCampaign(String sourceId) {
    final source = byId(sourceId);
    if (source == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final duration = source.endDate.difference(source.startDate);
    final nextStart = today;
    final nextEnd = today.add(
      duration.inDays <= 0 ? const Duration(days: 7) : duration,
    );
    final code = _nextCode();
    final copy = PromotionCampaign(
      id: 'promo_${now.microsecondsSinceEpoch}',
      code: code,
      name: '${source.name} (نسخة)',
      notes: source.notes,
      startDate: nextStart,
      endDate: DateTime(nextEnd.year, nextEnd.month, nextEnd.day, 23, 59, 59),
      isDraft: true,
      isEnabled: true,
      priority: source.priority,
      items: [
        for (final item in source.items) item.copyWith(id: nextItemId()),
      ],
      createdAt: now,
      updatedAt: now,
      createdBy: _currentActorName(),
    );
    state = [copy, ...state];

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.promotions,
          action: AuditAction.created,
          severity: AuditSeverity.info,
          entityType: 'promotion_campaign',
          entityId: copy.id,
          entityCode: copy.code,
          entityTitle: copy.name,
          summaryAr: 'نسخ مجلة العروض ${source.code} إلى مسودة جديدة ${copy.code}',
        );

    return copy;
  }

  /// Deletes a draft campaign (`isDraft == true` only). Returns true on success.
  bool deleteDraft(String id) {
    final existing = byId(id);
    if (existing == null || !existing.isDraft) return false;
    state = state.where((c) => c.id != id).toList();

    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.promotions,
          action: AuditAction.deleted,
          severity: AuditSeverity.warning,
          entityType: 'promotion_campaign',
          entityId: existing.id,
          entityCode: existing.code,
          entityTitle: existing.name,
          summaryAr: 'حذف مسودة مجلة العروض ${existing.code} (${existing.name})',
        );

    return true;
  }

  List<AuditFieldDiff> _buildCampaignDiffs(
    PromotionCampaign? oldC,
    PromotionCampaign newC,
  ) {
    if (oldC == null) {
      return [
        AuditFieldDiff(
          fieldKey: 'itemsCount',
          fieldLabelAr: 'عدد الأصناف',
          oldValue: '0',
          newValue: '${newC.items.length}',
        ),
        AuditFieldDiff(
          fieldKey: 'avgDiscount',
          fieldLabelAr: 'متوسط الخصم',
          oldValue: '0%',
          newValue: '${newC.averageDiscountPercent.toStringAsFixed(1)}%',
          isSensitive: true,
        ),
      ];
    }
    final diffs = <AuditFieldDiff>[];
    if (oldC.name != newC.name) {
      diffs.add(
        AuditFieldDiff(
          fieldKey: 'name',
          fieldLabelAr: 'اسم الحملة',
          oldValue: oldC.name,
          newValue: newC.name,
        ),
      );
    }
    if (oldC.isDraft != newC.isDraft || oldC.isEnabled != newC.isEnabled) {
      final now = DateTime.now();
      diffs.add(
        AuditFieldDiff(
          fieldKey: 'status',
          fieldLabelAr: 'الحالة',
          oldValue: oldC.statusAt(now).labelAr,
          newValue: newC.statusAt(now).labelAr,
        ),
      );
    }
    if (oldC.items.length != newC.items.length) {
      diffs.add(
        AuditFieldDiff(
          fieldKey: 'itemsCount',
          fieldLabelAr: 'عدد الأصناف',
          oldValue: '${oldC.items.length}',
          newValue: '${newC.items.length}',
        ),
      );
    }
    if ((oldC.averageDiscountPercent - newC.averageDiscountPercent).abs() >
        0.05) {
      diffs.add(
        AuditFieldDiff(
          fieldKey: 'avgDiscount',
          fieldLabelAr: 'متوسط الخصم',
          oldValue: '${oldC.averageDiscountPercent.toStringAsFixed(1)}%',
          newValue: '${newC.averageDiscountPercent.toStringAsFixed(1)}%',
          isSensitive: true,
        ),
      );
    }
    return diffs;
  }
}

final promotionsProvider =
    NotifierProvider<PromotionsNotifier, List<PromotionCampaign>>(
  PromotionsNotifier.new,
);

/// Derived map of all currently active promotional product offers keyed by `productId`.
final activeProductOffersProvider =
    Provider<Map<String, ActiveProductOffer>>((ref) {
  final campaigns = ref.watch(promotionsProvider);
  return PromotionPricingEngine.resolveActiveOffersMap(campaigns);
});
