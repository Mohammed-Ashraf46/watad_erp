import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../audit/utils/audit_diff_engine.dart';
import '../../master_data/models/master_data_models.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../models/goods_receipt_models.dart';
import '../models/purchase_invoice_models.dart';
import '../models/purchase_order_models.dart';
import '../utils/purchase_order_utils.dart';

enum PurchaseOrderFilterTab {
  all('الكل'),
  draft('مسودة'),
  sent('مرسل للمورد'),
  partiallyReceived('استلام جزئي'),
  overdue('متأخر'),
  received('مكتمل'),
  closedOrCancelled('مغلق / ملغي');

  const PurchaseOrderFilterTab(this.labelAr);
  final String labelAr;
}

enum PurchaseOrderDatePreset {
  all('كل التواريخ'),
  today('اليوم'),
  last7Days('آخر 7 أيام'),
  thisMonth('هذا الشهر'),
  custom('فترة مخصصة');

  const PurchaseOrderDatePreset(this.labelAr);
  final String labelAr;
}

enum PurchaseOrderSortOption {
  newest('الأحدث أولاً'),
  highestValue('الأعلى قيمة'),
  nearestDelivery('الأقرب تسليماً'),
  overdueFirst('المتأخر أولاً');

  const PurchaseOrderSortOption(this.labelAr);
  final String labelAr;
}

@immutable
class PurchaseOrdersState {
  const PurchaseOrdersState({
    required this.orders,
    required this.nextSequenceNumber,
  });

  final List<PurchaseOrder> orders;
  final int nextSequenceNumber;

  PurchaseOrder? byId(String? id) {
    if (id == null) return null;
    for (final po in orders) {
      if (po.id == id) return po;
    }
    return null;
  }

  PurchaseOrdersState copyWith({
    List<PurchaseOrder>? orders,
    int? nextSequenceNumber,
  }) {
    return PurchaseOrdersState(
      orders: orders ?? this.orders,
      nextSequenceNumber: nextSequenceNumber ?? this.nextSequenceNumber,
    );
  }
}

class PurchaseOrdersNotifier extends Notifier<PurchaseOrdersState> {
  @override
  PurchaseOrdersState build() {
    final partners = ref.read(partnersProvider);
    final products = ref.read(productsProvider).products;
    final warehouses = ref.read(warehousesProvider);

    final suppliers = partners.where((p) => p.isSupplier).toList();
    WatadPartner supAt(int idx) =>
        suppliers.isNotEmpty ? suppliers[idx % suppliers.length] : _fallbackSup();

    WatadProduct prodAt(int idx) =>
        products.isNotEmpty ? products[idx % products.length] : _fallbackProd();

    WatadWarehouse whById(String id) {
      for (final w in warehouses) {
        if (w.id == id) return w;
      }
      return warehouses.isNotEmpty
          ? warehouses.first
          : const WatadWarehouse(
              id: 'wh_2',
              code: 'WH-02',
              name: 'المخزن الرئيسي الجاف',
              type: WatadWarehouseType.mainStorage,
              managerName: 'مصطفى عادل',
              isDefaultPurchase: true,
            );
    }

    final mainWh = whById('wh_2');
    final coldWh = whById('wh_3');
    final salesWh = whById('wh_1');

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 10, 0);

    PurchaseOrderLine lineFromProduct(
      String lineId,
      WatadProduct p, {
      required double orderedQty,
      double bonusQty = 0,
      double receivedQty = 0,
      double receivedBonusQty = 0,
      double? unitCostOverride,
      double lineDiscountPercent = 0,
      double taxPercent = 14,
      String? unitLabelOverride,
      String? lineNote,
    }) {
      final pu = p.units.cast<ProductUnitConfig?>().firstWhere(
            (u) => u != null && u.isDefaultPurchase,
            orElse: () => p.baseUnit,
          )!;
      final factor = pu.conversionFactor;
      final lastSnapshot = p.lastNetCost * factor;
      final baseBarcode = pu.barcodes.isNotEmpty
          ? pu.barcodes.first.barcode
          : (p.baseUnit.barcodes.isNotEmpty
              ? p.baseUnit.barcodes.first.barcode
              : null);
      return PurchaseOrderLine(
        lineId: lineId,
        productId: p.id,
        productCode: p.itemCode,
        productName: p.nameAr,
        primaryBarcode: baseBarcode,
        unitId: pu.unitId,
        unitName: unitLabelOverride ??
            (factor > 1 ? 'كرتونة × ${factor.toStringAsFixed(0)}' : 'قطعة'),
        conversionFactor: factor,
        orderedQty: orderedQty,
        bonusQty: bonusQty,
        receivedQty: receivedQty,
        receivedBonusQty: receivedBonusQty,
        unitCost: unitCostOverride ?? lastSnapshot,
        lastNetCostSnapshot: lastSnapshot,
        sellingPrice: p.baseUnit.salePrice,
        catalogSellingPriceSnapshot: p.baseUnit.salePrice,
        lineDiscountPercent: lineDiscountPercent,
        taxPercent: taxPercent,
        lineNote: lineNote,
      );
    }

    final s1 = supAt(0); // شيبسي مصر
    final s2 = supAt(1); // جهينة
    final s3 = supAt(2); // أرما (كريستال)
    final s4 = supAt(3); // الضحى
    final s5 = supAt(4); // العربي جروب
    final s6 = supAt(6); // الفتح (dual)

