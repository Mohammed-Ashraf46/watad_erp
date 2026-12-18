import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../src/workspace/workspace_notifier.dart';
import '../models/partner_models.dart';
import '../providers/partner_groups_provider.dart';
import '../providers/partners_provider.dart';
import '../widgets/partner_quick_peek_drawer.dart';

enum _CustomerQuickFilter {
  all('الكل'),
  activeCredit('آجل نشط'),
  overLimit('تجاوز الحد'),
  dualRole('مورد وعميل'),
  delivery('توصيل'),
  inactive('موقوف');

  const _CustomerQuickFilter(this.labelAr);
  final String labelAr;
}

enum _CustomerSortCol { code, name, tier, monthlySales, receivable }

/// Customers Directory (`دليل العملاء`).
class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _horizontalCtrl = ScrollController();

  String _query = '';
  String? _groupFilter;
  CustomerType? _typeFilter;
  PriceTier? _tierFilter;
  _CustomerQuickFilter _quickFilter = _CustomerQuickFilter.all;
  _CustomerSortCol _sortCol = _CustomerSortCol.code;
  bool _sortAsc = true;

  String? _peekPartnerId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _horizontalCtrl.dispose();
    super.dispose();
  }

  void _toggleSort(_CustomerSortCol col) {
    setState(() {
      if (_sortCol == col) {
        _sortAsc = !_sortAsc;
      } else {
        _sortCol = col;
        _sortAsc = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    ref.watch(partnersProvider);
    ref.watch(partnerGroupsProvider);

    final partnersNotifier = ref.read(partnersProvider.notifier);
    final groupsNotifier = ref.read(partnerGroupsProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final allCustomers = partnersNotifier.customersList;
    final customerGroups =
        groupsNotifier.groupsForKind(PartnerGroupKind.customerGroup);

    // KPIs
    final totalCount = allCustomers.length;
    final totalReceivable = allCustomers.fold<double>(
      0,
      (sum, p) => sum + p.receivableBalance,
    );
    final totalMonthlySales = allCustomers.fold<double>(
      0,
      (sum, p) => sum + p.performance.monthlySales,
    );
    final overLimitCount =
        allCustomers.where((p) => p.isOverCreditLimit).length;

    // Filter
    final q = _query.trim().toLowerCase();
    final filtered = allCustomers.where((p) {
      if (_groupFilter != null && p.customerGroupId != _groupFilter) {
        return false;
      }
      if (_typeFilter != null && p.customerType != _typeFilter) {
        return false;
      }
      if (_tierFilter != null && p.priceTier != _tierFilter) {
        return false;
      }
      switch (_quickFilter) {
        case _CustomerQuickFilter.all:
          break;
        case _CustomerQuickFilter.activeCredit:
          if (!p.allowCredit || p.receivableBalance <= 0) return false;
        case _CustomerQuickFilter.overLimit:
          if (!p.isOverCreditLimit) return false;
        case _CustomerQuickFilter.dualRole:
          if (!p.isDualRole) return false;
        case _CustomerQuickFilter.delivery:
          if (p.deliveryAddresses.isEmpty) return false;
        case _CustomerQuickFilter.inactive:
          if (p.isActive) return false;
      }
      if (q.isEmpty) return true;
      return p.code.toLowerCase().contains(q) ||
          p.nameAr.toLowerCase().contains(q) ||
          p.tradeName.toLowerCase().contains(q) ||
          p.extraDescription.toLowerCase().contains(q) ||
          p.phone.toLowerCase().contains(q) ||
          p.loyaltyCardCode.toLowerCase().contains(q);
    }).toList();

    filtered.sort((a, b) {
      final cmp = switch (_sortCol) {
        _CustomerSortCol.code => a.code.compareTo(b.code),
        _CustomerSortCol.name => a.nameAr.compareTo(b.nameAr),
        _CustomerSortCol.tier => a.priceTier.index.compareTo(b.priceTier.index),
        _CustomerSortCol.monthlySales =>
          a.performance.monthlySales.compareTo(b.performance.monthlySales),
        _CustomerSortCol.receivable =>
          a.receivableBalance.compareTo(b.receivableBalance),
      };
      return _sortAsc ? cmp : -cmp;
    });

    final peekPartner =
        _peekPartnerId != null ? partnersNotifier.byId(_peekPartnerId) : null;

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(spacing.lg),
          child: LayoutBuilder(
            builder: (context, screenConstraints) {
              final isCompactHeight = screenConstraints.maxHeight < 560;
              final headerAndFilters = <Widget>[
              // Header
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
                          color: colors.emerald.tintBg,
                          border: Border.all(
                            color: colors.emerald.tintBorder,
                            width: 1,
                          ),
                          borderRadius:
                              BorderRadius.circular(spacing.borderRadius),
                        ),
                        child: Icon(
                          Icons.groups_outlined,
                          size: 18,
                          color: colors.emerald.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('دليل العملاء', style: textTheme.titleLarge),
                          Text(
                            'إجمالي $totalCount عميل مسجل • عرض ${filtered.length}',
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  FilledButton.icon(
                    onPressed: () => workspace.openPartnerEditorTab(
                      initialRole: PartnerRole.customer,
                      titleOverride: 'عميل جديد',
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('+ إضافة عميل جديد'),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 4 Semantic KPI Cards
              LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 760;
                  final cardW = isNarrow
                      ? (constraints.maxWidth - 10) / 2
                      : (constraints.maxWidth - 30) / 4;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _KpiCard(
                        width: cardW,
                        label: 'إجمالي العملاء',
                        value: '$totalCount',
                        palette: colors.blue,
                        selected: _quickFilter == _CustomerQuickFilter.all,
                        onTap: () => setState(
                          () => _quickFilter = _CustomerQuickFilter.all,
                        ),
                      ),
                      _KpiCard(
                        width: cardW,
                        label: 'إجمالي المديونيات (الآجل)',
                        value:
                            '${WatadPartner.formatNumber(totalReceivable)} ج.م',
                        palette: colors.amber,
                        selected:
                            _quickFilter == _CustomerQuickFilter.activeCredit,
                        onTap: () => setState(() {
                          _quickFilter = _quickFilter ==
                                  _CustomerQuickFilter.activeCredit
                              ? _CustomerQuickFilter.all
                              : _CustomerQuickFilter.activeCredit;
                        }),
                      ),
                      _KpiCard(
                        width: cardW,
                        label: 'مبيعات العملاء هذا الشهر',
                        value:
                            '${WatadPartner.formatNumber(totalMonthlySales)} ج.م',
                        palette: colors.emerald,
                        selected: false,
                        onTap: () =>
                            _toggleSort(_CustomerSortCol.monthlySales),
                      ),
                      _KpiCard(
                        width: cardW,
                        label: 'تجاوز حد الائتمان',
                        value: '$overLimitCount',
                        palette: colors.rose,
                        selected:
                            _quickFilter == _CustomerQuickFilter.overLimit,
                        onTap: () => setState(() {
                          _quickFilter =
                              _quickFilter == _CustomerQuickFilter.overLimit
                                  ? _CustomerQuickFilter.all
                                  : _CustomerQuickFilter.overLimit;
                        }),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),

              // Filter Toolbar
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    child: WatadTextField(
                      controller: _searchCtrl,
                      hintText: 'كود، اسم، وصف إضافي، موبايل، كود الولاء...',
                      prefixIcon: Icon(
                        Icons.search_outlined,
                        size: 16,
                        color: colors.textMuted,
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  _FilterDropdown<String?>(
                    value: customerGroups.any((g) => g.id == _groupFilter)
                        ? _groupFilter
                        : null,
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('كل المجموعات'),
                      ),
                      for (final g in customerGroups)
                        DropdownMenuItem<String?>(
                          value: g.id,
                          child: Text('${g.code} ${g.nameAr}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _groupFilter = v),
                  ),
                  _FilterDropdown<CustomerType?>(
                    value: _typeFilter,
                    items: [
                      const DropdownMenuItem<CustomerType?>(
                        value: null,
                        child: Text('كل الأنواع'),
                      ),
                      for (final t in CustomerType.values)
                        DropdownMenuItem<CustomerType?>(
                          value: t,
                          child: Text(t.labelAr),
                        ),
                    ],
                    onChanged: (v) => setState(() => _typeFilter = v),
                  ),
                  _FilterDropdown<PriceTier?>(
                    value: _tierFilter,
                    items: [
                      const DropdownMenuItem<PriceTier?>(
                        value: null,
                        child: Text('كل شرائح التسعير'),
                      ),
                      for (final t in PriceTier.values)
                        DropdownMenuItem<PriceTier?>(
                          value: t,
                          child: Text(t.labelAr),
                        ),
                    ],
                    onChanged: (v) => setState(() => _tierFilter = v),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Quick Pills
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final pill in _CustomerQuickFilter.values) ...[
                      _QuickPill(
                        label: pill.labelAr,
                        selected: _quickFilter == pill,
                        onTap: () => setState(() => _quickFilter = pill),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ];

              // High-Density Table
              final tableBox = RepaintBoundary(
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.border, width: 1),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                  ),
                  child: LayoutBuilder(
                    builder: (context, tableConstraints) {
                      final tableWidth = tableConstraints.maxWidth > 1080
                          ? tableConstraints.maxWidth
                          : 1080.0;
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
                                  child: Row(
                                    children: [
                                      _SortableCol(
                                        width: 82,
                                        label: 'الكود',
                                        active:
                                            _sortCol == _CustomerSortCol.code,
                                        asc: _sortAsc,
                                        onTap: () =>
                                            _toggleSort(_CustomerSortCol.code),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        flex: 3,
                                        child: _SortableCol(
                                          label: 'العميل والتصنيف',
                                          active:
                                              _sortCol == _CustomerSortCol.name,
                                          asc: _sortAsc,
                                          onTap: () => _toggleSort(
                                            _CustomerSortCol.name,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const SizedBox(
                                        width: 165,
                                        child: _PlainHeader('الموبايل والتوصيل'),
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        width: 175,
                                        child: _SortableCol(
                                          label: 'التسعير والولاء',
                                          active:
                                              _sortCol == _CustomerSortCol.tier,
                                          asc: _sortAsc,
                                          onTap: () => _toggleSort(
                                            _CustomerSortCol.tier,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        width: 155,
                                        child: _SortableCol(
                                          label: 'مبيعات الشهر / السنة',
                                          active: _sortCol ==
                                              _CustomerSortCol.monthlySales,
                                          asc: _sortAsc,
                                          onTap: () => _toggleSort(
                                            _CustomerSortCol.monthlySales,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        width: 175,
                                        child: _SortableCol(
                                          label: 'الرصيد وحد الائتمان',
                                          active: _sortCol ==
                                              _CustomerSortCol.receivable,
                                          asc: _sortAsc,
                                          onTap: () => _toggleSort(
                                            _CustomerSortCol.receivable,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const SizedBox(
                                        width: 82,
                                        child: _PlainHeader(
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
                                          child: Text(
                                            'لا يوجد عملاء مطابقون لخيارات البحث.',
                                            style: textTheme.bodySmall?.copyWith(
                                              color: colors.textMuted,
                                            ),
                                          ),
                                        )
                                      : ListView.separated(
                                          itemCount: filtered.length,
                                          separatorBuilder: (_, _) => Divider(
                                            height: 1,
                                            color: colors.border,
                                          ),
                                          itemBuilder: (context, index) {
                                            final partner = filtered[index];
                                            final group = groupsNotifier
                                                .byId(partner.customerGroupId);
                                            final defAddr =
                                                partner.defaultDeliveryAddress;
                                            final overLimit =
                                                partner.isOverCreditLimit;

                                            return InkWell(
                                              onTap: () => setState(
                                                () =>
                                                    _peekPartnerId = partner.id,
                                              ),
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: overLimit
                                                      ? colors.rose.tintBg
                                                          .withValues(
                                                              alpha: 0.45)
                                                      : (_peekPartnerId ==
                                                              partner.id
                                                          ? colors.blue.tintBg
                                                              .withValues(
                                                                  alpha: 0.4)
                                                          : null),
                                                  border: overLimit
                                                      ? BorderDirectional(
                                                          start: BorderSide(
                                                            color: colors
                                                                .rose.primary,
                                                            width: 3,
                                                          ),
                                                        )
                                                      : null,
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 10,
                                                ),
                                                child: Row(
                                                  children: [
                                                    // 1. الكود
                                                    SizedBox(
                                                      width: 82,
                                                      child: Align(
                                                        alignment:
                                                            AlignmentDirectional
                                                                .centerStart,
                                                        child: _CodeBadge(
                                                          code: partner.code,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 2. العميل والتصنيف
                                                    Expanded(
                                                      flex: 3,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Flexible(
                                                                child: Text(
                                                                  partner
                                                                      .nameAr,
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
                                                              ),
                                                              if (partner
                                                                  .isDualRole) ...[
                                                                const SizedBox(
                                                                    width: 6),
                                                                _MiniTag(
                                                                  label:
                                                                      'مورد وعميل',
                                                                  palette: colors
                                                                      .indigo,
                                                                ),
                                                              ],
                                                            ],
                                                          ),
                                                          const SizedBox(
                                                              height: 2),
                                                          Text(
                                                            [
                                                              if (group != null)
                                                                group.nameAr,
                                                              if (partner
                                                                  .extraDescription
                                                                  .isNotEmpty)
                                                                partner
                                                                    .extraDescription,
                                                            ].join(' • '),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: textTheme
                                                                .labelSmall
                                                                ?.copyWith(
                                                              color: colors
                                                                  .textMuted,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 3. الموبايل والتوصيل
                                                    SizedBox(
                                                      width: 165,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            partner.phone.isEmpty
                                                                ? '—'
                                                                : partner.phone,
                                                            style: context
                                                                .tabularStyle(
                                                              textTheme
                                                                  .labelSmall
                                                                  ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                          ),
                                                          if (defAddr != null)
                                                            _MiniTag(
                                                              label:
                                                                  'توصيل: ${defAddr.area}',
                                                              palette:
                                                                  colors.teal,
                                                            )
                                                          else
                                                            Text(
                                                              'بدون توصيل',
                                                              style: textTheme
                                                                  .labelSmall
                                                                  ?.copyWith(
                                                                color: colors
                                                                    .textMuted,
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 4. التسعير والولاء
                                                    SizedBox(
                                                      width: 175,
                                                      child: Wrap(
                                                        spacing: 4,
                                                        runSpacing: 4,
                                                        children: [
                                                          _MiniTag(
                                                            label: partner
                                                                .priceTier
                                                                .labelAr,
                                                            palette:
                                                                colors.blue,
                                                          ),
                                                          if (partner
                                                                  .fixedDiscountPercent >
                                                              0)
                                                            _MiniTag(
                                                              label:
                                                                  '${partner.fixedDiscountPercent.toStringAsFixed(1)}%',
                                                              palette: colors
                                                                  .emerald,
                                                              tabular: true,
                                                            ),
                                                          if (partner
                                                                  .loyaltyPoints >
                                                              0)
                                                            _MiniTag(
                                                              label:
                                                                  '${WatadPartner.formatNumber(partner.loyaltyPoints.toDouble(), decimals: 0)} نقطة',
                                                              palette:
                                                                  colors.amber,
                                                              tabular: true,
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 5. مبيعات الشهر / السنة
                                                    SizedBox(
                                                      width: 155,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            '${WatadPartner.formatNumber(partner.performance.monthlySales, decimals: 0)} ج.م',
                                                            style: context
                                                                .tabularStyle(
                                                              textTheme
                                                                  .labelSmall
                                                                  ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                            ),
                                                          ),
                                                          Text(
                                                            'سنة: ${WatadPartner.formatNumber(partner.performance.yearlySales, decimals: 0)}',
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
                                                    // 6. الرصيد وحد الائتمان
                                                    SizedBox(
                                                      width: 175,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Wrap(
                                                            spacing: 4,
                                                            runSpacing: 2,
                                                            crossAxisAlignment:
                                                                WrapCrossAlignment
                                                                    .center,
                                                            children: [
                                                              Text(
                                                                '${WatadPartner.formatNumber(partner.receivableBalance)} ج.م',
                                                                style: context
                                                                    .tabularStyle(
                                                                  textTheme
                                                                      .labelSmall
                                                                      ?.copyWith(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color: overLimit
                                                                        ? colors
                                                                            .rose
                                                                            .primary
                                                                        : colors
                                                                            .textPrimary,
                                                                  ),
                                                                ),
                                                              ),
                                                              if (overLimit)
                                                                _MiniTag(
                                                                  label:
                                                                      'تجاوز الحد',
                                                                  palette:
                                                                      colors.rose,
                                                                ),
                                                            ],
                                                          ),
                                                          if (partner
                                                                  .allowCredit &&
                                                              partner
                                                                      .creditLimit >
                                                                  0) ...[
                                                            const SizedBox(
                                                                height: 4),
                                                            ClipRRect(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          2),
                                                              child:
                                                                  LinearProgressIndicator(
                                                                value: (partner
                                                                            .creditUsagePercent /
                                                                        100)
                                                                    .clamp(
                                                                  0.0,
                                                                  1.0,
                                                                ),
                                                                minHeight: 5,
                                                                backgroundColor:
                                                                    colors
                                                                        .panel,
                                                                valueColor:
                                                                    AlwaysStoppedAnimation<
                                                                        Color>(
                                                                  overLimit
                                                                      ? colors
                                                                          .rose
                                                                          .primary
                                                                      : colors
                                                                          .amber
                                                                          .primary,
                                                                ),
                                                              ),
                                                            ),
                                                          ] else
                                                            Text(
                                                              'نقدي فقط',
                                                              style: textTheme
                                                                  .labelSmall
                                                                  ?.copyWith(
                                                                color: colors
                                                                    .textMuted,
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 7. إجراءات
                                                    SizedBox(
                                                      width: 82,
                                                      child: Center(
                                                        child: IconButton(
                                                          onPressed: () =>
                                                              workspace
                                                                  .openPartnerEditorTab(
                                                            partnerId:
                                                                partner.id,
                                                            initialRole:
                                                                partner.role,
                                                            titleOverride:
                                                                'تعديل: ${partner.nameAr}',
                                                          ),
                                                          tooltip:
                                                              'تعديل في تبويب',
                                                          style: IconButton
                                                              .styleFrom(
                                                            tapTargetSize:
                                                                MaterialTapTargetSize
                                                                    .shrinkWrap,
                                                          ),
                                                          constraints:
                                                              const BoxConstraints
                                                                  .tightFor(
                                                            width: 34,
                                                            height: 34,
                                                          ),
                                                          padding:
                                                              EdgeInsets.zero,
                                                          icon: Icon(
                                                            Icons.edit_outlined,
                                                            size: 16,
                                                            color: colors
                                                                .textSecondary,
                                                          ),
                                                        ),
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
                      ...headerAndFilters,
                      SizedBox(height: 360, child: tableBox),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...headerAndFilters,
                  Expanded(child: tableBox),
                ],
              );
            },
          ),
        ),
        if (peekPartner != null)
          PartnerQuickPeekDrawer(
            partner: peekPartner,
            initialViewRole: PartnerRole.customer,
            onClose: () => setState(() => _peekPartnerId = null),
            onEditInTab: () {
              setState(() => _peekPartnerId = null);
              workspace.openPartnerEditorTab(
                partnerId: peekPartner.id,
                initialRole: peekPartner.role,
                titleOverride: 'تعديل: ${peekPartner.nameAr}',
              );
            },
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
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final String label;
  final String value;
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
          ],
        ),
      ),
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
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

class _QuickPill extends StatelessWidget {
  const _QuickPill({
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
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? colors.emerald.tintBg : colors.surface,
          border: Border.all(
            color: selected ? colors.emerald.tintBorder : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: selected ? colors.emerald.primary : colors.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _SortableCol extends StatelessWidget {
  const _SortableCol({
    this.width,
    required this.label,
    required this.active,
    required this.asc,
    required this.onTap,
  });

  final double? width;
  final String label;
  final bool active;
  final bool asc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final content = InkWell(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: active ? colors.emerald.primary : colors.textSecondary,
              ),
            ),
          ),
          if (active) ...[
            const SizedBox(width: 2),
            Icon(
              asc ? Icons.arrow_upward : Icons.arrow_downward,
              size: 12,
              color: colors.emerald.primary,
            ),
          ],
        ],
      ),
    );
    return width != null ? SizedBox(width: width, child: content) : content;
  }
}

class _PlainHeader extends StatelessWidget {
  const _PlainHeader(this.label, {this.center = false});

  final String label;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Text(
      label,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: colors.textSecondary,
          ),
    );
  }
}

class _CodeBadge extends StatelessWidget {
  const _CodeBadge({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        code,
        style: context.tabularStyle(
          Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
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
          fontWeight: FontWeight.w600,
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: tabular ? context.tabularStyle(style) : style,
      ),
    );
  }
}
