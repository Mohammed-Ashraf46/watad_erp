import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../workspace/navigation_registry.dart';
import '../models/watad_report_preset.dart';
import '../providers/inventory_stock_report_provider.dart';
import '../providers/item_movement_report_provider.dart';
import '../providers/purchasing_documents_report_provider.dart';
import '../providers/report_presets_provider.dart';
import '../providers/sales_analytics_report_provider.dart';
import '../providers/stock_movement_velocity_report_provider.dart';
import '../providers/stocktake_variance_report_provider.dart';
import '../providers/supplier_performance_report_provider.dart';
import '../providers/transfers_waste_report_provider.dart';

@immutable
class _ReportCatalogEntry {
  const _ReportCatalogEntry({
    required this.id,
    required this.categoryTitle,
    required this.title,
    required this.description,
    required this.icon,
    required this.tone,
    this.isAvailable = false,
    this.quickPresets = const [],
  });

  final String id;
  final String categoryTitle;
  final String title;
  final String description;
  final IconData icon;
  final NavSemanticTone tone;
  final bool isAvailable;
  final List<({String presetId, String chipLabel})> quickPresets;
}

/// Centralized Reports Hub organizing Inventory, Purchasing, Suppliers, and
/// Sales analytics with 1-click quick preset launchers.
class ReportsHubScreen extends ConsumerStatefulWidget {
  const ReportsHubScreen({super.key});

  @override
  ConsumerState<ReportsHubScreen> createState() => _ReportsHubScreenState();
}