    final p1 = prodAt(0);
    final p2 = prodAt(1);
    final p3 = prodAt(2);
    final p4 = prodAt(3);
    final p5 = prodAt(4);
    final p6 = prodAt(5);

    final seeded = <PurchaseOrder>[
      // 1. Completed / Received with linked invoice
      PurchaseOrder(
        id: 'po_1',
        sequenceNumber: 1,
        supplierId: s1.id,
        supplierCodeSnapshot: s1.code,
        supplierNameSnapshot: s1.nameAr,
        repNameSnapshot: s1.primaryContact?.name ?? 'أحمد محمود',
        repPhoneSnapshot: s1.primaryContact?.phone ?? s1.phone,
        warehouseId: mainWh.id,
        warehouseNameSnapshot: mainWh.name,
        orderDate: today.subtract(const Duration(days: 9)),
        expectedDeliveryDate: today.subtract(const Duration(days: 7)),
        status: PurchaseOrderStatus.received,
        paymentTermsLabel: 'آجل 30 يوم',
        linkedInvoiceCodes: const ['PI000000004'],
        notes: 'توريد أسبوعي كامل للسناكس — تم الاستلام والفحص.',
        lines: [
          lineFromProduct(
            'pol_1_1',
            p1,
            orderedQty: 40,
            bonusQty: 4,
            receivedQty: 40,
            receivedBonusQty: 4,
            lineDiscountPercent: 2.0,
          ),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 9)),
            actionLabel: 'إنشاء وإرسال الأمر',
            actorName: 'طارق إبراهيم',
          ),
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 7)),
            actionLabel: 'استلام كامل وتحويل لفاتورة PI000000004',
            actorName: 'مصطفى عادل',
          ),
        ],
      ),
      // 2. Partially Received (60%, bonus + price increase +6.5%)
      PurchaseOrder(
        id: 'po_2',
        sequenceNumber: 2,
        supplierId: s3.id,
        supplierCodeSnapshot: s3.code,
        supplierNameSnapshot: s3.nameAr,
        repNameSnapshot: s3.primaryContact?.name ?? 'تامر إبراهيم',
        repPhoneSnapshot: s3.primaryContact?.phone ?? s3.phone,
        warehouseId: mainWh.id,
        warehouseNameSnapshot: mainWh.name,
        orderDate: today.subtract(const Duration(days: 4)),
        expectedDeliveryDate: today.add(const Duration(days: 1)),
        status: PurchaseOrderStatus.partiallyReceived,
        priority: PurchaseOrderPriority.urgent,
        paymentTermsLabel: 'آجل 30 يوم',
        notes: 'تم استلام الدفعة الأولى وجاري توريد باقي الكراتين.',
        lines: [
          lineFromProduct(
            'pol_2_1',
            p3,
            orderedQty: 50,
            bonusQty: 5,
            receivedQty: 30,
            receivedBonusQty: 3,
            unitCostOverride: (p3.lastNetCost * p3.baseUnit.conversionFactor) *
                1.065, // +6.5% price increase alert
            lineDiscountPercent: 2.5,
          ),
          lineFromProduct(
            'pol_2_2',
            p4,
            orderedQty: 25,
            receivedQty: 15,
            lineDiscountPercent: 1.5,
          ),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 4)),
            actionLabel: 'اعتماد وإرسال للمورد',
            actorName: 'طارق إبراهيم',
          ),
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 1)),
            actionLabel: 'استلام جزئي (دفعة 1)',
            actorName: 'مصطفى عادل',
          ),
        ],
      ),
      // 3. Sent & OVERDUE by 3 days
      PurchaseOrder(
        id: 'po_3',
        sequenceNumber: 3,
        supplierId: s2.id,
        supplierCodeSnapshot: s2.code,
        supplierNameSnapshot: s2.nameAr,
        repNameSnapshot: s2.primaryContact?.name ?? 'محمد سامي',
        repPhoneSnapshot: s2.primaryContact?.phone ?? s2.phone,
        warehouseId: coldWh.id,
        warehouseNameSnapshot: coldWh.name,
        orderDate: today.subtract(const Duration(days: 5)),
        expectedDeliveryDate: today.subtract(const Duration(days: 3)),
        status: PurchaseOrderStatus.sent,
        priority: PurchaseOrderPriority.urgent,
        source: PurchaseOrderSource.autoShortages,
        paymentTermsLabel: 'آجل 14 يوم',
        notes: 'تأخر المندوب بسبب صيانة خط الإنتاج — متابعة عاجلة.',
        lines: [
          lineFromProduct('pol_3_1', p2, orderedQty: 35, bonusQty: 3),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 5)),
            actionLabel: 'إنشاء تلقائي من شاشة النواقص وإرسال',
            actorName: 'طارق إبراهيم',
          ),
        ],
      ),
      // 4. Sent & OVERDUE by 2 days
      PurchaseOrder(
        id: 'po_4',
        sequenceNumber: 4,
        supplierId: s4.id,
        supplierCodeSnapshot: s4.code,
        supplierNameSnapshot: s4.nameAr,
        repNameSnapshot: s4.primaryContact?.name ?? 'حسام الدين',
        repPhoneSnapshot: s4.primaryContact?.phone ?? s4.phone,
        warehouseId: mainWh.id,
        warehouseNameSnapshot: mainWh.name,
        orderDate: today.subtract(const Duration(days: 4)),
        expectedDeliveryDate: today.subtract(const Duration(days: 2)),
        status: PurchaseOrderStatus.sent,
        paymentTermsLabel: 'آجل 21 يوم',
        lines: [
          lineFromProduct('pol_4_1', p4, orderedQty: 60),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 4)),
            actionLabel: 'اعتماد وإرسال للمورد',
            actorName: 'طارق إبراهيم',
          ),
        ],
      ),
      // 5. Partially Received (75%)
      PurchaseOrder(
        id: 'po_5',
        sequenceNumber: 5,
        supplierId: s6.id,
        supplierCodeSnapshot: s6.code,
        supplierNameSnapshot: s6.nameAr,
        repNameSnapshot: s6.primaryContact?.name ?? 'الحاج فتحي السيد',
        repPhoneSnapshot: s6.primaryContact?.phone ?? s6.phone,
        warehouseId: coldWh.id,
        warehouseNameSnapshot: coldWh.name,
        orderDate: today.subtract(const Duration(days: 3)),
        expectedDeliveryDate: today.add(const Duration(days: 1)),
        status: PurchaseOrderStatus.partiallyReceived,
        paymentTermsLabel: 'آجل 15 يوم',
        lines: [
          lineFromProduct(
            'pol_5_1',
            p6,
            orderedQty: 20,
            receivedQty: 15,
            taxPercent: 0,
          ),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 3)),
            actionLabel: 'اعتماد وإرسال للمورد',
            actorName: 'طارق إبراهيم',
          ),
        ],
      ),
      // 6. Closed Short (80% delivered, manager closed remaining)
      PurchaseOrder(
        id: 'po_6',
        sequenceNumber: 6,
        supplierId: s5.id,
        supplierCodeSnapshot: s5.code,
        supplierNameSnapshot: s5.nameAr,
        repNameSnapshot: s5.primaryContact?.name ?? 'وليد عبد الرحمن',
        repPhoneSnapshot: s5.primaryContact?.phone ?? s5.phone,
        warehouseId: salesWh.id,
        warehouseNameSnapshot: salesWh.name,
        orderDate: today.subtract(const Duration(days: 12)),
        expectedDeliveryDate: today.subtract(const Duration(days: 8)),
        status: PurchaseOrderStatus.closedShort,
        paymentTermsLabel: 'آجل 45 يوم',
        notes: 'نفاد الكمية المتبقية لدى المصنع — تم إغلاق الأمر.',
        lines: [
          lineFromProduct(
            'pol_6_1',
            p5,
            orderedQty: 10,
            receivedQty: 8,
            lineDiscountPercent: 2.0,
          ),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 12)),
            actionLabel: 'إرسال للمورد',
            actorName: 'طارق إبراهيم',
          ),
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 8)),
            actionLabel: 'إغلاق بعجز',
            actorName: 'طارق إبراهيم',
            note: 'نفاد الكمية المتبقية لدى المصنع',
          ),
        ],
      ),
      // 7. Sent On-Time (due in 2 days)
      PurchaseOrder(
        id: 'po_7',
        sequenceNumber: 7,
        supplierId: s1.id,
        supplierCodeSnapshot: s1.code,
        supplierNameSnapshot: s1.nameAr,
        repNameSnapshot: s1.primaryContact?.name ?? 'أحمد محمود',
        repPhoneSnapshot: s1.primaryContact?.phone ?? s1.phone,
        warehouseId: mainWh.id,
        warehouseNameSnapshot: mainWh.name,
        orderDate: today.subtract(const Duration(days: 1)),
        status: PurchaseOrderStatus.sent,
        source: PurchaseOrderSource.duplicated,
        paymentTermsLabel: 'آجل 30 يوم',
        lines: [
          lineFromProduct(
            'pol_7_1',
            p1,
            orderedQty: 30,
            bonusQty: 2,
            unitCostOverride:
                (p1.lastNetCost * p1.baseUnit.conversionFactor) * 1.045,
          ),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 1)),
            actionLabel: 'تكرار وإرسال للمورد',
            actorName: 'طارق إبراهيم',
          ),
        ],
      ),
      // 8. Draft (weekly dairy draft)
      PurchaseOrder(
        id: 'po_8',
        sequenceNumber: 8,
        supplierId: s2.id,
        supplierCodeSnapshot: s2.code,
        supplierNameSnapshot: s2.nameAr,
        repNameSnapshot: s2.primaryContact?.name ?? 'محمد سامي',
        repPhoneSnapshot: s2.primaryContact?.phone ?? s2.phone,
        warehouseId: coldWh.id,
        warehouseNameSnapshot: coldWh.name,
        orderDate: today,
        expectedDeliveryDate: today.add(const Duration(days: 1)),
        status: PurchaseOrderStatus.draft,
        paymentTermsLabel: 'آجل 14 يوم',
        notes: 'مسودة طلبية الألبان والعصائر لنهاية الأسبوع.',
        lines: [
          lineFromProduct('pol_8_1', p2, orderedQty: 25, bonusQty: 2),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today,
            actionLabel: 'إنشاء مسودة',
            actorName: 'طارق إبراهيم',
          ),
        ],
      ),
      // 9. Draft Urgent (shortages draft)
      PurchaseOrder(
        id: 'po_9',
        sequenceNumber: 9,
        supplierId: s3.id,
        supplierCodeSnapshot: s3.code,
        supplierNameSnapshot: s3.nameAr,
        repNameSnapshot: s3.primaryContact?.name ?? 'تامر إبراهيم',
        repPhoneSnapshot: s3.primaryContact?.phone ?? s3.phone,
        warehouseId: mainWh.id,
        warehouseNameSnapshot: mainWh.name,
        orderDate: today,
        expectedDeliveryDate: today.add(const Duration(days: 2)),
        status: PurchaseOrderStatus.draft,
        priority: PurchaseOrderPriority.urgent,
        source: PurchaseOrderSource.autoShortages,
        paymentTermsLabel: 'آجل 30 يوم',
        lines: [
          lineFromProduct('pol_9_1', p3, orderedQty: 20),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today,
            actionLabel: 'مسودة سحب نواقص',
            actorName: 'طارق إبراهيم',
          ),
        ],
      ),
      // 10. Received completed
      PurchaseOrder(
        id: 'po_10',
        sequenceNumber: 10,
        supplierId: s4.id,
        supplierCodeSnapshot: s4.code,
        supplierNameSnapshot: s4.nameAr,
        repNameSnapshot: s4.primaryContact?.name ?? 'حسام الدين',
        repPhoneSnapshot: s4.primaryContact?.phone ?? s4.phone,
        warehouseId: mainWh.id,
        warehouseNameSnapshot: mainWh.name,
        orderDate: today.subtract(const Duration(days: 15)),
        expectedDeliveryDate: today.subtract(const Duration(days: 13)),
        status: PurchaseOrderStatus.received,
        paymentTermsLabel: 'آجل 21 يوم',
        linkedInvoiceCodes: const ['PI000000001'],
        lines: [
          lineFromProduct('pol_10_1', p4, orderedQty: 45, receivedQty: 45),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 13)),
            actionLabel: 'استلام كامل',
            actorName: 'مصطفى عادل',
          ),
        ],
      ),
      // 11. Cancelled
      PurchaseOrder(
        id: 'po_11',
        sequenceNumber: 11,
        supplierId: s5.id,
        supplierCodeSnapshot: s5.code,
        supplierNameSnapshot: s5.nameAr,
        repNameSnapshot: s5.primaryContact?.name ?? 'وليد عبد الرحمن',
        repPhoneSnapshot: s5.primaryContact?.phone ?? s5.phone,
        warehouseId: salesWh.id,
        warehouseNameSnapshot: salesWh.name,
        orderDate: today.subtract(const Duration(days: 6)),
        expectedDeliveryDate: today.subtract(const Duration(days: 3)),
        status: PurchaseOrderStatus.cancelled,
        paymentTermsLabel: 'آجل 45 يوم',
        notes: 'تم الإلغاء لتعديل الموديل المطلوب.',
        lines: [
          lineFromProduct('pol_11_1', p5, orderedQty: 4),
        ],
        auditLog: [
          PurchaseOrderAuditEntry(
            timestamp: today.subtract(const Duration(days: 5)),
            actionLabel: 'إلغاء الأمر',
            actorName: 'طارق إبراهيم',
            note: 'تعديل الموديل المطلوب',
          ),
        ],
      ),
    ];

    return PurchaseOrdersState(
      orders: seeded,
      nextSequenceNumber: 12,
    );
  }

  static WatadPartner _fallbackSup() => WatadPartner(
        id: 'prt_sup_1',
        code: '20001',
        role: PartnerRole.supplier,
        nameAr: 'شيبسي مصر للصناعات الغذائية',
        updatedAt: DateTime(2026, 11, 1),
      );

  static WatadProduct _fallbackProd() => WatadProduct(
        id: 'prod_1',
        itemCode: '10001',
        nameAr: 'شيبسي عائلي 100 جم',
        type: WatadProductType.standard,
        categoryId: 'cat_0101',
        averageCost: 11.2,
        lastNetCost: 11.5,
        lastOrderCost: 11.5,
        standardCost: 11.0,
        units: const [
          ProductUnitConfig(
            id: 'pu_1',
            unitId: 'uom_1',
            conversionFactor: 1,
            isBaseUnit: true,
            isDefaultPurchase: true,
            salePrice: 15,
          ),
        ],
        updatedAt: DateTime(2026, 11, 1),
      );

  int generateNextSequenceNumber() => state.nextSequenceNumber;

  String peekNextCode() => PurchaseOrder.formatCode(state.nextSequenceNumber);

  PurchaseOrder createOrder(PurchaseOrder po) {
    final seq = state.nextSequenceNumber;
    final created = po.copyWith(
      id: po.id.isEmpty ? 'po_$seq' : po.id,
      sequenceNumber: seq,
      auditLog: [
        ...po.auditLog,
        PurchaseOrderAuditEntry(
          timestamp: DateTime.now(),
          actionLabel: 'إنشاء أمر الشراء',
          actorName: po.createdBy,
        ),
      ],
    );
    state = state.copyWith(
      orders: [created, ...state.orders],
      nextSequenceNumber: seq + 1,
    );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: created.status == PurchaseOrderStatus.sent
              ? AuditAction.approved
              : AuditAction.created,
          severity: AuditSeverity.info,
          entityType: 'purchase_order',
          entityId: created.id,
          entityCode: created.code,
          entityTitle: 'أمر شراء ${created.code} - ${created.supplierNameSnapshot}',
          summaryAr: created.status == PurchaseOrderStatus.sent
              ? 'إنشاء واعتماد أمر شراء جديد للمورد ${created.supplierNameSnapshot}'
              : 'إنشاء مسودة أمر شراء جديدة للمورد ${created.supplierNameSnapshot}',
        );
    return created;
  }

  void updateOrder(PurchaseOrder updated) {
    final before = state.byId(updated.id);
    state = state.copyWith(
      orders: [
        for (final po in state.orders)
          if (po.id == updated.id) updated else po,
      ],
    );
    if (before != null) {
      final diffs = AuditDiffEngine.diffPurchaseOrder(before, updated);
      if (diffs.isNotEmpty) {
        final hasStatusOrDiscount = diffs.any(
          (d) =>
              d.fieldKey == 'status' ||
              d.fieldKey == 'headerDiscountAmount' ||
              d.fieldKey == 'netTotal',
        );
        ref.read(auditLogProvider.notifier).record(
              module: AuditModule.purchasing,
              action: AuditAction.updated,
              severity:
                  hasStatusOrDiscount ? AuditSeverity.warning : AuditSeverity.info,
              entityType: 'purchase_order',
              entityId: updated.id,
              entityCode: updated.code,
              entityTitle:
                  'أمر شراء ${updated.code} - ${updated.supplierNameSnapshot}',
              summaryAr: 'تعديل بيانات وبنود أمر الشراء ${updated.code}',
              diffs: diffs,
            );
      }
    }
  }

  void transitionStatus(
    String id,
    PurchaseOrderStatus newStatus, {
    String? reason,
  }) {
    final before = state.byId(id);
    final entry = PurchaseOrderAuditEntry(
      timestamp: DateTime.now(),
      actionLabel: 'تغيير الحالة إلى: ${newStatus.labelAr}',
      actorName: 'طارق إبراهيم',
      note: reason,
    );
    state = state.copyWith(
      orders: [
        for (final po in state.orders)
          if (po.id == id)
            po.copyWith(
              status: newStatus,
              notes: (reason != null && reason.trim().isNotEmpty)
                  ? (po.notes.isEmpty ? reason.trim() : '${po.notes}\n${reason.trim()}')
                  : po.notes,
              auditLog: [...po.auditLog, entry],
            )
          else
            po,
      ],
    );
    if (before != null) {
      final after = state.byId(id);
      final action = switch (newStatus) {
        PurchaseOrderStatus.sent => AuditAction.approved,
        PurchaseOrderStatus.cancelled => AuditAction.cancelled,
        _ => AuditAction.statusChanged,
      };
      final severity = newStatus == PurchaseOrderStatus.cancelled
          ? AuditSeverity.critical
          : AuditSeverity.info;
      ref.read(auditLogProvider.notifier).record(
            module: AuditModule.purchasing,
            action: action,
            severity: severity,
            entityType: 'purchase_order',
            entityId: before.id,
            entityCode: before.code,
            entityTitle:
                'أمر شراء ${before.code} - ${before.supplierNameSnapshot}',
            summaryAr: 'تغيير حالة أمر الشراء إلى: ${newStatus.labelAr}',
            diffs: after != null
                ? AuditDiffEngine.diffPurchaseOrder(before, after)
                : const [],
            note: reason,
          );
    }
  }

  void closeShort(String id, {String? reason}) {
    final target = state.byId(id);
    if (target == null) return;
    if (target.status != PurchaseOrderStatus.partiallyReceived &&
        target.status != PurchaseOrderStatus.sent) {
      return;
    }
    final entry = PurchaseOrderAuditEntry(
      timestamp: DateTime.now(),
      actionLabel: 'إغلاق بعجز',
      actorName: 'طارق إبراهيم',
      note: reason,
    );
    state = state.copyWith(
      orders: [
        for (final po in state.orders)
          if (po.id == id)
            po.copyWith(
              status: PurchaseOrderStatus.closedShort,
              notes: (reason != null && reason.trim().isNotEmpty)
                  ? reason.trim()
                  : po.notes,
              auditLog: [...po.auditLog, entry],
            )
          else
            po,
      ],
    );
    final after = state.byId(id);
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.statusChanged,
          severity: AuditSeverity.warning,
          entityType: 'purchase_order',
          entityId: target.id,
          entityCode: target.code,
          entityTitle:
              'أمر شراء ${target.code} - ${target.supplierNameSnapshot}',
          summaryAr: 'إغلاق أمر الشراء بعجز كمية (Close Short)',
          diffs: after != null
              ? AuditDiffEngine.diffPurchaseOrder(target, after)
              : const [],
          note: reason,
        );
  }

  PurchaseOrder? duplicateOrder(String id) {
    final source = state.byId(id);
    if (source == null) return null;
    final seq = state.nextSequenceNumber;
    final now = DateTime.now();
    final resetLines = [
      for (var i = 0; i < source.lines.length; i++)
        source.lines[i].copyWith(
          lineId: 'pol_${seq}_${i + 1}',
          receivedQty: 0,
          receivedBonusQty: 0,
        ),
    ];
    final dup = source.copyWith(
      id: 'po_$seq',
      sequenceNumber: seq,
      orderDate: now,
      clearExpectedDeliveryDate: true,
      status: PurchaseOrderStatus.draft,
      source: PurchaseOrderSource.duplicated,
      lines: resetLines,
      linkedInvoiceCodes: const [],
      auditLog: [
        PurchaseOrderAuditEntry(
          timestamp: now,
          actionLabel: 'تكرار من الأمر ${source.code}',
          actorName: 'طارق إبراهيم',
        ),
      ],
    );
    state = state.copyWith(
      orders: [dup, ...state.orders],
      nextSequenceNumber: seq + 1,
    );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.created,
          severity: AuditSeverity.info,
          entityType: 'purchase_order',
          entityId: dup.id,
          entityCode: dup.code,
          entityTitle: 'أمر شراء ${dup.code} - ${dup.supplierNameSnapshot}',
          summaryAr: 'تكرار أمر شراء جديد من الأمر ${source.code}',
        );
    return dup;
  }

  bool deleteDraft(String id) {
    final target = state.byId(id);
    if (target == null || target.status != PurchaseOrderStatus.draft) {
      return false;
    }
    state = state.copyWith(
      orders: state.orders.where((po) => po.id != id).toList(growable: false),
    );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.purchasing,
          action: AuditAction.deleted,
          severity: AuditSeverity.warning,
          entityType: 'purchase_order',
          entityId: target.id,
          entityCode: target.code,
          entityTitle: 'أمر شراء ${target.code} - ${target.supplierNameSnapshot}',
          summaryAr: 'حذف مسودة أمر الشراء ${target.code}',
        );
    return true;
  }

  /// Syncs received quantities, linked invoice codes, and PO status when a
  /// [PurchaseInvoice] referencing PO lines is posted.
  void applyInvoiceReceipt(PurchaseInvoice invoice) {
    final affectedPoIds = <String>{
      ...invoice.linkedPurchaseOrderIds,
      for (final l in invoice.lines)
        if (l.sourcePurchaseOrderId != null) l.sourcePurchaseOrderId!,
    };
    if (affectedPoIds.isEmpty) return;

    final now = DateTime.now();
    final updatedOrders = <PurchaseOrder>[];

    for (final po in state.orders) {
      if (!affectedPoIds.contains(po.id)) {
        updatedOrders.add(po);
        continue;
      }

      final matchingLines = invoice.lines
          .where((l) => l.sourcePurchaseOrderId == po.id)
          .toList();
      final newLines = [
        for (final poLine in po.lines)
          () {
            final invLine = matchingLines
                .cast<PurchaseInvoiceLine?>()
                .firstWhere(
                  (m) =>
                      m?.sourcePurchaseOrderLineId == poLine.lineId ||
                      m?.productId == poLine.productId,
                  orElse: () => null,
                );
            if (invLine == null) return poLine;
            return poLine.copyWith(
              receivedQty: poLine.receivedQty + invLine.receivedQty,
              receivedBonusQty: poLine.receivedBonusQty + invLine.bonusQty,
            );
          }(),
      ];

      final allComplete = newLines.isNotEmpty &&
          newLines.every((l) => l.remainingQty <= 0.0001);
      final anyReceived =
          newLines.any((l) => l.totalReceivedUnits > 0.0001);
      final nextStatus = allComplete
          ? PurchaseOrderStatus.received
          : (anyReceived ? PurchaseOrderStatus.partiallyReceived : po.status);

      final linkedCodes = po.linkedInvoiceCodes.contains(invoice.code)
          ? po.linkedInvoiceCodes
          : [...po.linkedInvoiceCodes, invoice.code];

      updatedOrders.add(
        po.copyWith(
          lines: newLines,
          status: nextStatus,
          linkedInvoiceCodes: linkedCodes,
          auditLog: [
            ...po.auditLog,
            PurchaseOrderAuditEntry(
              timestamp: now,
              actionLabel: allComplete
                  ? 'استلام كامل وتحويل لفاتورة ${invoice.code}'
                  : 'استلام جزئي بفاتورة ${invoice.code}',
              actorName: invoice.postedBy ?? invoice.createdBy,
            ),
          ],
        ),
      );
    }

    state = state.copyWith(orders: updatedOrders);
  }

  /// Syncs received quantities and PO status when a manual [GoodsReceiptNote]
  /// is posted at the warehouse door.
  void applyGrnReceipt(GoodsReceiptNote grn) {
    final affectedPoIds = <String>{
      ...grn.linkedPurchaseOrderIds,
      for (final l in grn.lines)
        if (l.sourcePurchaseOrderId != null) l.sourcePurchaseOrderId!,
    };
    if (affectedPoIds.isEmpty) return;

    final now = DateTime.now();
    final updatedOrders = <PurchaseOrder>[];

    for (final po in state.orders) {
      if (!affectedPoIds.contains(po.id)) {
        updatedOrders.add(po);
        continue;
      }

      final matchingLines =
          grn.lines.where((l) => l.sourcePurchaseOrderId == po.id).toList();
      final newLines = [
        for (final poLine in po.lines)
          () {
            final grnLine = matchingLines.cast<GoodsReceiptLine?>().firstWhere(
                  (m) =>
                      m?.sourcePurchaseOrderLineId == poLine.lineId ||
                      m?.productId == poLine.productId,
                  orElse: () => null,
                );
            if (grnLine == null) return poLine;
            return poLine.copyWith(
              receivedQty: poLine.receivedQty + grnLine.receivedQty,
              receivedBonusQty: poLine.receivedBonusQty + grnLine.bonusQty,
            );
          }(),
      ];

      final allComplete = newLines.isNotEmpty &&
          newLines.every((l) => l.remainingQty <= 0.0001);
      final anyReceived =
          newLines.any((l) => l.totalReceivedUnits > 0.0001);
      final nextStatus = allComplete
          ? PurchaseOrderStatus.received
          : (anyReceived ? PurchaseOrderStatus.partiallyReceived : po.status);

      updatedOrders.add(
        po.copyWith(
          lines: newLines,
          status: nextStatus,
          auditLog: [
            ...po.auditLog,
            PurchaseOrderAuditEntry(
              timestamp: now,
              actionLabel: allComplete
                  ? 'استلام مخزني كامل بسند ${grn.code}'
                  : 'استلام مخزني جزئي بسند ${grn.code}',
              actorName: grn.postedBy ?? grn.createdBy,
            ),
          ],
        ),
      );
    }

    state = state.copyWith(orders: updatedOrders);
  }
}

