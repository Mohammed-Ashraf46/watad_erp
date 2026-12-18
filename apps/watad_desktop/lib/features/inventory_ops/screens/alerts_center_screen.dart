import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../master_data/presentation/widgets/watad_merchandise_filter_bar.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/models/partner_models.dart';
import '../../partners/providers/partners_provider.dart';
import '../../printing/providers/print_providers.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../promotions/providers/promotions_provider.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../reports/presentation/widgets/watad_report_chrome.dart';
import '../../reports/providers/item_movement_report_provider.dart';
import '../../workspace/navigation_registry.dart';
import '../models/inventory_alert_models.dart';
import '../providers/alerts_center_provider.dart';

/// Unified Expiry, Low-Stock & Expiring-Offers Action Center (`مركز تنبيهات الصلاحية والنواقص`).
class AlertsCenterScreen extends ConsumerStatefulWidget {
  const AlertsCenterScreen({super.key});

  @override
  ConsumerState<AlertsCenterScreen> createState() => _AlertsCenterScreenState();
}

class _AlertsCenterScreenState extends ConsumerState<AlertsCenterScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _windowDaysCtrl = TextEditingController(text: '30');
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  final Set<String> _selectedAlertIds = <String>{};
  bool _filtersExpanded = true;

  @override
  void initState() {
    super.initState();
    final filter = ref.read(alertsCenterFilterProvider);
    _searchCtrl.text = filter.searchQuery;
    _windowDaysCtrl.text = '${filter.expiryWindowDays}';
  }

  @override
  void dispose() {
    _toast.dismiss();
    _searchCtrl.dispose();
    _windowDaysCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  void _toggleAll(List<InventoryAlertItem> visible, bool selectAll) {
    setState(() {
      if (selectAll) {
        for (final a in visible) {
          _selectedAlertIds.add(a.id);
        }
      } else {
        for (final a in visible) {
          _selectedAlertIds.remove(a.id);
        }
      }
    });
  }

  void _createPurchaseOrders(List<InventoryAlertItem> targets) {
    if (targets.isEmpty) {
      _toast.show(
        context,
        message: 'اختر تنبيهاً واحداً على الأقل لإنشاء أمر شراء.',
        tone: WatadToastTone.warning,
      );
      return;
    }
    final created = AlertsActionService.createDraftPurchaseOrdersFromAlerts(
      WidgetRefAdapter(ref),
      targets,
    );
    if (created.isEmpty) {
      _toast.show(
        context,
        message: 'تعذر إنشاء أمر شراء للأصناف المحددة.',
        tone: WatadToastTone.error,
      );
      return;
    }

    setState(() {
      for (final a in targets) {
        _selectedAlertIds.remove(a.id);
      }
    });

    final workspace = ref.read(workspaceProvider.notifier);
    workspace.openPurchaseOrderEditorTab(
      orderId: created.first.id,
      titleOverride: 'مسودة ${created.first.code}',
    );
    _toast.show(
      context,
      message: created.length == 1
          ? 'تم إنشاء مسودة أمر الشراء ${created.first.code} (${created.first.lines.length} صنف).'
          : 'تم إنشاء ${created.length} مسودات أوامر شراء مجمعة حسب المورد.',
      tone: WatadToastTone.success,
    );
  }

  void _createWasteAdjustments(List<InventoryAlertItem> targets) {
    final eligible = targets.where((a) => a.canWriteOffWaste).toList();
    if (eligible.isEmpty) {
      _toast.show(
        context,
        message: 'الأصناف المحددة رصيدها صفر ولا تحتوي كمية لتسوية الهالك.',
        tone: WatadToastTone.warning,
      );
      return;
    }
    final created = AlertsActionService.createDraftWasteAdjustmentsFromAlerts(
      WidgetRefAdapter(ref),
      eligible,
    );
    if (created.isEmpty) {
      _toast.show(
        context,
        message: 'تعذر إنشاء مسودة الهالك للأصناف المحددة.',
        tone: WatadToastTone.error,
      );
      return;
    }

    setState(() {
      for (final a in eligible) {
        _selectedAlertIds.remove(a.id);
      }
    });

    ref.read(workspaceProvider.notifier).openWasteAdjustmentEditorTab(
          adjustmentId: created.first.id,
          titleOverride: 'مسودة ${created.first.code}',
        );
    _toast.show(
      context,
      message: created.length == 1
          ? 'تم إنشاء مسودة تسوية الهالك ${created.first.code}.'
          : 'تم إنشاء ${created.length} مسودات تسوية هالك مجمعة حسب المخزن.',
      tone: WatadToastTone.success,
    );
  }

  void _sendToPrintStudio(List<InventoryAlertItem> targets) {
    if (targets.isEmpty) return;
    final products = ref.read(productsProvider).products;
    final activeOffers = ref.read(activeProductOffersProvider);
    final prodMap = {for (final p in products) p.id: p};
    final uniqueProducts = <WatadProduct>[];
    final seenIds = <String>{};
    for (final a in targets) {
      if (!seenIds.add(a.productId)) continue;
      final p = prodMap[a.productId];
      if (p != null) uniqueProducts.add(p);
    }
    if (uniqueProducts.isEmpty) return;

    final addedCount = ref.read(printQueueProvider.notifier).addProductsBatch(
          uniqueProducts,
          activeOffers,
          copies: 1,
          sourceTag: 'تنبيهات المخزون',
        );
    setState(() {
      for (final a in targets) {
        _selectedAlertIds.remove(a.id);
      }
    });
    ref.read(workspaceProvider.notifier).openNavScreen(
          WatadNavigationRegistry.printStudioItem,
        );
    _toast.show(
      context,
      message: 'تم إرسال $addedCount صنف إلى أستوديو الطباعة.',
      tone: WatadToastTone.success,
    );
  }

  void _openItemMovement(String productId) {
    ref.read(selectedItemMovementProductIdProvider.notifier).select(productId);
    ref
        .read(workspaceProvider.notifier)
        .openNavScreen(WatadNavigationRegistry.itemMovementReportItem);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final filter = ref.watch(alertsCenterFilterProvider);
    final filterNotifier = ref.read(alertsCenterFilterProvider.notifier);
    final kpis = ref.watch(alertsCenterKpisProvider);
    final items = ref.watch(alertsCenterFilteredProvider);
    final warehouses = ref.watch(warehousesProvider);
    final partners = ref
        .watch(partnersProvider)
        .where((p) => p.role != PartnerRole.customer)
        .toList();

    final visibleIds = items.map((e) => e.id).toSet();
    final selectedVisible = items
        .where((e) => _selectedAlertIds.contains(e.id))
        .toList();
    final allVisibleSelected =
        items.isNotEmpty && selectedVisible.length == items.length;
    final selectedForActions = selectedVisible;
    final eligibleWasteSelectedCount =
        selectedForActions.where((a) => a.canWriteOffWaste).length;

    return SizedBox.expand(
      child: Material(
        color: colors.canvas,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sticky Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(bottom: BorderSide(color: colors.border)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: colors.rose.tintBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.rose.tintBorder),
                    ),
                    child: Icon(
                      Icons.notification_important_outlined,
                      size: 18,
                      color: colors.rose.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'مركز تنبيهات الصلاحية والنواقص',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          'متابعة الأصناف النافدة وقريبة النفاد وتشغيلات الصلاحية والعروض المنتهية مع تحويل فوري لأوامر الشراء أو الهالك.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () =>
                        setState(() => _filtersExpanded = !_filtersExpanded),
                    icon: Icon(
                      _filtersExpanded
                          ? Icons.filter_alt_off_outlined
                          : Icons.filter_alt_outlined,
                      size: 16,
                    ),
                    label: Text(_filtersExpanded ? 'إخفاء الفلاتر' : 'إظهار الفلاتر'),
                  ),
                ],
              ),
            ),

            // Interactive 5-Card KPI Filter Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colors.panel,
                border: Border(bottom: BorderSide(color: colors.border)),
              ),
              child: LayoutBuilder(
                builder: (context, cons) {
                  final compact = cons.maxWidth < 960;
                  final cards = [
                    _AlertKpiTile(
                      label: 'نفذ الرصيد',
                      count: kpis.outOfStockCount,
                      palette: colors.rose,
                      icon: Icons.production_quantity_limits_outlined,
                      selected: filter.alertType == InventoryAlertType.outOfStock,
                      onTap: () => filterNotifier
                          .toggleAlertType(InventoryAlertType.outOfStock),
                    ),
                    _AlertKpiTile(
                      label: 'قارب على النفاد',
                      count: kpis.lowStockCount,
                      palette: colors.amber,
                      icon: Icons.trending_down_outlined,
                      selected: filter.alertType == InventoryAlertType.lowStock,
                      onTap: () => filterNotifier
                          .toggleAlertType(InventoryAlertType.lowStock),
                    ),
                    _AlertKpiTile(
                      label: 'منتهي الصلاحية',
                      count: kpis.expiredCount,
                      palette: colors.rose,
                      icon: Icons.event_busy_outlined,
                      selected:
                          filter.alertType == InventoryAlertType.batchExpired,
                      onTap: () => filterNotifier
                          .toggleAlertType(InventoryAlertType.batchExpired),
                    ),
                    _AlertKpiTile(
                      label: 'قارب على الانتهاء (${filter.expiryWindowDays} ي)',
                      count: kpis.expiringSoonCount,
                      palette: colors.amber,
                      icon: Icons.hourglass_bottom_outlined,
                      selected: filter.alertType ==
                          InventoryAlertType.batchExpiringSoon,
                      onTap: () => filterNotifier.toggleAlertType(
                        InventoryAlertType.batchExpiringSoon,
                      ),
                    ),
                    _AlertKpiTile(
                      label: 'عروض تنتهي خلال 3 أيام',
                      count: kpis.offerEndingSoonCount,
                      palette: colors.blue,
                      icon: Icons.local_offer_outlined,
                      selected: filter.alertType ==
                          InventoryAlertType.offerEndingSoon,
                      onTap: () => filterNotifier
                          .toggleAlertType(InventoryAlertType.offerEndingSoon),
                    ),
                  ];

                  if (compact) {
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final c in cards) ...[
                            SizedBox(width: 196, child: c),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    );
                  }
                  return Row(
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        Expanded(child: cards[i]),
                        if (i < cards.length - 1) const SizedBox(width: 8),
                      ],
                    ],
                  );
                },
              ),
            ),

            // Unified Dense Filter Bar (`36px` control height baseline)
            if (_filtersExpanded)
              WatadReportFilterBar(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      children: [
                        SizedBox(
                          width: 240,
                          child: WatadTextField(
                            label: 'بحث سريع',
                            controller: _searchCtrl,
                            hintText: 'كود الصنف، باركود، اسم، مورد، تشغيلة...',
                            prefixIcon: const Icon(Icons.search, size: 16),
                            onChanged: filterNotifier.setSearchQuery,
                          ),
                        ),
                        SizedBox(
                          width: 175,
                          child: WatadDropdownField<InventoryAlertType?>(
                            label: 'نوع التنبيه',
                            value: filter.alertType,
                            items: [
                              const DropdownMenuItem<InventoryAlertType?>(
                                value: null,
                                child: Text('الكل'),
                              ),
                              for (final t in InventoryAlertType.values)
                                DropdownMenuItem<InventoryAlertType?>(
                                  value: t,
                                  child: Text(t.labelAr),
                                ),
                            ],
                            onChanged: filterNotifier.setAlertType,
                          ),
                        ),
                        SizedBox(
                          width: 135,
                          child: WatadDropdownField<InventoryAlertSeverity?>(
                            label: 'الأولوية',
                            value: filter.severity,
                            items: [
                              const DropdownMenuItem<InventoryAlertSeverity?>(
                                value: null,
                                child: Text('الكل'),
                              ),
                              for (final s in InventoryAlertSeverity.values)
                                DropdownMenuItem<InventoryAlertSeverity?>(
                                  value: s,
                                  child: Text(s.labelAr),
                                ),
                            ],
                            onChanged: filterNotifier.setSeverity,
                          ),
                        ),
                        SizedBox(
                          width: 165,
                          child: WatadDropdownField<String?>(
                            label: 'المخزن / الفرع',
                            value: filter.warehouseId,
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
                            onChanged: filterNotifier.setWarehouse,
                          ),
                        ),
                        SizedBox(
                          width: 190,
                          child: WatadDropdownField<String?>(
                            label: 'المورد',
                            value: filter.supplierId,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('كل الموردين'),
                              ),
                              for (final p in partners)
                                DropdownMenuItem<String?>(
                                  value: p.id,
                                  child: Text(
                                    p.nameAr,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: filterNotifier.setSupplier,
                          ),
                        ),
                        SizedBox(
                          width: 135,
                          child: WatadTextField(
                            label: 'نافذة الصلاحية (يوم)',
                            controller: _windowDaysCtrl,
                            hintText: '30',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (raw) {
                              final parsed = int.tryParse(raw.trim());
                              if (parsed != null && parsed > 0) {
                                filterNotifier.setExpiryWindowDays(parsed);
                              }
                            },
                          ),
                        ),
                        if (filter.hasActiveFilters)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: TextButton.icon(
                              onPressed: () {
                                _searchCtrl.clear();
                                _windowDaysCtrl.text = '30';
                                filterNotifier.resetFilters();
                              },
                              icon: const Icon(Icons.clear_all, size: 16),
                              label: const Text('مسح الفلاتر'),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    WatadMerchandiseFilterBar(
                      selection: filter.merchandiseFilter,
                      onChanged: filterNotifier.setMerchandiseFilter,
                      showLabels: true,
                    ),
                  ],
                ),
              ),

            // Expanded Alerts Grid
            Expanded(
              child: RepaintBoundary(
                child: items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_outlined,
                              size: 40,
                              color: colors.emerald.primary,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              filter.hasActiveFilters
                                  ? 'لا توجد تنبيهات مطابقة للفلاتر الحالية'
                                  : 'لا توجد تنبيهات نواقص أو صلاحية حالياً',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, cons) {
                          const minW = 1240.0;
                          final tableW = math.max(cons.maxWidth, minW);
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: tableW,
                              height: cons.maxHeight,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    height: 36,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.panel,
                                      border: Border(
                                        bottom: BorderSide(color: colors.border),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 34,
                                          child: Checkbox(
                                            value: allVisibleSelected,
                                            tristate:
                                                selectedVisible.isNotEmpty &&
                                                !allVisibleSelected,
                                            onChanged: (v) => _toggleAll(
                                              items,
                                              v == true,
                                            ),
                                          ),
                                        ),
                                        const _AlertHeaderCell('التنبيه', 142),
                                        const _AlertHeaderCell('الأولوية', 76),
                                        const _AlertHeaderCell('كود الصنف', 86),
                                        const _AlertHeaderCell('اسم الصنف والتفاصيل', 240, flex: true),
                                        const _AlertHeaderCell('المخزن', 120),
                                        const _AlertHeaderCell('الرصيد / الحد', 108, center: true),
                                        const _AlertHeaderCell('كمية مقترحة', 92, center: true),
                                        const _AlertHeaderCell('الصلاحية / العرض', 128, center: true),
                                        const _AlertHeaderCell('المورد / المستند', 136),
                                        const _AlertHeaderCell('إجراءات سريعة', 122, center: true),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: ListView.builder(
                                      itemCount: items.length,
                                      itemExtent: 46,
                                      itemBuilder: (context, idx) {
                                        final item = items[idx];
                                        final checked = _selectedAlertIds
                                            .contains(item.id);
                                        final typePal = item.alertType.colorKey
                                            .resolve(colors);
                                        final sevPal = item.severity.colorKey
                                            .resolve(colors);

                                        return InkWell(
                                          splashFactory: NoSplash.splashFactory,
                                          onTap: () {
                                            setState(() {
                                              if (checked) {
                                                _selectedAlertIds.remove(
                                                  item.id,
                                                );
                                              } else {
                                                _selectedAlertIds.add(item.id);
                                              }
                                            });
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: checked
                                                  ? colors.blue.tintBg
                                                  : (idx.isEven
                                                      ? colors.surface
                                                      : colors.canvas),
                                              border: Border(
                                                bottom: BorderSide(
                                                  color: colors.border,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 34,
                                                  child: Checkbox(
                                                    value: checked,
                                                    onChanged: (v) {
                                                      setState(() {
                                                        if (v == true) {
                                                          _selectedAlertIds.add(
                                                            item.id,
                                                          );
                                                        } else {
                                                          _selectedAlertIds
                                                              .remove(item.id);
                                                        }
                                                      });
                                                    },
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 142,
                                                  child: Align(
                                                    alignment:
                                                        AlignmentDirectional
                                                            .centerStart,
                                                    child: Container(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        horizontal: 7,
                                                        vertical: 2,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: typePal.tintBg,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(4),
                                                        border: Border.all(
                                                          color: typePal
                                                              .tintBorder,
                                                        ),
                                                      ),
                                                      child: Text(
                                                        item.alertType.labelAr,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                          color:
                                                              typePal.primary,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 10.5,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 76,
                                                  child: Align(
                                                    alignment:
                                                        AlignmentDirectional
                                                            .centerStart,
                                                    child: Container(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: sevPal.tintBg,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(4),
                                                        border: Border.all(
                                                          color:
                                                              sevPal.tintBorder,
                                                        ),
                                                      ),
                                                      child: Text(
                                                        item.severity.labelAr,
                                                        style: textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                          color: sevPal.primary,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 10,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 86,
                                                  child: Text(
                                                    item.productCode,
                                                    style: textTheme.bodySmall
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        item.productName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                      Text(
                                                        item.messageAr,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                          color: colors
                                                              .textSecondary,
                                                          fontSize: 10.5,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 120,
                                                  child: Text(
                                                    item.warehouseName,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: textTheme.bodySmall,
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 108,
                                                  child: Text(
                                                    item.isStockShortage
                                                        ? '${WatadProduct.formatNumber(item.currentStock, decimals: 0)} / ${WatadProduct.formatNumber(item.minOrReorderThreshold, decimals: 0)}'
                                                        : WatadProduct
                                                            .formatNumber(
                                                              item.currentStock,
                                                              decimals: 0,
                                                            ),
                                                    textAlign: TextAlign.center,
                                                    style: textTheme.bodySmall
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: item.currentStock <=
                                                              0.0001
                                                          ? colors.rose.primary
                                                          : colors.textPrimary,
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 92,
                                                  child: Text(
                                                    item.suggestedReorderQty > 0
                                                        ? WatadProduct
                                                            .formatNumber(
                                                              item
                                                                  .suggestedReorderQty,
                                                              decimals: 0,
                                                            )
                                                        : '—',
                                                    textAlign: TextAlign.center,
                                                    style: textTheme.bodySmall
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          item.suggestedReorderQty >
                                                                  0
                                                              ? colors
                                                                  .blue.primary
                                                              : colors
                                                                  .textMuted,
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 128,
                                                  child: Text(
                                                    item.expiryDate != null
                                                        ? _fmtDate(
                                                            item.expiryDate!,
                                                          )
                                                        : '—',
                                                    textAlign: TextAlign.center,
                                                    style: textTheme.bodySmall
                                                        ?.copyWith(
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures(),
                                                      ],
                                                      color: item.alertType ==
                                                              InventoryAlertType
                                                                  .batchExpired
                                                          ? colors.rose.primary
                                                          : colors.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 136,
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        item.supplierName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                          fontSize: 11.5,
                                                        ),
                                                      ),
                                                      if (item.sourceDocCode !=
                                                              null ||
                                                          item.batchNumber !=
                                                              null)
                                                        Text(
                                                          [
                                                            if (item
                                                                    .sourceDocCode !=
                                                                null)
                                                              item
                                                                  .sourceDocCode!,
                                                            if (item
                                                                    .batchNumber !=
                                                                null)
                                                              'تشغيلة ${item.batchNumber}',
                                                          ].join(' · '),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: textTheme
                                                              .labelSmall
                                                              ?.copyWith(
                                                            color: colors
                                                                .textMuted,
                                                            fontSize: 10,
                                                            fontFeatures: const [
                                                              FontFeature
                                                                  .tabularFigures(),
                                                            ],
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 122,
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      IconButton(
                                                        tooltip: 'إنشاء أمر شراء',
                                                        onPressed: () =>
                                                            _createPurchaseOrders(
                                                          [item],
                                                        ),
                                                        icon: Icon(
                                                          Icons
                                                              .add_shopping_cart_outlined,
                                                          size: 16,
                                                          color: colors
                                                              .blue.primary,
                                                        ),
                                                        constraints:
                                                            const BoxConstraints
                                                                .tightFor(
                                                          width: 30,
                                                          height: 30,
                                                        ),
                                                        padding:
                                                            EdgeInsets.zero,
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                        style: const ButtonStyle(
                                                          tapTargetSize:
                                                              MaterialTapTargetSize
                                                                  .shrinkWrap,
                                                        ),
                                                      ),
                                                      IconButton(
                                                        tooltip: 'تسوية هالك',
                                                        onPressed: item
                                                                .canWriteOffWaste
                                                            ? () =>
                                                                _createWasteAdjustments(
                                                                  [item],
                                                                )
                                                            : null,
                                                        icon: Icon(
                                                          Icons
                                                              .delete_sweep_outlined,
                                                          size: 16,
                                                          color: item
                                                                  .canWriteOffWaste
                                                              ? colors
                                                                  .rose.primary
                                                              : colors
                                                                  .textMuted,
                                                        ),
                                                        constraints:
                                                            const BoxConstraints
                                                                .tightFor(
                                                          width: 30,
                                                          height: 30,
                                                        ),
                                                        padding:
                                                            EdgeInsets.zero,
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                        style: const ButtonStyle(
                                                          tapTargetSize:
                                                              MaterialTapTargetSize
                                                                  .shrinkWrap,
                                                        ),
                                                      ),
                                                      IconButton(
                                                        tooltip: 'حركة الصنف',
                                                        onPressed: () =>
                                                            _openItemMovement(
                                                          item.productId,
                                                        ),
                                                        icon: Icon(
                                                          Icons
                                                              .timeline_outlined,
                                                          size: 16,
                                                          color: colors
                                                              .teal.primary,
                                                        ),
                                                        constraints:
                                                            const BoxConstraints
                                                                .tightFor(
                                                          width: 30,
                                                          height: 30,
                                                        ),
                                                        padding:
                                                            EdgeInsets.zero,
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                        style: const ButtonStyle(
                                                          tapTargetSize:
                                                              MaterialTapTargetSize
                                                                  .shrinkWrap,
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
                          );
                        },
                      ),
              ),
            ),

            // Flush Pinned Action Footer (`Key('alerts_center_bottom_footer')`)
            Container(
              key: const Key('alerts_center_bottom_footer'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.border)),
              ),
              child: LayoutBuilder(
                builder: (context, cons) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: cons.maxWidth),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'التنبيهات المعروضة: ${WatadProduct.formatNumber(items.length.toDouble(), decimals: 0)}',
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: selectedForActions.isNotEmpty
                                      ? colors.blue.tintBg
                                      : colors.panel,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: selectedForActions.isNotEmpty
                                        ? colors.blue.tintBorder
                                        : colors.border,
                                  ),
                                ),
                                child: Text(
                                  'المحدد: ${WatadProduct.formatNumber(selectedForActions.length.toDouble(), decimals: 0)} (صالح للهالك: ${WatadProduct.formatNumber(eligibleWasteSelectedCount.toDouble(), decimals: 0)})',
                                  style: textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: selectedForActions.isNotEmpty
                                        ? colors.blue.primary
                                        : colors.textSecondary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              if (visibleIds.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: () =>
                                      _toggleAll(items, !allVisibleSelected),
                                  child: Text(
                                    allVisibleSelected
                                        ? 'إلغاء تحديد الكل'
                                        : 'تحديد الكل',
                                  ),
                                ),
                              ],
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton.icon(
                                onPressed: selectedForActions.isEmpty
                                    ? null
                                    : () =>
                                        _sendToPrintStudio(selectedForActions),
                                icon: const Icon(Icons.print_outlined, size: 16),
                                label: const Text('إرسال لمركز الطباعة'),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: eligibleWasteSelectedCount == 0
                                    ? null
                                    : () => _createWasteAdjustments(
                                        selectedForActions,
                                      ),
                                icon: Icon(
                                  Icons.delete_sweep_outlined,
                                  size: 16,
                                  color: eligibleWasteSelectedCount > 0
                                      ? colors.rose.primary
                                      : null,
                                ),
                                label: const Text('إنشاء إذن هالك للمحدد'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.icon(
                                onPressed: selectedForActions.isEmpty
                                    ? null
                                    : () => _createPurchaseOrders(
                                        selectedForActions,
                                      ),
                                icon: const Icon(
                                  Icons.add_shopping_cart_outlined,
                                  size: 16,
                                ),
                                label: const Text('إنشاء أمر شراء (PO) للمحدد'),
                              ),
                            ],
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
    );
  }
}

class _AlertKpiTile extends StatelessWidget {
  const _AlertKpiTile({
    required this.label,
    required this.count,
    required this.palette,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final WatadSemanticPalette palette;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: selected ? palette.tintBg : colors.surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        splashFactory: NoSplash.splashFactory,
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? palette.primary : colors.border,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: palette.tintBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 16, color: palette.primary),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      WatadProduct.formatNumber(count.toDouble(), decimals: 0),
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: palette.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertHeaderCell extends StatelessWidget {
  const _AlertHeaderCell(
    this.label,
    this.width, {
    this.flex = false,
    this.center = false,
  });

  final String label;
  final double width;
  final bool flex;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      textAlign: center ? TextAlign.center : TextAlign.start,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: context.watadColors.textSecondary,
          ),
    );
    return flex ? Expanded(child: text) : SizedBox(width: width, child: text);
  }
}