class _ReportsHubScreenState extends ConsumerState<ReportsHubScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  static const List<_ReportCatalogEntry> _catalog = [
    // تقارير المخزون والأصناف
    _ReportCatalogEntry(
      id: 'inventory_stock_report',
      categoryTitle: 'تقارير المخزون والأصناف',
      title: 'تقرير أرصدة وتقييم المخازن',
      description:
          'تقرير ديناميكي شامل للأرصدة حسب المخزن والمورد والتصنيف مع التقييم بالتكلفة والبيع والعروض النشطة وتواريخ الانتهاء وتصدير Excel و PDF.',
      icon: Icons.assessment_outlined,
      tone: NavSemanticTone.amber,
      isAvailable: true,
      quickPresets: [
        (presetId: 'preset_qty_only', chipLabel: 'كميات فقط'),
        (presetId: 'preset_cost_val', chipLabel: 'تقييم بالتكلفة'),
        (presetId: 'preset_cost_sell_profit', chipLabel: 'التكلفة والبيع والربح'),
        (presetId: 'preset_promo_expiry', chipLabel: 'شامل العرض وتاريخ الانتهاء'),
      ],
    ),
    _ReportCatalogEntry(
      id: 'item_movement',
      categoryTitle: 'تقارير المخزون والأصناف',
      title: 'كشف الحركة المخزنية لصنف (كارت الصنف)',
      description:
          'تتبع الوارد والمنصرف والتسويات والمرتجعات لكل صنف مع الرصيد التراكمي لحظياً.',
      icon: Icons.timeline_outlined,
      tone: NavSemanticTone.blue,
      isAvailable: true,
      quickPresets: [
        (presetId: 'preset_im_detailed', chipLabel: 'كشف تفصيلي'),
        (presetId: 'preset_im_inbound', chipLabel: 'الوارد فقط'),
        (presetId: 'preset_im_outbound', chipLabel: 'المنصرف فقط'),
      ],
    ),
    _ReportCatalogEntry(
      id: 'stocktake_variance_report',
      categoryTitle: 'تقارير المخزون والأصناف',
      title: 'تقرير الفروق الجردية',
      description:
          'مقارنة الجرد الفعلي بالرصيد الدفتري وحساب فروق العجز والزيادة بالتكلفة.',
      icon: Icons.fact_check_outlined,
      tone: NavSemanticTone.indigo,
      isAvailable: true,
      quickPresets: [
        (presetId: 'preset_stk_shortages', chipLabel: 'العجز فقط'),
        (presetId: 'preset_stk_surpluses', chipLabel: 'الزيادة فقط'),
        (presetId: 'preset_stk_dept', chipLabel: 'حسب القسم'),
      ],
    ),
    _ReportCatalogEntry(
      id: 'transfers_waste_report',
      categoryTitle: 'تقارير المخزون والأصناف',
      title: 'تقرير الهالك والتحويلات',
      description:
          'تحليل الكميات التالفة ومنتهية الصلاحية والتحويلات البينية بين المخازن والفروع.',
      icon: Icons.swap_horiz_outlined,
      tone: NavSemanticTone.rose,
      isAvailable: true,
      quickPresets: [
        (presetId: 'preset_tw_waste_reason', chipLabel: 'الهالك حسب السبب'),
        (presetId: 'preset_tw_transfers_dest', chipLabel: 'التحويلات بين المخازن'),
      ],
    ),

    // تقارير المشتريات والموردين
    _ReportCatalogEntry(
      id: 'purchasing_documents_report',
      categoryTitle: 'تقارير المشتريات والموردين',
      title: 'تقرير مستندات وحركة المشتريات',
      description:
          'عرض موحد لأوامر الشراء وأذون الاستلام وفواتير الشراء ومردودات الموردين مع التجميع والالتزام بوضع الاستلام الأعمى.',
      icon: Icons.receipt_long_outlined,
      tone: NavSemanticTone.indigo,
      isAvailable: true,
      quickPresets: [
        (presetId: 'preset_purch_po', chipLabel: 'أوامر الشراء'),
        (presetId: 'preset_purch_grn', chipLabel: 'أذون الاستلام'),
        (presetId: 'preset_purch_pi', chipLabel: 'فواتير الشراء'),
        (presetId: 'preset_purch_pr', chipLabel: 'المردودات'),
      ],
    ),
    _ReportCatalogEntry(
      id: 'supplier_performance_report',
      categoryTitle: 'تقارير المشتريات والموردين',
      title: 'تقرير مسحوبات وتارجت الموردين',
      description:
          'تحليل صافي المشتريات، نسب المرتجع والمرفوض بالباب، ومتابعة تحقيق التارجت الشهري والسنوي والمتبقي لكل مورد.',
      icon: Icons.handshake_outlined,
      tone: NavSemanticTone.amber,
      isAvailable: true,
      quickPresets: [
        (presetId: 'preset_sup_summary', chipLabel: 'المسحوبات'),
        (presetId: 'preset_sup_targets', chipLabel: 'التارجت'),
        (presetId: 'preset_sup_quality', chipLabel: 'المرتجعات والجودة'),
      ],
    ),

    // تقارير المبيعات والأداء
    _ReportCatalogEntry(
      id: 'sales_analytics_report',
      categoryTitle: 'تقارير المبيعات والأداء',
      title: 'تقرير المبيعات والأرباح والورديات',
      description:
          'تحليل شامل لمبيعات الأصناف، القطاعات والأقسام، الإجمالي اليومي، وتقفيل الورديات وفروق الدرج وتجاوزات الكاشير.',
      icon: Icons.trending_up_outlined,
      tone: NavSemanticTone.emerald,
      isAvailable: true,
      quickPresets: [
        (presetId: 'preset_sales_products', chipLabel: 'مبيعات الأصناف'),
        (presetId: 'preset_sales_categories', chipLabel: 'الأقسام'),
        (presetId: 'preset_sales_daily', chipLabel: 'اليومي'),
        (presetId: 'preset_sales_shifts', chipLabel: 'الورديات والكاشير'),
      ],
    ),
    _ReportCatalogEntry(
      id: 'stock_movement_velocity_report',
      categoryTitle: 'تقارير المبيعات والأداء',
      title: 'تحليل الأصناف سريعة الحركة والراكدة',
      description:
          'قياس معدل السحب اليومي وأيام كفاية المخزون ورأس المال المجمد مع إنشاء مجلة تصفية للراكد بضغطة واحدة.',
      icon: Icons.speed_outlined,
      tone: NavSemanticTone.rose,
      isAvailable: true,
      quickPresets: [
        (presetId: 'preset_vel_fast_movers', chipLabel: 'سريعة الحركة'),
        (presetId: 'preset_vel_dead_clearance', chipLabel: 'الراكد والتصفية'),
      ],
    ),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openReport(
    String entryId, {
    WatadReportPreset? preset,
  }) {
    final workspace = ref.read(workspaceProvider.notifier);
    switch (entryId) {
      case 'inventory_stock_report':
        if (preset != null) {
          ref.read(inventoryStockReportProvider.notifier).applyPreset(preset);
        }
        workspace.openNavScreen(WatadNavigationRegistry.inventoryStockReportItem);
      case 'item_movement':
        if (preset != null) {
          ref.read(itemMovementReportProvider.notifier).applyPreset(preset);
        }
        workspace.openNavScreen(WatadNavigationRegistry.itemMovementReportItem);
      case 'purchasing_documents_report':
        if (preset != null) {
          ref.read(purchasingDocumentsReportProvider.notifier).applyPreset(preset);
        }
        workspace
            .openNavScreen(WatadNavigationRegistry.purchasingDocumentsReportItem);
      case 'supplier_performance_report':
        if (preset != null) {
          ref.read(supplierPerformanceReportProvider.notifier).applyPreset(preset);
        }
        workspace
            .openNavScreen(WatadNavigationRegistry.supplierPerformanceReportItem);
      case 'sales_analytics_report':
        if (preset != null) {
          ref.read(salesAnalyticsReportProvider.notifier).applyPreset(preset);
        }
        workspace.openNavScreen(WatadNavigationRegistry.salesAnalyticsReportItem);
      case 'stock_movement_velocity_report':
        if (preset != null) {
          ref.read(stockVelocityReportProvider.notifier).applyPreset(preset);
        }
        workspace.openNavScreen(WatadNavigationRegistry.stockVelocityReportItem);
      case 'transfers_waste_report':
        if (preset != null) {
          ref.read(transfersWasteReportProvider.notifier).applyPreset(preset);
        }
        workspace.openNavScreen(WatadNavigationRegistry.transfersWasteReportItem);
      case 'stocktake_variance_report':
        if (preset != null) {
          ref.read(stocktakeVarianceReportProvider.notifier).applyPreset(preset);
        }
        workspace
            .openNavScreen(WatadNavigationRegistry.stocktakeVarianceReportItem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final allPresets = ref.watch(reportPresetsProvider);
    final presetById = {for (final p in allPresets) p.id: p};

    final q = _query.trim().toLowerCase();
    final filtered = _catalog.where((e) {
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.description.toLowerCase().contains(q) ||
          e.categoryTitle.toLowerCase().contains(q);
    }).toList();

    final grouped = <String, List<_ReportCatalogEntry>>{};
    for (final entry in filtered) {
      grouped.putIfAbsent(entry.categoryTitle, () => []).add(entry);
    }

    return SizedBox.expand(
      child: Material(
        color: colors.canvas,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sticky Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(bottom: BorderSide(color: colors.border)),
              ),
              child: LayoutBuilder(
                builder: (_, cons) {
                  final wide = cons.maxWidth >= 820;
                  final titleBlock = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: colors.amber.tintBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.amber.tintBorder),
                        ),
                        child: Icon(
                          Icons.analytics_outlined,
                          size: 20,
                          color: colors.amber.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'مركز التقارير والتحليلات',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'تقارير المخزون والمشتريات والموردين والمبيعات بتخصيص كامل للأعمدة وتصدير Excel و PDF',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );

                  final searchField = SizedBox(
                    width: wide ? 340 : cons.maxWidth,
                    child: WatadTextField(
                      controller: _searchCtrl,
                      hintText: 'بحث باسم التقرير أو التصنيف...',
                      prefixIcon: const Icon(Icons.search, size: 17),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close, size: 15),
                            )
                          : null,
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  );

                  if (wide) {
                    return Row(
                      children: [
                        Expanded(child: titleBlock),
                        const SizedBox(width: 16),
                        searchField,
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      titleBlock,
                      const SizedBox(height: 10),
                      searchField,
                    ],
                  );
                },
              ),
            ),

            // Catalog Grid
            Expanded(
              child: grouped.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 38,
                            color: colors.textMuted,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'لا توجد تقارير مطابقة للبحث "$_query"',
                            style: textTheme.titleSmall,
                          ),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      padding: EdgeInsets.all(spacing.lg),
                      child: LayoutBuilder(
                        builder: (_, cons) {
                          final cols = cons.maxWidth >= 1220
                              ? 3
                              : (cons.maxWidth >= 740 ? 2 : 1);
                          final cardWidth =
                              (cons.maxWidth - (cols - 1) * 14) / cols;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final section in grouped.entries) ...[
                                WatadFormSection(
                                  title: section.key,
                                  trailing: Text(
                                    '${section.value.length} تقارير',
                                    style: context.tabularStyle(
                                      textTheme.labelSmall?.copyWith(
                                        color: colors.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 14,
                                  children: [
                                    for (final entry in section.value)
                                      SizedBox(
                                        width: math.max(240.0, cardWidth),
                                        child: _ReportCatalogCard(
                                          entry: entry,
                                          presetById: presetById,
                                          onOpen: entry.isAvailable
                                              ? () => _openReport(entry.id)
                                              : null,
                                          onOpenPreset: (preset) => _openReport(
                                            entry.id,
                                            preset: preset,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 22),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCatalogCard extends StatelessWidget {
  const _ReportCatalogCard({
    required this.entry,
    required this.presetById,
    required this.onOpen,
    required this.onOpenPreset,
  });

  final _ReportCatalogEntry entry;
  final Map<String, WatadReportPreset> presetById;
  final VoidCallback? onOpen;
  final ValueChanged<WatadReportPreset> onOpenPreset;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final pal = entry.tone.resolve(colors);

    return InkWell(
      onTap: onOpen,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          border: Border.all(
            color: entry.isAvailable ? pal.tintBorder : colors.border,
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: entry.isAvailable ? pal.tintBg : colors.panel,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color:
                          entry.isAvailable ? pal.tintBorder : colors.border,
                    ),
                  ),
                  child: Icon(
                    entry.icon,
                    size: 18,
                    color: entry.isAvailable ? pal.primary : colors.textMuted,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: entry.isAvailable
                          ? colors.textPrimary
                          : colors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: entry.isAvailable
                        ? colors.emerald.tintBg
                        : colors.panel,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: entry.isAvailable
                          ? colors.emerald.tintBorder
                          : colors.border,
                    ),
                  ),
                  child: Text(
                    entry.isAvailable ? 'متاح الآن' : 'قريباً',
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: entry.isAvailable
                          ? colors.emerald.primary
                          : colors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              entry.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
                height: 1.45,
              ),
            ),
            if (entry.isAvailable && entry.quickPresets.isNotEmpty) ...[
              const SizedBox(height: 12),
              Divider(height: 1, color: colors.border),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final qp in entry.quickPresets)
                    if (presetById.containsKey(qp.presetId))
                      InkWell(
                        onTap: () => onOpenPreset(presetById[qp.presetId]!),
                        splashFactory: NoSplash.splashFactory,
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: pal.tintBg,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: pal.tintBorder),
                          ),
                          child: Text(
                            qp.chipLabel,
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: pal.primary,
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