final purchaseOrdersProvider =
    NotifierProvider<PurchaseOrdersNotifier, PurchaseOrdersState>(
  PurchaseOrdersNotifier.new,
);

// ═════════════════════════════════════════════════════════════════════════════
// Filter & Sort State (Isolated from Master Orders Data)
// ═════════════════════════════════════════════════════════════════════════════

@immutable
class PurchaseOrdersFilterState {
  const PurchaseOrdersFilterState({
    this.tab = PurchaseOrderFilterTab.all,
    this.datePreset = PurchaseOrderDatePreset.all,
    this.customDateRange,
    this.supplierIdFilter,
    this.warehouseIdFilter,
    this.searchQuery = '',
    this.sortOption = PurchaseOrderSortOption.newest,
  });

  final PurchaseOrderFilterTab tab;
  final PurchaseOrderDatePreset datePreset;
  final DateTimeRange? customDateRange;
  final String? supplierIdFilter;
  final String? warehouseIdFilter;
  final String searchQuery;
  final PurchaseOrderSortOption sortOption;

  bool get hasActiveFilters =>
      tab != PurchaseOrderFilterTab.all ||
      datePreset != PurchaseOrderDatePreset.all ||
      supplierIdFilter != null ||
      warehouseIdFilter != null ||
      searchQuery.trim().isNotEmpty;

