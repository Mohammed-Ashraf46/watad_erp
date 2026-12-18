import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../models/purchase_order_models.dart';
import '../providers/purchase_orders_provider.dart';
import '../utils/purchase_order_utils.dart';
import 'widgets/purchase_order_quick_peek_drawer.dart';
import 'widgets/watad_floating_toast.dart';

/// Purchase Orders Register (`سجل أوامر الشراء`).
class PurchaseOrdersScreen extends ConsumerStatefulWidget {
  const PurchaseOrdersScreen({super.key});

  @override
  ConsumerState<PurchaseOrdersScreen> createState() =>
      _PurchaseOrdersScreenState();
}

class _PurchaseOrdersScreenState extends ConsumerState<PurchaseOrdersScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _horizontalCtrl = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  String? _peekOrderId;

  @override
  void dispose() {
    _toast.dismiss();
    _searchCtrl.dispose();
    _horizontalCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  WatadSemanticPalette _statusPalette(
    WatadColors colors,
    PurchaseOrderStatus status,
  ) {
    return switch (status) {
      PurchaseOrderStatus.draft => colors.teal,
      PurchaseOrderStatus.sent => colors.blue,
      PurchaseOrderStatus.partiallyReceived => colors.amber,
      PurchaseOrderStatus.received => colors.emerald,
      PurchaseOrderStatus.closedShort => colors.indigo,
      PurchaseOrderStatus.cancelled => colors.rose,
    };
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      locale: const Locale('ar'),
    );
    if (range != null) {
      ref.read(purchaseOrdersFilterProvider.notifier).setDatePreset(
            PurchaseOrderDatePreset.custom,
            customRange: range,
          );
    }
  }

  Future<void> _copyWhatsApp(
    PurchaseOrder po, {
    required bool includePrices,
  }) async {
    final text = PurchaseOrderShareFormatter.formatForWhatsApp(
      po,
      includePrices: includePrices,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _toast.show(
      context,
      message: includePrices
          ? 'تم نسخ أمر الشراء (${po.code}) بالأسعار للواتساب.'
          : 'تم نسخ أمر الشراء (${po.code}) بالكميات فقط للواتساب.',
      tone: WatadToastTone.success,
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> _showCloseShortDialog(PurchaseOrder po) async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('إغلاق بعجز (${po.code})'),
        content: WatadTextField(
          controller: ctrl,
          label: 'سبب الإغلاق بعجز (اختياري)',
          hintText: 'مثال: نفاد الكمية المتبقية لدى المورد',
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('تأكيد الإغلاق'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (reason != null) {
      ref
          .read(purchaseOrdersProvider.notifier)
          .closeShort(po.id, reason: reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final orders = ref.watch(purchaseOrdersProvider.select((s) => s.orders));
    final filtered = ref.watch(filteredPurchaseOrdersProvider);
    final kpis = ref.watch(purchaseOrdersKpiProvider);
    final filter = ref.watch(purchaseOrdersFilterProvider);
    final filterNotifier = ref.read(purchaseOrdersFilterProvider.notifier);
    final ordersNotifier = ref.read(purchaseOrdersProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final suppliers = ref
        .watch(partnersProvider)
        .where((p) => p.isSupplier && p.isActive)
        .toList(growable: false);
    final warehouses = ref
        .watch(warehousesProvider)
        .where((w) => w.isActive)
        .toList(growable: false);

    // Count per status tab
    int countForTab(PurchaseOrderFilterTab tab) {
      switch (tab) {
        case PurchaseOrderFilterTab.all:
          return orders.length;
        case PurchaseOrderFilterTab.draft:
          return orders
              .where((o) => o.status == PurchaseOrderStatus.draft)
              .length;
        case PurchaseOrderFilterTab.sent:
          return orders
              .where((o) => o.status == PurchaseOrderStatus.sent)
              .length;
        case PurchaseOrderFilterTab.partiallyReceived:
          return orders
              .where((o) => o.status == PurchaseOrderStatus.partiallyReceived)
              .length;
        case PurchaseOrderFilterTab.overdue:
          return orders.where((o) => o.isOverdue).length;
        case PurchaseOrderFilterTab.received:
          return orders
              .where((o) => o.status == PurchaseOrderStatus.received)
              .length;
        case PurchaseOrderFilterTab.closedOrCancelled:
          return orders
              .where(
                (o) =>
                    o.status == PurchaseOrderStatus.closedShort ||
                    o.status == PurchaseOrderStatus.cancelled,
              )
              .length;
      }
    }

    final peekOrder = _peekOrderId != null
        ? ref.read(purchaseOrdersProvider).byId(_peekOrderId)
        : null;

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(spacing.lg),
          child: LayoutBuilder(
            builder: (context, screenConstraints) {
              final isCompactHeight = screenConstraints.maxHeight < 560;

              final headerAndControls = <Widget>[
                // Top Header Bar
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: colors.indigo.tintBg,
                            border: Border.all(
                              color: colors.indigo.tintBorder,
                              width: 1,
                            ),
                            borderRadius:
                                BorderRadius.circular(spacing.borderRadius),
                          ),
                          child: Icon(
                            Icons.playlist_add_check_outlined,
                            size: 18,
                            color: colors.indigo.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'أوامر الشراء (الطلبيات)',
                          style: textTheme.titleLarge,
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.panel,
                            border: Border.all(color: colors.border, width: 1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${filtered.length} أمر',
                            style: context.tabularStyle(textTheme.labelSmall),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            ref.invalidate(filteredPurchaseOrdersProvider);
                            _toast.show(
                              context,
                              message: 'تم تحديث سجل أوامر الشراء.',
                              tone: WatadToastTone.info,
                              duration: const Duration(seconds: 2),
                            );
                          },
                          icon: const Icon(Icons.refresh, size: 15),
                          label: const Text('تحديث'),
                        ),
                        FilledButton.icon(
                          onPressed: () =>
                              workspace.openPurchaseOrderEditorTab(),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('+ أمر شراء جديد'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 5-Card KPI Strip
                LayoutBuilder(
                  builder: (context, constraints) {
                    final maxW = constraints.maxWidth;
                    final cols = maxW >= 1050 ? 5 : (maxW >= 660 ? 3 : 2);
                    final cardW = (maxW - (10 * (cols - 1))) / cols;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _KpiCard(
                          width: cardW,
                          label: 'الطلبيات المفتوحة',
                          value:
                              '${WatadProduct.formatNumber(kpis.openValue, decimals: 0)} ج.م',
                          sub: '${kpis.openCount} أمر مفتوح',
                          palette: colors.blue,
                          selected: false,
                          onTap: () =>
                              filterNotifier.setTab(PurchaseOrderFilterTab.sent),
                        ),
                        _KpiCard(
                          width: cardW,
                          label: 'قيد التوريد / استلام جزئي',
                          value: '${kpis.partialAndSentCount}',
                          sub:
                              'متوسط الاستلام ${kpis.avgReceivingPercent.toStringAsFixed(0)}%',
                          palette: colors.amber,
                          selected: filter.tab ==
                              PurchaseOrderFilterTab.partiallyReceived,
                          onTap: () => filterNotifier.setTab(
                            PurchaseOrderFilterTab.partiallyReceived,
                          ),
                        ),
                        _KpiCard(
                          width: cardW,
                          label: 'أوامر متأخرة',
                          value: '${kpis.overdueCount}',
                          sub: 'تجاوزت موعد التسليم',
                          palette: colors.rose,
                          selected:
                              filter.tab == PurchaseOrderFilterTab.overdue,
                          onTap: () => filterNotifier.setTab(
                            filter.tab == PurchaseOrderFilterTab.overdue
                                ? PurchaseOrderFilterTab.all
                                : PurchaseOrderFilterTab.overdue,
                          ),
                        ),
                        _KpiCard(
                          width: cardW,
                          label: 'مسودات قيد التجهيز',
                          value: '${kpis.draftsCount}',
                          sub:
                              '${WatadProduct.formatNumber(kpis.draftsValue, decimals: 0)} ج.م',
                          palette: colors.teal,
                          selected: filter.tab == PurchaseOrderFilterTab.draft,
                          onTap: () => filterNotifier.setTab(
                            filter.tab == PurchaseOrderFilterTab.draft
                                ? PurchaseOrderFilterTab.all
                                : PurchaseOrderFilterTab.draft,
                          ),
                        ),
                        Tooltip(
                          message:
                              'أصناف منخفضة الرصيد أو حرجة غير مغطاة في أي أمر شراء مفتوح',
                          child: _KpiCard(
                            width: cardW,
                            label: 'نواقص غير مغطاة',
                            value: '${kpis.uncoveredShortagesCount}',
                            sub: 'صنف بحاجة لطلبية',
                            palette: colors.indigo,
                            selected: false,
                            onTap: () {},
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Status Segmented Pills
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final tab in PurchaseOrderFilterTab.values) ...[
                        _StatusTabPill(
                          label: '${tab.labelAr} (${countForTab(tab)})',
                          selected: filter.tab == tab,
                          onTap: () => filterNotifier.setTab(tab),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Filter Row
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 320,
                      child: WatadTextField(
                        controller: _searchCtrl,
                        hintText:
                            'بحث برقم الأمر (مثل 1 أو PO...)، المورد، المندوب، أو صنف/باركود...',
                        prefixIcon: Icon(
                          Icons.search_outlined,
                          size: 16,
                          color: colors.textMuted,
                        ),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  filterNotifier.setSearchQuery('');
                                },
                                icon: const Icon(Icons.close, size: 14),
                              )
                            : null,
                        onChanged: filterNotifier.setSearchQuery,
                      ),
                    ),
                    _FilterBox<PurchaseOrderDatePreset>(
                      value: filter.datePreset,
                      items: [
                        for (final p in PurchaseOrderDatePreset.values)
                          DropdownMenuItem(value: p, child: Text(p.labelAr)),
                      ],
                      onChanged: (preset) {
                        if (preset == null) return;
                        if (preset == PurchaseOrderDatePreset.custom) {
                          _pickCustomDateRange();
                        } else {
                          filterNotifier.setDatePreset(preset);
                        }
                      },
                    ),
                    _FilterBox<String?>(
                      value: suppliers.any((s) => s.id == filter.supplierIdFilter)
                          ? filter.supplierIdFilter
                          : null,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('كل الموردين'),
                        ),
                        for (final s in suppliers)
                          DropdownMenuItem<String?>(
                            value: s.id,
                            child: Text(s.nameAr),
                          ),
                      ],
                      onChanged: filterNotifier.setSupplierFilter,
                    ),
                    _FilterBox<String?>(
                      value: warehouses
                              .any((w) => w.id == filter.warehouseIdFilter)
                          ? filter.warehouseIdFilter
                          : null,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('كل المخازن'),
                        ),
                        for (final w in warehouses)
                          DropdownMenuItem<String?>(
                            value: w.id,
                            child: Text(w.name),
                          ),
                      ],
                      onChanged: filterNotifier.setWarehouseFilter,
                    ),
                    _FilterBox<PurchaseOrderSortOption>(
                      value: filter.sortOption,
                      items: [
                        for (final s in PurchaseOrderSortOption.values)
                          DropdownMenuItem(value: s, child: Text(s.labelAr)),
                      ],
                      onChanged: (s) {
                        if (s != null) filterNotifier.setSortOption(s);
                      },
                    ),
                    if (filter.hasActiveFilters)
                      TextButton.icon(
                        onPressed: () {
                          _searchCtrl.clear();
                          filterNotifier.reset();
                        },
                        icon: const Icon(
                          Icons.filter_alt_off_outlined,
                          size: 15,
                        ),
                        label: const Text('مسح الفلاتر'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ];

              // Enterprise Data Table
              final tableBox = RepaintBoundary(
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.border, width: 1),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                  ),
                  child: LayoutBuilder(
                    builder: (context, tableConstraints) {
                      final tableWidth = tableConstraints.maxWidth > 1200
                          ? tableConstraints.maxWidth
                          : 1200.0;
                      return Scrollbar(
                        controller: _horizontalCtrl,
                        thumbVisibility: true,
                        child: SingleChildScrollView(
                          controller: _horizontalCtrl,
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: tableWidth,
                            child: Column(
                              children: [
                                // Fixed Header
                                Container(
                                  height: 38,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.panel,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: colors.border,
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                  child: const Row(
                                    children: [
                                      SizedBox(
                                        width: 155,
                                        child: _ColHeader('رقم الأمر'),
                                      ),
                                      SizedBox(width: 10),
                                      SizedBox(
                                        width: 125,
                                        child: _ColHeader('التاريخ والتسليم'),
                                      ),
                                      SizedBox(width: 10),
                                      Expanded(
                                        flex: 2,
                                        child: _ColHeader('المورد'),
                                      ),
                                      SizedBox(width: 10),
                                      SizedBox(
                                        width: 145,
                                        child: _ColHeader('المخزن'),
                                      ),
                                      SizedBox(width: 10),
                                      SizedBox(
                                        width: 150,
                                        child: _ColHeader('الأصناف والكميات'),
                                      ),
                                      SizedBox(width: 10),
                                      SizedBox(
                                        width: 115,
                                        child: _ColHeader('الاستلام'),
                                      ),
                                      SizedBox(width: 10),
                                      SizedBox(
                                        width: 125,
                                        child: _ColHeader('الإجمالي الصافي'),
                                      ),
                                      SizedBox(width: 10),
                                      SizedBox(
                                        width: 105,
                                        child: _ColHeader('الحالة'),
                                      ),
                                      SizedBox(width: 10),
                                      SizedBox(
                                        width: 120,
                                        child: _ColHeader(
                                          'إجراءات',
                                          center: true,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: filtered.isEmpty
                                      ? Center(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.inbox_outlined,
                                                size: 32,
                                                color: colors.textMuted,
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                'لا توجد أوامر شراء مطابقة للبحث.',
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: colors.textMuted,
                                                ),
                                              ),
                                              if (filter.hasActiveFilters) ...[
                                                const SizedBox(height: 8),
                                                OutlinedButton(
                                                  onPressed: () {
                                                    _searchCtrl.clear();
                                                    filterNotifier.reset();
                                                  },
                                                  child:
                                                      const Text('مسح الفلاتر'),
                                                ),
                                              ],
                                            ],
                                          ),
                                        )
                                      : ListView.separated(
                                          itemCount: filtered.length,
                                          separatorBuilder: (_, _) => Divider(
                                            height: 1,
                                            color: colors.border,
                                          ),
                                          itemBuilder: (context, index) {
                                            final po = filtered[index];
                                            final statusPal = _statusPalette(
                                              colors,
                                              po.status,
                                            );
                                            final progressPct =
                                                po.receivingProgress * 100;

                                            return InkWell(
                                              onTap: () => setState(
                                                () => _peekOrderId = po.id,
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 10,
                                                ),
                                                color: _peekOrderId == po.id
                                                    ? colors.blue.tintBg
                                                        .withValues(alpha: 0.4)
                                                    : null,
                                                child: Row(
                                                  children: [
                                                    // 1. رقم الأمر
                                                    SizedBox(
                                                      width: 155,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Flexible(
                                                                child: Text(
                                                                  po.code,
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: context
                                                                      .tabularStyle(
                                                                    textTheme
                                                                        .labelSmall
                                                                        ?.copyWith(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                      color: colors
                                                                          .indigo
                                                                          .primary,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                          if (po.priority ==
                                                              PurchaseOrderPriority
                                                                  .urgent)
                                                            Padding(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .only(
                                                                top: 2,
                                                              ),
                                                              child: _PillTag(
                                                                label: 'عاجل',
                                                                palette:
                                                                    colors.rose,
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 2. التاريخ والتسليم
                                                    SizedBox(
                                                      width: 125,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            _fmtDate(
                                                              po.orderDate,
                                                            ),
                                                            style: context
                                                                .tabularStyle(
                                                              textTheme
                                                                  .labelSmall,
                                                            ),
                                                          ),
                                                          if (po.expectedDeliveryDate !=
                                                              null)
                                                            Text(
                                                              _fmtDate(
                                                                po.expectedDeliveryDate!,
                                                              ),
                                                              style: context
                                                                  .tabularStyle(
                                                                textTheme
                                                                    .labelSmall
                                                                    ?.copyWith(
                                                                  color: po
                                                                          .isOverdue
                                                                      ? colors
                                                                          .rose
                                                                          .primary
                                                                      : colors
                                                                          .textMuted,
                                                                ),
                                                              ),
                                                            ),
                                                          if (po.isOverdue)
                                                            Padding(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .only(
                                                                top: 2,
                                                              ),
                                                              child: _PillTag(
                                                                label:
                                                                    'متأخر ${po.overdueDays} يوم',
                                                                palette:
                                                                    colors.rose,
                                                                tabular: true,
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 3. المورد
                                                    Expanded(
                                                      flex: 2,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            po.supplierNameSnapshot,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: textTheme
                                                                .bodySmall
                                                                ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                          ),
                                                          if (po.repNameSnapshot
                                                                  .isNotEmpty ||
                                                              po.repPhoneSnapshot
                                                                  .isNotEmpty)
                                                            Text(
                                                              '${po.repNameSnapshot} • ${po.repPhoneSnapshot}',
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: context
                                                                  .tabularStyle(
                                                                textTheme
                                                                    .labelSmall
                                                                    ?.copyWith(
                                                                  color: colors
                                                                      .textMuted,
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 4. المخزن
                                                    SizedBox(
                                                      width: 145,
                                                      child: Text(
                                                        po.warehouseNameSnapshot,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style:
                                                            textTheme.labelSmall,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 5. الأصناف والكميات
                                                    SizedBox(
                                                      width: 150,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Flexible(
                                                                child: Text(
                                                                  '${po.linesCount} صنف • ${WatadProduct.formatNumber(po.totalOrderedUnits, decimals: 0)} وحدة',
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: context
                                                                      .tabularStyle(
                                                                    textTheme
                                                                        .labelSmall,
                                                                  ),
                                                                ),
                                                              ),
                                                              if (po.priceAlertsCount >
                                                                  0) ...[
                                                                const SizedBox(
                                                                    width: 4),
                                                                Tooltip(
                                                                  message:
                                                                      'ارتفاع سعر في ${po.priceAlertsCount} بند',
                                                                  child: Icon(
                                                                    Icons
                                                                        .warning_amber_rounded,
                                                                    size: 14,
                                                                    color: colors
                                                                        .amber
                                                                        .primary,
                                                                  ),
                                                                ),
                                                              ],
                                                            ],
                                                          ),
                                                          if (po.totalBonusUnits >
                                                              0)
                                                            Text(
                                                              '+ ${WatadProduct.formatNumber(po.totalBonusUnits, decimals: 0)} مجاني',
                                                              style: context
                                                                  .tabularStyle(
                                                                textTheme
                                                                    .labelSmall
                                                                    ?.copyWith(
                                                                  color: colors
                                                                      .teal
                                                                      .primary,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 6. الاستلام
                                                    SizedBox(
                                                      width: 115,
                                                      child: Tooltip(
                                                        message:
                                                            'يُحدَّث الاستلام تلقائياً من إذن التوريد المخزني أو فاتورة الشراء',
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(
                                                              '${progressPct.toStringAsFixed(0)}%',
                                                              style: context
                                                                  .tabularStyle(
                                                                textTheme
                                                                    .labelSmall
                                                                    ?.copyWith(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color:
                                                                      statusPal
                                                                          .primary,
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                height: 4),
                                                            ClipRRect(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          2),
                                                              child:
                                                                  LinearProgressIndicator(
                                                                value: po
                                                                    .receivingProgress,
                                                                minHeight: 4,
                                                                backgroundColor:
                                                                    colors
                                                                        .panel,
                                                                valueColor:
                                                                    AlwaysStoppedAnimation<
                                                                        Color>(
                                                                  statusPal
                                                                      .primary,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 7. الإجمالي الصافي
                                                    SizedBox(
                                                      width: 125,
                                                      child: Text(
                                                        '${WatadProduct.formatNumber(po.netTotal)} ج.م',
                                                        style: context
                                                            .tabularStyle(
                                                          textTheme.labelMedium
                                                              ?.copyWith(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 8. الحالة
                                                    SizedBox(
                                                      width: 105,
                                                      child: Align(
                                                        alignment:
                                                            AlignmentDirectional
                                                                .centerStart,
                                                        child: _PillTag(
                                                          label:
                                                              po.status.labelAr,
                                                          palette: statusPal,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 9. إجراءات
                                                    SizedBox(
                                                      width: 120,
                                                      child: Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          if (po.isEditable)
                                                            IconButton(
                                                              onPressed: () =>
                                                                  workspace
                                                                      .openPurchaseOrderEditorTab(
                                                                orderId: po.id,
                                                                titleOverride:
                                                                    'تعديل ${po.code}',
                                                              ),
                                                              tooltip: 'تعديل',
                                                              style: IconButton
                                                                  .styleFrom(
                                                                tapTargetSize:
                                                                    MaterialTapTargetSize
                                                                        .shrinkWrap,
                                                              ),
                                                              constraints:
                                                                  const BoxConstraints
                                                                      .tightFor(
                                                                width: 28,
                                                                height: 28,
                                                              ),
                                                              padding:
                                                                  EdgeInsets
                                                                      .zero,
                                                              icon: const Icon(
                                                                Icons
                                                                    .edit_outlined,
                                                                size: 15,
                                                              ),
                                                            ),
                                                          PopupMenuButton<bool>(
                                                            tooltip:
                                                                'نسخ للواتساب',
                                                            color: colors.panel,
                                                            elevation: 0,
                                                            onSelected: (p) =>
                                                                _copyWhatsApp(
                                                              po,
                                                              includePrices: p,
                                                            ),
                                                            itemBuilder: (_) =>
                                                                const [
                                                              PopupMenuItem(
                                                                value: true,
                                                                child: Text(
                                                                  'نسخ بالأسعار',
                                                                ),
                                                              ),
                                                              PopupMenuItem(
                                                                value: false,
                                                                child: Text(
                                                                  'نسخ كميات فقط',
                                                                ),
                                                              ),
                                                            ],
                                                            child:
                                                                const SizedBox(
                                                              width: 28,
                                                              height: 28,
                                                              child: Icon(
                                                                Icons
                                                                    .share_outlined,
                                                                size: 15,
                                                              ),
                                                            ),
                                                          ),
                                                          IconButton(
                                                            onPressed: () {
                                                              final dup =
                                                                  ordersNotifier
                                                                      .duplicateOrder(
                                                                po.id,
                                                              );
                                                              if (dup != null) {
                                                                setState(
                                                                  () => _peekOrderId =
                                                                      dup.id,
                                                                );
                                                              }
                                                            },
                                                            tooltip:
                                                                'تكرار الأمر',
                                                            style: IconButton
                                                                .styleFrom(
                                                              tapTargetSize:
                                                                  MaterialTapTargetSize
                                                                      .shrinkWrap,
                                                            ),
                                                            constraints:
                                                                const BoxConstraints
                                                                    .tightFor(
                                                              width: 28,
                                                              height: 28,
                                                            ),
                                                            padding:
                                                                EdgeInsets.zero,
                                                            icon: const Icon(
                                                              Icons
                                                                  .copy_outlined,
                                                              size: 14,
                                                            ),
                                                          ),
                                                          PopupMenuButton<
                                                              String>(
                                                            tooltip: 'المزيد',
                                                            color: colors.panel,
                                                            surfaceTintColor:
                                                                Colors
                                                                    .transparent,
                                                            elevation: 2,
                                                            onSelected: (act) {
                                                              switch (act) {
                                                                case 'peek':
                                                                  setState(
                                                                    () => _peekOrderId =
                                                                        po.id,
                                                                  );
                                                                case 'edit':
                                                                  workspace
                                                                      .openPurchaseOrderEditorTab(
                                                                    orderId:
                                                                        po.id,
                                                                    titleOverride:
                                                                        'تعديل ${po.code}',
                                                                  );
                                                                case 'audit':
                                                                  showWatadAuditTimelineDrawer(
                                                                    context,
                                                                    module: AuditModule
                                                                        .purchasing,
                                                                    entityType:
                                                                        'purchase_order',
                                                                    entityId:
                                                                        po.id,
                                                                    entityCode:
                                                                        po.code,
                                                                    entityTitle:
                                                                        'أمر شراء ${po.code} - ${po.supplierNameSnapshot}',
                                                                  );
                                                                case 'duplicate':
                                                                  final dup =
                                                                      ordersNotifier
                                                                          .duplicateOrder(
                                                                    po.id,
                                                                  );
                                                                  if (dup !=
                                                                      null) {
                                                                    setState(
                                                                      () => _peekOrderId =
                                                                          dup.id,
                                                                    );
                                                                  }
                                                                case 'send':
                                                                  ordersNotifier
                                                                      .transitionStatus(
                                                                    po.id,
                                                                    PurchaseOrderStatus
                                                                        .sent,
                                                                  );
                                                                case 'closeShort':
                                                                  _showCloseShortDialog(
                                                                    po,
                                                                  );
                                                                case 'convert':
                                                                  workspace
                                                                      .openPurchaseInvoiceEditorTab(
                                                                    sourcePurchaseOrderId:
                                                                        po.id,
                                                                    titleOverride:
                                                                        'فاتورة من ${po.code}',
                                                                  );
                                                                case 'convertGrn':
                                                                  workspace
                                                                      .openGoodsReceiptEditorTab(
                                                                    sourcePurchaseOrderId:
                                                                        po.id,
                                                                    titleOverride:
                                                                        'توريد ${po.code}',
                                                                  );
                                                                case 'cancel':
                                                                  ordersNotifier
                                                                      .transitionStatus(
                                                                    po.id,
                                                                    PurchaseOrderStatus
                                                                        .cancelled,
                                                                  );
                                                                case 'delete':
                                                                  ordersNotifier
                                                                      .deleteDraft(
                                                                    po.id,
                                                                  );
                                                                  if (_peekOrderId ==
                                                                      po.id) {
                                                                    setState(
                                                                      () => _peekOrderId =
                                                                          null,
                                                                    );
                                                                  }
                                                              }
                                                            },
                                                            itemBuilder: (_) => [
                                                              const PopupMenuItem(
                                                                value: 'peek',
                                                                child: Text(
                                                                  'معاينة سريعة',
                                                                ),
                                                              ),
                                                              const PopupMenuItem(
                                                                value: 'audit',
                                                                child: Text(
                                                                  'عرض السجل',
                                                                ),
                                                              ),
                                                              const PopupMenuItem(
                                                                value:
                                                                    'duplicate',
                                                                child: Text(
                                                                  'تكرار الأمر',
                                                                ),
                                                              ),
                                                              if (po.isEditable)
                                                                const PopupMenuItem(
                                                                  value: 'edit',
                                                                  child: Text(
                                                                    'تعديل',
                                                                  ),
                                                                ),
                                                              if (po.status ==
                                                                  PurchaseOrderStatus
                                                                      .draft)
                                                                const PopupMenuItem(
                                                                  value: 'send',
                                                                  child: Text(
                                                                    'اعتماد وإرسال للمورد',
                                                                  ),
                                                                ),
                                                              if (po.isOpen)
                                                                const PopupMenuItem(
                                                                  value:
                                                                      'convertGrn',
                                                                  child: Text(
                                                                    'تحويل لسند توريد',
                                                                  ),
                                                                ),
                                                              if (po.isOpen)
                                                                const PopupMenuItem(
                                                                  value:
                                                                      'convert',
                                                                  child: Text(
                                                                    'تحويل لفاتورة شراء',
                                                                  ),
                                                                ),
                                                              if (po.isOpen)
                                                                const PopupMenuItem(
                                                                  value:
                                                                      'closeShort',
                                                                  child: Text(
                                                                    'إغلاق بعجز',
                                                                  ),
                                                                ),
                                                              if (po.status ==
                                                                      PurchaseOrderStatus
                                                                          .draft ||
                                                                  po.status ==
                                                                      PurchaseOrderStatus
                                                                          .sent)
                                                                const PopupMenuItem(
                                                                  value:
                                                                      'cancel',
                                                                  child: Text(
                                                                    'إلغاء الأمر',
                                                                  ),
                                                                ),
                                                              if (po.status ==
                                                                  PurchaseOrderStatus
                                                                      .draft)
                                                                const PopupMenuItem(
                                                                  value:
                                                                      'delete',
                                                                  child: Text(
                                                                    'حذف المسودة',
                                                                  ),
                                                                ),
                                                            ],
                                                            child:
                                                                const SizedBox(
                                                              width: 32,
                                                              height: 32,
                                                              child: Icon(
                                                                Icons.more_vert,
                                                                size: 15,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );

              if (isCompactHeight) {
                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...headerAndControls,
                      SizedBox(height: 360, child: tableBox),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...headerAndControls,
                  Expanded(child: tableBox),
                ],
              );
            },
          ),
        ),
        if (peekOrder != null)
          PurchaseOrderQuickPeekDrawer(
            order: peekOrder,
            onClose: () => setState(() => _peekOrderId = null),
            onEdit: () {
              setState(() => _peekOrderId = null);
              workspace.openPurchaseOrderEditorTab(
                orderId: peekOrder.id,
                titleOverride: 'تعديل ${peekOrder.code}',
              );
            },
            onDuplicate: () {
              final dup = ordersNotifier.duplicateOrder(peekOrder.id);
              if (dup != null) {
                setState(() => _peekOrderId = dup.id);
              }
            },
            onTransitionStatus: (s) =>
                ordersNotifier.transitionStatus(peekOrder.id, s),
            onCloseShort: () => _showCloseShortDialog(peekOrder),
          ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.width,
    required this.label,
    required this.value,
    required this.sub,
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final String label;
  final String value;
  final String sub;
  final WatadSemanticPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? palette.tintBg : colors.surface,
          border: Border.all(
            color: selected ? palette.primary : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tabularStyle(
                textTheme.titleMedium?.copyWith(
                  color: palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tabularStyle(
                textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  color: colors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusTabPill extends StatelessWidget {
  const _StatusTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? colors.indigo.tintBg : colors.surface,
          border: Border.all(
            color: selected ? colors.indigo.tintBorder : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: context.tabularStyle(
            Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected
                      ? colors.indigo.primary
                      : colors.textSecondary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
          ),
        ),
      ),
    );
  }
}

class _FilterBox<T> extends StatelessWidget {
  const _FilterBox({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    return Container(
      height: spacing.controlHeight + 4,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          dropdownColor: colors.panel,
          elevation: 0,
          style: Theme.of(context).textTheme.bodySmall,
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _ColHeader extends StatelessWidget {
  const _ColHeader(this.label, {this.center = false});

  final String label;
  final bool center;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: context.watadColors.textSecondary,
          ),
    );
  }
}

class _PillTag extends StatelessWidget {
  const _PillTag({
    required this.label,
    required this.palette,
    this.tabular = false,
  });

  final String label;
  final WatadSemanticPalette palette;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: 10,
          color: palette.primary,
          fontWeight: FontWeight.w700,
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(label, style: tabular ? context.tabularStyle(style) : style),
    );
  }
}
