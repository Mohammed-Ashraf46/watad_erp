import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../printing/providers/print_providers.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../models/promotion_models.dart';
import '../providers/promotions_provider.dart';

enum _PromotionsFilterChip {
  all('الكل'),
  active('نشط الآن'),
  scheduled('مجدول'),
  paused('موقوف مؤقتاً'),
  draft('مسودة'),
  expired('منتهي'),
  endingSoon('تنتهي خلال 48 ساعة');

  const _PromotionsFilterChip(this.labelAr);
  final String labelAr;
}

/// Enterprise Register Screen for Promotional Magazines & Offers (`العروض والمجلات`).
class PromotionsScreen extends ConsumerStatefulWidget {
  const PromotionsScreen({super.key});

  @override
  ConsumerState<PromotionsScreen> createState() => _PromotionsScreenState();
}

class _PromotionsScreenState extends ConsumerState<PromotionsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _hScrollCtrl = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  _PromotionsFilterChip _statusFilter = _PromotionsFilterChip.all;
  String? _peekCampaignId;

  @override
  void dispose() {
    _toast.dismiss();
    _searchCtrl.dispose();
    _hScrollCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool _isEndingSoon(PromotionCampaign c, DateTime now) {
    if (c.statusAt(now) != PromotionStatus.active) return false;
    final diff = c.endDate.difference(now);
    return diff.inHours >= 0 && diff.inHours <= 48;
  }

  WatadSemanticPalette _statusPalette(
    WatadColors colors,
    PromotionStatus status,
  ) {
    return switch (status) {
      PromotionStatus.draft => colors.indigo,
      PromotionStatus.scheduled => colors.blue,
      PromotionStatus.active => colors.emerald,
      PromotionStatus.paused => colors.amber,
      PromotionStatus.expired => colors.rose,
    };
  }

  List<PromotionCampaign> _applyFilters(
    List<PromotionCampaign> all,
    DateTime now,
  ) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return all.where((c) {
      final status = c.statusAt(now);
      switch (_statusFilter) {
        case _PromotionsFilterChip.all:
          break;
        case _PromotionsFilterChip.active:
          if (status != PromotionStatus.active) return false;
        case _PromotionsFilterChip.scheduled:
          if (status != PromotionStatus.scheduled) return false;
        case _PromotionsFilterChip.paused:
          if (status != PromotionStatus.paused) return false;
        case _PromotionsFilterChip.draft:
          if (status != PromotionStatus.draft) return false;
        case _PromotionsFilterChip.expired:
          if (status != PromotionStatus.expired) return false;
        case _PromotionsFilterChip.endingSoon:
          if (!_isEndingSoon(c, now)) return false;
      }

      if (q.isEmpty) return true;
      if (c.code.toLowerCase().contains(q) ||
          c.name.toLowerCase().contains(q) ||
          c.notes.toLowerCase().contains(q)) {
        return true;
      }
      return c.items.any(
        (i) =>
            i.productName.toLowerCase().contains(q) ||
            i.productCode.toLowerCase().contains(q) ||
            (i.barcode?.toLowerCase().contains(q) ?? false),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final campaigns = ref.watch(promotionsProvider);
    final activeOffers = ref.watch(activeProductOffersProvider);
    final notifier = ref.read(promotionsProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final now = DateTime.now();
    final activeCount = campaigns
        .where((c) => c.statusAt(now) == PromotionStatus.active)
        .length;
    final scheduledCount = campaigns
        .where((c) => c.statusAt(now) == PromotionStatus.scheduled)
        .length;
    final ending48hCount = campaigns.where((c) => _isEndingSoon(c, now)).length;
    final filtered = _applyFilters(campaigns, now);

    PromotionCampaign? peekCampaign;
    if (_peekCampaignId != null) {
      for (final c in campaigns) {
        if (c.id == _peekCampaignId) {
          peekCampaign = c;
          break;
        }
      }
    }

    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, viewport) {
            final useScrollLayout =
                viewport.maxHeight < 580 || viewport.maxWidth < 760;

            final header = Wrap(
              spacing: 10,
              runSpacing: 8,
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
                        color: colors.emerald.tintBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.emerald.tintBorder),
                      ),
                      child: Icon(
                        Icons.local_offer_outlined,
                        size: 18,
                        color: colors.emerald.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'العروض والمجلات الترويجية',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.panel,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Text(
                                  '${filtered.length} حملة',
                                  style: context.tabularStyle(
                                    textTheme.labelSmall,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'إدارة مجلات العروض الشهرية، أسعار البونص والكميات، وتطبيقها تلقائياً على الكاشير',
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
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Tooltip(
                      message: 'طباعة تيكت وساينات أول مجلة نشطة في الاستوديو',
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final active = campaigns
                              .where((c) => c.statusAt(now) == PromotionStatus.active)
                              .toList();
                          final target = active.isNotEmpty
                              ? active.first
                              : (campaigns.isNotEmpty ? campaigns.first : null);
                          if (target == null) {
                            _toast.show(
                              context,
                              message: 'لا توجد مجلات عروض جاهزة للطباعة حالياً.',
                              tone: WatadToastTone.warning,
                            );
                            return;
                          }
                          ref
                              .read(printQueueProvider.notifier)
                              .loadFromPromotionCampaign(target);
                          workspace.openPrintStudioTab();
                        },
                        icon: const Icon(Icons.print_outlined, size: 16),
                        label: const Text('طباعة تيكت وساينات المجلة'),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => workspace.openPromotionEditorTab(
                        titleOverride: 'حملة عروض جديدة',
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('حملة عروض جديدة'),
                    ),
                  ],
                ),
              ],
            );

            final kpiStrip = LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 820
                    ? 4
                    : (constraints.maxWidth >= 460 ? 2 : 1);
                final gap = spacing.sm;
                final itemW = (constraints.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    _PromoKpiCard(
                      width: itemW,
                      label: 'مجلات نشطة الآن',
                      value: '$activeCount',
                      palette: colors.emerald,
                      icon: Icons.campaign_outlined,
                      selected: _statusFilter == _PromotionsFilterChip.active,
                      onTap: () => setState(() {
                        _statusFilter =
                            _statusFilter == _PromotionsFilterChip.active
                                ? _PromotionsFilterChip.all
                                : _PromotionsFilterChip.active;
                      }),
                    ),
                    _PromoKpiCard(
                      width: itemW,
                      label: 'أصناف مخفضة حالياً',
                      value: '${activeOffers.length}',
                      palette: colors.teal,
                      icon: Icons.sell_outlined,
                      selected: false,
                      onTap: () => setState(() {
                        _statusFilter = _PromotionsFilterChip.active;
                      }),
                    ),
                    _PromoKpiCard(
                      width: itemW,
                      label: 'حملات مجدولة',
                      value: '$scheduledCount',
                      palette: colors.blue,
                      icon: Icons.event_available_outlined,
                      selected: _statusFilter == _PromotionsFilterChip.scheduled,
                      onTap: () => setState(() {
                        _statusFilter =
                            _statusFilter == _PromotionsFilterChip.scheduled
                                ? _PromotionsFilterChip.all
                                : _PromotionsFilterChip.scheduled;
                      }),
                    ),
                    _PromoKpiCard(
                      width: itemW,
                      label: 'تنتهي خلال 48 ساعة',
                      value: '$ending48hCount',
                      palette: colors.amber,
                      icon: Icons.hourglass_bottom_rounded,
                      selected:
                          _statusFilter == _PromotionsFilterChip.endingSoon,
                      onTap: () => setState(() {
                        _statusFilter =
                            _statusFilter == _PromotionsFilterChip.endingSoon
                                ? _PromotionsFilterChip.all
                                : _PromotionsFilterChip.endingSoon;
                      }),
                    ),
                  ],
                );
              },
            );

            final filterToolbar = Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 310,
                  height: 38,
                  child: WatadTextField(
                    controller: _searchCtrl,
                    hintText: 'بحث بكود المجلة أو الاسم أو صنف داخل العرض...',
                    prefixIcon: const Icon(Icons.search, size: 16),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close, size: 14),
                          )
                        : null,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                for (final chip in _PromotionsFilterChip.values)
                  InkWell(
                    onTap: () => setState(() => _statusFilter = chip),
                    splashFactory: NoSplash.splashFactory,
                    borderRadius: BorderRadius.circular(5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _statusFilter == chip
                            ? colors.emerald.tintBg
                            : colors.surface,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: _statusFilter == chip
                              ? colors.emerald.primary
                              : colors.border,
                        ),
                      ),
                      child: Text(
                        chip.labelAr,
                        style: textTheme.labelSmall?.copyWith(
                          color: _statusFilter == chip
                              ? colors.emerald.primary
                              : colors.textSecondary,
                          fontWeight: _statusFilter == chip
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            );

            Widget buildGrid() {
              if (filtered.isEmpty) {
                return Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.border),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_offer_outlined,
                            size: 36,
                            color: colors.textMuted,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'لا توجد حملات عروض مطابقة',
                            style: textTheme.titleSmall?.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.border),
                  borderRadius: BorderRadius.circular(spacing.borderRadius),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final minWidth =
                        constraints.maxWidth > 1130 ? constraints.maxWidth : 1130.0;
                    return Scrollbar(
                      controller: _hScrollCtrl,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _hScrollCtrl,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: minWidth,
                          child: Column(
                            children: [
                              // Header Row
                              Container(
                                height: 38,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.panel,
                                  border: Border(
                                    bottom: BorderSide(color: colors.border),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const SizedBox(
                                      width: 120,
                                      child: _ColHeader('الكود'),
                                    ),
                                    const SizedBox(width: 10),
                                    const Expanded(
                                      flex: 3,
                                      child: _ColHeader('اسم الحملة / المجلة'),
                                    ),
                                    const SizedBox(width: 10),
                                    const SizedBox(
                                      width: 190,
                                      child: _ColHeader('فترة السريان'),
                                    ),
                                    const SizedBox(width: 10),
                                    const SizedBox(
                                      width: 140,
                                      child: _ColHeader('الأصناف والخصم'),
                                    ),
                                    const SizedBox(width: 10),
                                    const SizedBox(
                                      width: 170,
                                      child: _ColHeader('الحالة والتشغيل'),
                                    ),
                                    const SizedBox(width: 10),
                                    const SizedBox(
                                      width: 280,
                                      child: _ColHeader(
                                        'الإجراءات',
                                        align: TextAlign.end,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Virtualized Body
                              if (useScrollLayout)
                                for (var i = 0; i < filtered.length; i++) ...[
                                  _buildRow(
                                    context,
                                    campaign: filtered[i],
                                    now: now,
                                    isAlt: i.isOdd,
                                    colors: colors,
                                    textTheme: textTheme,
                                    notifier: notifier,
                                    workspace: workspace,
                                  ),
                                  if (i < filtered.length - 1)
                                    Divider(height: 1, color: colors.border),
                                ]
                              else
                                Expanded(
                                  child: RepaintBoundary(
                                    child: ListView.separated(
                                      itemCount: filtered.length,
                                      separatorBuilder: (_, _) => Divider(
                                        height: 1,
                                        color: colors.border,
                                      ),
                                      itemBuilder: (_, idx) => _buildRow(
                                        context,
                                        campaign: filtered[idx],
                                        now: now,
                                        isAlt: idx.isOdd,
                                        colors: colors,
                                        textTheme: textTheme,
                                        notifier: notifier,
                                        workspace: workspace,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            }

            if (useScrollLayout) {
              return SingleChildScrollView(
                padding: EdgeInsets.all(spacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    const SizedBox(height: 12),
                    kpiStrip,
                    const SizedBox(height: 12),
                    filterToolbar,
                    const SizedBox(height: 12),
                    buildGrid(),
                  ],
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.all(spacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  const SizedBox(height: 12),
                  kpiStrip,
                  const SizedBox(height: 12),
                  filterToolbar,
                  const SizedBox(height: 12),
                  Expanded(child: buildGrid()),
                ],
              ),
            );
          },
        ),

        // Quick Peek Drawer
        if (peekCampaign != null)
          Positioned.fill(
            child: PromotionQuickPeekDrawer(
              campaign: peekCampaign,
              onClose: () => setState(() => _peekCampaignId = null),
              onEdit: () {
                final target = peekCampaign!;
                setState(() => _peekCampaignId = null);
                workspace.openPromotionEditorTab(
                  campaignId: target.id,
                  titleOverride: target.name,
                );
              },
              onDuplicate: () {
                final target = peekCampaign!;
                final dup = notifier.duplicateCampaign(target.id);
                if (dup != null) {
                  setState(() => _peekCampaignId = null);
                  workspace.openPromotionEditorTab(
                    campaignId: dup.id,
                    titleOverride: dup.name,
                  );
                }
              },
              onToggleEnabled: () {
                notifier.toggleCampaignEnabled(peekCampaign!.id);
              },
              onPrintLabels: () {
                final target = peekCampaign!;
                setState(() => _peekCampaignId = null);
                ref
                    .read(printQueueProvider.notifier)
                    .loadFromPromotionCampaign(target);
                workspace.openPrintStudioTab();
              },
            ),
          ),
      ],
    );
  }

  Widget _buildRow(
    BuildContext context, {
    required PromotionCampaign campaign,
    required DateTime now,
    required bool isAlt,
    required WatadColors colors,
    required TextTheme textTheme,
    required PromotionsNotifier notifier,
    required WorkspaceNotifier workspace,
  }) {
    final status = campaign.statusAt(now);
    final pal = _statusPalette(colors, status);
    final endingSoon = _isEndingSoon(campaign, now);
    final belowCount = campaign.belowCostCount;
    final canToggle =
        status != PromotionStatus.draft && status != PromotionStatus.expired;

    return InkWell(
      onTap: () => setState(() => _peekCampaignId = campaign.id),
      onDoubleTap: () => workspace.openPromotionEditorTab(
        campaignId: campaign.id,
        titleOverride: campaign.name,
      ),
      splashFactory: NoSplash.splashFactory,
      child: Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: _peekCampaignId == campaign.id
              ? colors.accentSubtle
              : (isAlt ? colors.tableRowAlt : colors.surface),
          border: BorderDirectional(
            start: BorderSide(
              color: status == PromotionStatus.active
                  ? colors.emerald.primary
                  : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 120,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.panel,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    campaign.code,
                    style: context.tabularStyle(
                      textTheme.labelSmall?.copyWith(
                        color: colors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          campaign.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      if (belowCount > 0) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message:
                              'تحتوي على $belowCount صنف بسعر أقل من التكلفة',
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: colors.rose.tintBg,
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(color: colors.rose.tintBorder),
                            ),
                            child: Text(
                              '$belowCount خسارة',
                              style: context.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: colors.rose.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (campaign.notes.isNotEmpty)
                    Text(
                      campaign.notes,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: colors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 190,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_fmtDate(campaign.startDate)} ← ${_fmtDate(campaign.endDate)}',
                    style: context.tabularStyle(
                      textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (endingSoon)
                    Text(
                      'تنتهي قريباً (خلال 48 ساعة)',
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: colors.amber.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 140,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${campaign.items.length} صنف',
                    style: context.tabularStyle(
                      textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    'متوسط خصم ${campaign.averageDiscountPercent.toStringAsFixed(1)}%',
                    style: context.tabularStyle(
                      textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: colors.emerald.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 170,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: pal.tintBg,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: pal.tintBorder),
                    ),
                    child: Text(
                      status.labelAr,
                      style: textTheme.labelSmall?.copyWith(
                        color: pal.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (canToggle) ...[
                    const SizedBox(width: 4),
                    Transform.scale(
                      scale: 0.78,
                      child: Switch(
                        value: campaign.isEnabled,
                        onChanged: (_) =>
                            notifier.toggleCampaignEnabled(campaign.id),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 280,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: IconButton(
                      tooltip: 'معاينة سريعة',
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.visibility_outlined, size: 17),
                      onPressed: () =>
                          setState(() => _peekCampaignId = campaign.id),
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: IconButton(
                      tooltip: 'تعديل الحملة',
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      onPressed: () => workspace.openPromotionEditorTab(
                        campaignId: campaign.id,
                        titleOverride: campaign.name,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: IconButton(
                      tooltip: 'طباعة تيكت وساينات المجلة',
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.print_outlined, size: 17),
                      onPressed: () {
                        ref
                            .read(printQueueProvider.notifier)
                            .loadFromPromotionCampaign(campaign);
                        workspace.openPrintStudioTab();
                      },
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: IconButton(
                      tooltip: 'نسخ الحملة إلى مسودة جديدة',
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.copy_outlined, size: 17),
                      onPressed: () {
                        final copy = notifier.duplicateCampaign(campaign.id);
                        if (copy != null) {
                          _toast.show(
                            context,
                            message: 'تم نسخ الحملة إلى ${copy.code}',
                            tone: WatadToastTone.success,
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: WatadAuditHistoryButton(
                      module: AuditModule.promotions,
                      entityType: 'promotion_campaign',
                      entityId: campaign.id,
                      entityCode: campaign.code,
                      entityTitle: campaign.name,
                    ),
                  ),
                  if (campaign.isDraft)
                    SizedBox(
                      width: 30,
                      height: 30,
                      child: IconButton(
                        tooltip: 'حذف المسودة',
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          Icons.delete_outline,
                          size: 17,
                          color: colors.rose.primary,
                        ),
                        onPressed: () => notifier.deleteDraft(campaign.id),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Slide-over Quick Peek Drawer displaying items, prices, rules, and actions.
class PromotionQuickPeekDrawer extends StatefulWidget {
  const PromotionQuickPeekDrawer({
    super.key,
    required this.campaign,
    required this.onClose,
    required this.onEdit,
    required this.onDuplicate,
    required this.onToggleEnabled,
    required this.onPrintLabels,
  });

  final PromotionCampaign campaign;
  final VoidCallback onClose;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onToggleEnabled;
  final VoidCallback onPrintLabels;

  @override
  State<PromotionQuickPeekDrawer> createState() =>
      _PromotionQuickPeekDrawerState();
}

class _PromotionQuickPeekDrawerState extends State<PromotionQuickPeekDrawer> {
  final TextEditingController _filterCtrl = TextEditingController();

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final c = widget.campaign;
    final now = DateTime.now();
    final status = c.statusAt(now);
    final statusPal = switch (status) {
      PromotionStatus.draft => colors.indigo,
      PromotionStatus.scheduled => colors.blue,
      PromotionStatus.active => colors.emerald,
      PromotionStatus.paused => colors.amber,
      PromotionStatus.expired => colors.rose,
    };

    final q = _filterCtrl.text.trim().toLowerCase();
    final visibleItems = q.isEmpty
        ? c.items
        : c.items
            .where(
              (i) =>
                  i.productName.toLowerCase().contains(q) ||
                  i.productCode.toLowerCase().contains(q),
            )
            .toList();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: Stack(
          children: [
            GestureDetector(
              onTap: widget.onClose,
              child: Container(color: Colors.black.withValues(alpha: 0.35)),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Container(
                width: 500,
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: BorderDirectional(
                    start: BorderSide(color: colors.borderStrong, width: 1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Drawer Header
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border(bottom: BorderSide(color: colors.border)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.panel,
                                        borderRadius: BorderRadius.circular(4),
                                        border:
                                            Border.all(color: colors.border),
                                      ),
                                      child: Text(
                                        c.code,
                                        style: context.tabularStyle(
                                          textTheme.labelSmall?.copyWith(
                                            color: colors.accent,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusPal.tintBg,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: statusPal.tintBorder,
                                        ),
                                      ),
                                      child: Text(
                                        status.labelAr,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: statusPal.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  c.name,
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'من ${_fmtDate(c.startDate)} إلى ${_fmtDate(c.endDate)}',
                                  style: context.tabularStyle(
                                    textTheme.labelSmall?.copyWith(
                                      color: colors.textMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          WatadAuditHistoryButton(
                            module: AuditModule.promotions,
                            entityType: 'promotion_campaign',
                            entityId: c.id,
                            entityCode: c.code,
                            entityTitle: c.name,
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: widget.onClose,
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                    ),

                    // Stats Strip + Search
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              _DrawerStat(
                                label: 'الأصناف',
                                value: '${c.items.length}',
                                palette: colors.blue,
                              ),
                              const SizedBox(width: 8),
                              _DrawerStat(
                                label: 'متوسط الخصم',
                                value:
                                    '${c.averageDiscountPercent.toStringAsFixed(1)}%',
                                palette: colors.emerald,
                              ),
                              const SizedBox(width: 8),
                              _DrawerStat(
                                label: 'أقل من التكلفة',
                                value: '${c.belowCostCount}',
                                palette: c.belowCostCount > 0
                                    ? colors.rose
                                    : colors.teal,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          WatadTextField(
                            controller: _filterCtrl,
                            hintText: 'بحث داخل أصناف المجلة...',
                            prefixIcon: const Icon(Icons.search, size: 16),
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    ),

                    // Items List
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: visibleItems.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, idx) {
                          final item = visibleItems[idx];
                          return Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: item.isBelowCost
                                  ? colors.rose.tintBg
                                  : colors.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: item.isBelowCost
                                    ? colors.rose.tintBorder
                                    : colors.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.productName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 2,
                                        children: [
                                          Text(
                                            '${item.productCode} • ${item.unitName}',
                                            style: context.tabularStyle(
                                              textTheme.labelSmall?.copyWith(
                                                color: colors.textMuted,
                                              ),
                                            ),
                                          ),
                                          if (item.minQty > 0)
                                            Text(
                                              'أقل كمية: ${WatadProduct.formatNumber(item.minQty, decimals: 0)}',
                                              style: context.tabularStyle(
                                                textTheme.labelSmall?.copyWith(
                                                  color: colors.blue.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          if (item.maxQty > 0)
                                            Text(
                                              'أقصى كمية: ${WatadProduct.formatNumber(item.maxQty, decimals: 0)}',
                                              style: context.tabularStyle(
                                                textTheme.labelSmall?.copyWith(
                                                  color: colors.amber.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${WatadProduct.formatNumber(item.promoPrice)} ج.م',
                                      style: context.tabularStyle(
                                        textTheme.bodySmall?.copyWith(
                                          color: item.isBelowCost
                                              ? colors.rose.primary
                                              : colors.emerald.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${WatadProduct.formatNumber(item.regularPrice)} • -${item.discountPercent.toStringAsFixed(1)}%',
                                      style: context.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          fontSize: 10.5,
                                          color: colors.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),

                    // Drawer Footer
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border(top: BorderSide(color: colors.border)),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        children: [
                          if (status != PromotionStatus.draft &&
                              status != PromotionStatus.expired)
                            OutlinedButton.icon(
                              onPressed: widget.onToggleEnabled,
                              icon: Icon(
                                c.isEnabled
                                    ? Icons.pause_circle_outline
                                    : Icons.play_circle_outline,
                                size: 16,
                              ),
                              label: Text(
                                c.isEnabled ? 'إيقاف مؤقت' : 'تشغيل الحملة',
                              ),
                            ),
                          OutlinedButton.icon(
                            onPressed: widget.onPrintLabels,
                            icon: const Icon(Icons.print_outlined, size: 16),
                            label: const Text('طباعة تيكت وساينات المجلة'),
                          ),
                          OutlinedButton.icon(
                            onPressed: widget.onDuplicate,
                            icon: const Icon(Icons.copy_outlined, size: 16),
                            label: const Text('نسخ الحملة'),
                          ),
                          FilledButton.icon(
                            onPressed: widget.onEdit,
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('فتح في المحرر'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromoKpiCard extends StatelessWidget {
  const _PromoKpiCard({
    required this.width,
    required this.label,
    required this.value,
    required this.palette,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final String label;
  final String value;
  final WatadSemanticPalette palette;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? palette.tintBg : colors.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selected ? palette.primary : colors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.tintBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: palette.tintBorder),
                ),
                child: Icon(icon, size: 17, color: palette.primary),
              ),
              const SizedBox(width: 10),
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
                      ),
                    ),
                    Text(
                      value,
                      style: context.tabularStyle(
                        textTheme.titleMedium?.copyWith(
                          color: selected ? palette.primary : colors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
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

class _ColHeader extends StatelessWidget {
  const _ColHeader(this.label, {this.align = TextAlign.start});

  final String label;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Text(
      label,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

class _DrawerStat extends StatelessWidget {
  const _DrawerStat({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: palette.tintBg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: palette.tintBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.primary,
                  ),
            ),
            Text(
              value,
              style: context.tabularStyle(
                Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: palette.primary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