  PurchaseOrdersFilterState copyWith({
    PurchaseOrderFilterTab? tab,
    PurchaseOrderDatePreset? datePreset,
    DateTimeRange? customDateRange,
    bool clearCustomDateRange = false,
    String? supplierIdFilter,
    bool clearSupplier = false,
    String? warehouseIdFilter,
    bool clearWarehouse = false,
    String? searchQuery,
    PurchaseOrderSortOption? sortOption,
  }) {
    return PurchaseOrdersFilterState(
      tab: tab ?? this.tab,
      datePreset: datePreset ?? this.datePreset,
      customDateRange: clearCustomDateRange
          ? null
          : (customDateRange ?? this.customDateRange),
      supplierIdFilter:
          clearSupplier ? null : (supplierIdFilter ?? this.supplierIdFilter),
      warehouseIdFilter: clearWarehouse
          ? null
          : (warehouseIdFilter ?? this.warehouseIdFilter),
      searchQuery: searchQuery ?? this.searchQuery,
      sortOption: sortOption ?? this.sortOption,
    );
  }
}

class PurchaseOrdersFilterNotifier
    extends Notifier<PurchaseOrdersFilterState> {
  @override
  PurchaseOrdersFilterState build() => const PurchaseOrdersFilterState();

  void setTab(PurchaseOrderFilterTab tab) =>
      state = state.copyWith(tab: tab);

  void setDatePreset(
    PurchaseOrderDatePreset preset, {
    DateTimeRange? customRange,
  }) {
    state = state.copyWith(
      datePreset: preset,
      customDateRange: customRange,
      clearCustomDateRange: preset != PurchaseOrderDatePreset.custom,
    );
  }

  void setSupplierFilter(String? supplierId) => state = state.copyWith(
        supplierIdFilter: supplierId,
        clearSupplier: supplierId == null,
      );

  void setWarehouseFilter(String? warehouseId) => state = state.copyWith(
        warehouseIdFilter: warehouseId,
        clearWarehouse: warehouseId == null,
      );

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void setSortOption(PurchaseOrderSortOption sort) =>
      state = state.copyWith(sortOption: sort);

  void reset() => state = const PurchaseOrdersFilterState();
}

final purchaseOrdersFilterProvider =
    NotifierProvider<PurchaseOrdersFilterNotifier, PurchaseOrdersFilterState>(
  PurchaseOrdersFilterNotifier.new,
);

// ═════════════════════════════════════════════════════════════════════════════
// Derived Providers
// ═════════════════════════════════════════════════════════════════════════════

final filteredPurchaseOrdersProvider = Provider<List<PurchaseOrder>>((ref) {
  final orders = ref.watch(purchaseOrdersProvider.select((s) => s.orders));
  final f = ref.watch(purchaseOrdersFilterProvider);

  final now = DateTime.now();
  final todayStart = DateTime(now.year, now.month, now.day);

  final filtered = orders.where((po) {
    switch (f.tab) {
      case PurchaseOrderFilterTab.all:
        break;
      case PurchaseOrderFilterTab.draft:
        if (po.status != PurchaseOrderStatus.draft) return false;
      case PurchaseOrderFilterTab.sent:
        if (po.status != PurchaseOrderStatus.sent) return false;
      case PurchaseOrderFilterTab.partiallyReceived:
        if (po.status != PurchaseOrderStatus.partiallyReceived) return false;
      case PurchaseOrderFilterTab.overdue:
        if (!po.isOverdue) return false;
      case PurchaseOrderFilterTab.received:
        if (po.status != PurchaseOrderStatus.received) return false;
      case PurchaseOrderFilterTab.closedOrCancelled:
        if (po.status != PurchaseOrderStatus.closedShort &&
            po.status != PurchaseOrderStatus.cancelled) {
          return false;
        }
    }

    if (f.supplierIdFilter != null && po.supplierId != f.supplierIdFilter) {
      return false;
    }
    if (f.warehouseIdFilter != null && po.warehouseId != f.warehouseIdFilter) {
      return false;
    }

    final orderDay = DateTime(
      po.orderDate.year,
      po.orderDate.month,
      po.orderDate.day,
    );
    switch (f.datePreset) {
      case PurchaseOrderDatePreset.all:
        break;
      case PurchaseOrderDatePreset.today:
        if (orderDay != todayStart) return false;
      case PurchaseOrderDatePreset.last7Days:
        if (orderDay.isBefore(todayStart.subtract(const Duration(days: 6)))) {
          return false;
        }
      case PurchaseOrderDatePreset.thisMonth:
        if (po.orderDate.year != now.year || po.orderDate.month != now.month) {
          return false;
        }
      case PurchaseOrderDatePreset.custom:
        final range = f.customDateRange;
        if (range != null) {
          final start = DateTime(
            range.start.year,
            range.start.month,
            range.start.day,
          );
          final end = DateTime(
            range.end.year,
            range.end.month,
            range.end.day,
          );
          if (orderDay.isBefore(start) || orderDay.isAfter(end)) return false;
        }
    }

    if (!PurchaseOrderSearchMatcher.matches(po, f.searchQuery)) {
      return false;
    }

    return true;
  }).toList();

  filtered.sort((a, b) {
    switch (f.sortOption) {
      case PurchaseOrderSortOption.newest:
        return b.sequenceNumber.compareTo(a.sequenceNumber);
      case PurchaseOrderSortOption.highestValue:
        return b.netTotal.compareTo(a.netTotal);
      case PurchaseOrderSortOption.nearestDelivery:
        final ad = a.expectedDeliveryDate;
        final bd = b.expectedDeliveryDate;
        if (ad == null && bd == null) {
          return b.sequenceNumber.compareTo(a.sequenceNumber);
        }
        if (ad == null) return 1;
        if (bd == null) return -1;
        return ad.compareTo(bd);
      case PurchaseOrderSortOption.overdueFirst:
        if (a.isOverdue != b.isOverdue) return a.isOverdue ? -1 : 1;
        final cmp = b.overdueDays.compareTo(a.overdueDays);
        return cmp != 0 ? cmp : b.sequenceNumber.compareTo(a.sequenceNumber);
    }
  });

  return filtered;
});

@immutable
class PurchaseOrdersKpiSummary {
  const PurchaseOrdersKpiSummary({
    required this.openCount,
    required this.openValue,
    required this.partialAndSentCount,
    required this.avgReceivingPercent,
    required this.overdueCount,
    required this.draftsCount,
    required this.draftsValue,
    required this.uncoveredShortagesCount,
  });

  final int openCount;
  final double openValue;
  final int partialAndSentCount;
  final double avgReceivingPercent;
  final int overdueCount;
  final int draftsCount;
  final double draftsValue;
  final int uncoveredShortagesCount;
}

final purchaseOrdersKpiProvider = Provider<PurchaseOrdersKpiSummary>((ref) {
  final orders = ref.watch(purchaseOrdersProvider.select((s) => s.orders));
  final products = ref.watch(productsProvider.select((s) => s.products));

  final openOrders = orders.where((po) => po.isOpen).toList();
  final openValue = openOrders.fold<double>(0, (sum, po) => sum + po.netTotal);
  final partialOrders = orders
      .where((po) => po.status == PurchaseOrderStatus.partiallyReceived)
      .toList();
  final avgProgress = partialOrders.isEmpty
      ? 0.0
      : (partialOrders.fold<double>(0, (s, p) => s + p.receivingProgress) /
              partialOrders.length) *
          100;
  final overdueCount = openOrders.where((po) => po.isOverdue).length;
  final drafts =
      orders.where((po) => po.status == PurchaseOrderStatus.draft).toList();
  final draftsValue = drafts.fold<double>(0, (sum, po) => sum + po.netTotal);

  final coveredProductIds = <String>{
    for (final po in openOrders)
      for (final line in po.lines) line.productId,
  };
  final uncoveredShortagesCount = products
      .where(
        (p) =>
            p.stockHealthStatus != StockHealthStatus.healthy &&
            !coveredProductIds.contains(p.id),
      )
      .length;

  return PurchaseOrdersKpiSummary(
    openCount: openOrders.length,
    openValue: openValue,
    partialAndSentCount: openOrders.length,
    avgReceivingPercent: avgProgress,
    overdueCount: overdueCount,
    draftsCount: drafts.length,
    draftsValue: draftsValue,
    uncoveredShortagesCount: uncoveredShortagesCount,
  );
});
