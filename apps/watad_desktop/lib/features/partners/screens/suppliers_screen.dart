import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../src/workspace/workspace_notifier.dart';
import '../models/partner_models.dart';
import '../providers/partner_groups_provider.dart';
import '../providers/partners_provider.dart';
import '../widgets/partner_quick_peek_drawer.dart';

enum _SupplierQuickFilter {
  all('الكل'),
  targetAchieved('حقق التارجت'),
  nearTarget('قرب التارجت'),
  dualRole('مورد وعميل'),
  inactive('موقوف');

  const _SupplierQuickFilter(this.labelAr);
  final String labelAr;
}

enum _SupplierSortCol { code, name, discount, monthlyPurchases, payable }

/// Suppliers Directory (`دليل الموردين`).
class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends ConsumerState<SuppliersScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _horizontalCtrl = ScrollController();

  String _query = '';
  String? _groupFilter;
  SupplierType? _typeFilter;
  PaymentPolicy? _policyFilter;
  _SupplierQuickFilter _quickFilter = _SupplierQuickFilter.all;
  _SupplierSortCol _sortCol = _SupplierSortCol.code;
  bool _sortAsc = true;

  String? _peekPartnerId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _horizontalCtrl.dispose();
    super.dispose();
  }

  void _toggleSort(_SupplierSortCol col) {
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

    final allSuppliers = partnersNotifier.suppliersList;
    final supplierGroups =
        groupsNotifier.groupsForKind(PartnerGroupKind.supplierGroup);

    // KPIs
    final totalCount = allSuppliers.length;
    final totalPayable = allSuppliers.fold<double>(
      0,
      (sum, p) => sum + p.payableBalance,
    );
    final totalMonthlyPurchases = allSuppliers.fold<double>(
      0,
      (sum, p) => sum + p.performance.monthlyPurchases,
    );
    final achievedTargetCount = allSuppliers
        .where((p) => p.monthlyPurchaseTargetPercent >= 100)
        .length;

    // Filter
    final q = _query.trim().toLowerCase();
    final filtered = allSuppliers.where((p) {
      if (_groupFilter != null && p.supplierGroupId != _groupFilter) {
        return false;
      }
      if (_typeFilter != null && p.supplierType != _typeFilter) {
        return false;
      }
      if (_policyFilter != null && p.paymentPolicy != _policyFilter) {
        return false;
      }
      switch (_quickFilter) {
        case _SupplierQuickFilter.all:
          break;
        case _SupplierQuickFilter.targetAchieved:
          if (p.monthlyPurchaseTargetPercent < 100) return false;
        case _SupplierQuickFilter.nearTarget:
          final pct = p.monthlyPurchaseTargetPercent;
          if (pct < 80 || pct >= 100) return false;
        case _SupplierQuickFilter.dualRole:
          if (!p.isDualRole) return false;
        case _SupplierQuickFilter.inactive:
          if (p.isActive) return false;
      }
      if (q.isEmpty) return true;
      final repMatch = p.contacts.any(
        (c) =>
            c.name.toLowerCase().contains(q) ||
            c.phone.toLowerCase().contains(q),
      );
      return p.code.toLowerCase().contains(q) ||
          p.nameAr.toLowerCase().contains(q) ||
          p.tradeName.toLowerCase().contains(q) ||
          p.extraDescription.toLowerCase().contains(q) ||
          p.phone.toLowerCase().contains(q) ||
          repMatch;
    }).toList();

    filtered.sort((a, b) {
      final cmp = switch (_sortCol) {
        _SupplierSortCol.code => a.code.compareTo(b.code),
        _SupplierSortCol.name => a.nameAr.compareTo(b.nameAr),
        _SupplierSortCol.discount => a.rebateAgreement.invoiceDiscountPercent
            .compareTo(b.rebateAgreement.invoiceDiscountPercent),
        _SupplierSortCol.monthlyPurchases =>
          a.performance.monthlyPurchases.compareTo(b.performance.monthlyPurchases),
        _SupplierSortCol.payable => a.payableBalance.compareTo(b.payableBalance),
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
                          color: colors.indigo.tintBg,
                          border: Border.all(
                            color: colors.indigo.tintBorder,
                            width: 1,
                          ),
                          borderRadius:
                              BorderRadius.circular(spacing.borderRadius),
                        ),
                        child: Icon(
                          Icons.local_shipping_outlined,
                          size: 18,
                          color: colors.indigo.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('دليل الموردين', style: textTheme.titleLarge),
                          Text(
                            'إجمالي $totalCount مورد مسجل • عرض ${filtered.length}',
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
                      initialRole: PartnerRole.supplier,
                      titleOverride: 'مورد جديد',
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('+ إضافة مورد جديد'),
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
                        label: 'إجمالي الموردين',
                        value: '$totalCount',
                        palette: colors.blue,
                        selected: _quickFilter == _SupplierQuickFilter.all,
                        onTap: () => setState(
                          () => _quickFilter = _SupplierQuickFilter.all,
                        ),
                      ),
                      _KpiCard(
                        width: cardW,
                        label: 'إجمالي المستحق للموردين',
                        value:
                            '${WatadPartner.formatNumber(totalPayable)} ج.م',
                        palette: colors.indigo,
                        selected: false,
                        onTap: () => _toggleSort(_SupplierSortCol.payable),
                      ),
                      _KpiCard(
                        width: cardW,
                        label: 'إجمالي مشتريات الشهر',
                        value:
                            '${WatadPartner.formatNumber(totalMonthlyPurchases)} ج.م',
                        palette: colors.emerald,
                        selected: false,
                        onTap: () =>
                            _toggleSort(_SupplierSortCol.monthlyPurchases),
                      ),
                      _KpiCard(
                        width: cardW,
                        label: 'موردون حققوا التارجت',
                        value: '$achievedTargetCount',
                        palette: colors.teal,
                        selected: _quickFilter ==
                            _SupplierQuickFilter.targetAchieved,
                        onTap: () => setState(() {
                          _quickFilter = _quickFilter ==
                                  _SupplierQuickFilter.targetAchieved
                              ? _SupplierQuickFilter.all
                              : _SupplierQuickFilter.targetAchieved;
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
                      hintText: 'كود، اسم، وصف إضافي، موبايل، اسم المندوب...',
                      prefixIcon: Icon(
                        Icons.search_outlined,
                        size: 16,
                        color: colors.textMuted,
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  _FilterDropdown<String?>(
                    value: supplierGroups.any((g) => g.id == _groupFilter)
                        ? _groupFilter
                        : null,
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('كل المجموعات'),
                      ),
                      for (final g in supplierGroups)
                        DropdownMenuItem<String?>(
                          value: g.id,
                          child: Text('${g.code} ${g.nameAr}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _groupFilter = v),
                  ),
                  _FilterDropdown<SupplierType?>(
                    value: _typeFilter,
                    items: [
                      const DropdownMenuItem<SupplierType?>(
                        value: null,
                        child: Text('كل الأنواع'),
                      ),
                      for (final t in SupplierType.values)
                        DropdownMenuItem<SupplierType?>(
                          value: t,
                          child: Text(t.labelAr),
                        ),
                    ],
                    onChanged: (v) => setState(() => _typeFilter = v),
                  ),
                  _FilterDropdown<PaymentPolicy?>(
                    value: _policyFilter,
                    items: [
                      const DropdownMenuItem<PaymentPolicy?>(
                        value: null,
                        child: Text('كل سياسات السداد'),
                      ),
                      for (final p in PaymentPolicy.values)
                        DropdownMenuItem<PaymentPolicy?>(
                          value: p,
                          child: Text(p.labelAr),
                        ),
                    ],
                    onChanged: (v) => setState(() => _policyFilter = v),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Quick Pills
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final pill in _SupplierQuickFilter.values) ...[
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
                                // Table Header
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
                                            _sortCol == _SupplierSortCol.code,
                                        asc: _sortAsc,
                                        onTap: () =>
                                            _toggleSort(_SupplierSortCol.code),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        flex: 3,
                                        child: _SortableCol(
                                          label: 'المورد والتصنيف',
                                          active:
                                              _sortCol == _SupplierSortCol.name,
                                          asc: _sortAsc,
                                          onTap: () => _toggleSort(
                                            _SupplierSortCol.name,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const SizedBox(
                                        width: 165,
                                        child: _PlainHeader('التواصل والمندوب'),
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        width: 185,
                                        child: _SortableCol(
                                          label: 'الخصم والتارجت',
                                          active: _sortCol ==
                                              _SupplierSortCol.discount,
                                          asc: _sortAsc,
                                          onTap: () => _toggleSort(
                                            _SupplierSortCol.discount,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        width: 155,
                                        child: _SortableCol(
                                          label: 'مشتريات الشهر / السنة',
                                          active: _sortCol ==
                                              _SupplierSortCol.monthlyPurchases,
                                          asc: _sortAsc,
                                          onTap: () => _toggleSort(
                                            _SupplierSortCol.monthlyPurchases,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      SizedBox(
                                        width: 145,
                                        child: _SortableCol(
                                          label: 'الرصيد المستحق',
                                          active: _sortCol ==
                                              _SupplierSortCol.payable,
                                          asc: _sortAsc,
                                          onTap: () => _toggleSort(
                                            _SupplierSortCol.payable,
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
                                            'لا يوجد موردون مطابقون لخيارات البحث.',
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
                                                .byId(partner.supplierGroupId);
                                            final rep = partner.primaryContact;
                                            final targetPct = partner
                                                .monthlyPurchaseTargetPercent;
                                            final achieved = targetPct >= 100;
                                            final targetPalette = achieved
                                                ? colors.emerald
                                                : (targetPct >= 80
                                                    ? colors.blue
                                                    : colors.amber);

                                            return InkWell(
                                              onTap: () => setState(
                                                () =>
                                                    _peekPartnerId = partner.id,
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 10,
                                                ),
                                                color: _peekPartnerId ==
                                                        partner.id
                                                    ? colors.blue.tintBg
                                                        .withValues(alpha: 0.4)
                                                    : null,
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
                                                    // 2. المورد والتصنيف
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
                                                                    color: partner
                                                                            .isActive
                                                                        ? colors
                                                                            .textPrimary
                                                                        : colors
                                                                            .textMuted,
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
                                                              if (!partner
                                                                  .isActive) ...[
                                                                const SizedBox(
                                                                    width: 6),
                                                                _MiniTag(
                                                                  label:
                                                                      'موقوف',
                                                                  palette:
                                                                      colors.rose,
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
                                                    // 3. التواصل والمندوب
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
                                                          Text(
                                                            rep?.name ??
                                                                'بدون مندوب',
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
                                                    // 4. الخصم والتارجت
                                                    SizedBox(
                                                      width: 185,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              _MiniTag(
                                                                label:
                                                                    'خصم ${partner.rebateAgreement.invoiceDiscountPercent.toStringAsFixed(1)}%',
                                                                palette: colors
                                                                    .blue,
                                                                tabular: true,
                                                              ),
                                                              const SizedBox(
                                                                  width: 6),
                                                              if (partner
                                                                      .rebateAgreement
                                                                      .monthlyTarget >
                                                                  0)
                                                                Text(
                                                                  '${targetPct.toStringAsFixed(0)}%',
                                                                  style: context
                                                                      .tabularStyle(
                                                                    textTheme
                                                                        .labelSmall
                                                                        ?.copyWith(
                                                                      color: targetPalette
                                                                          .primary,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                    ),
                                                                  ),
                                                                ),
                                                            ],
                                                          ),
                                                          if (partner
                                                                  .rebateAgreement
                                                                  .monthlyTarget >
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
                                                                value: (targetPct /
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
                                                                  targetPalette
                                                                      .primary,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    // 5. مشتريات الشهر / السنة
                                                    SizedBox(
                                                      width: 155,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            '${WatadPartner.formatNumber(partner.performance.monthlyPurchases, decimals: 0)} ج.م',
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
                                                            'سنة: ${WatadPartner.formatNumber(partner.performance.yearlyPurchases, decimals: 0)}',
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
                                                    // 6. الرصيد المستحق
                                                    SizedBox(
                                                      width: 145,
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            '${WatadPartner.formatNumber(partner.payableBalance)} ج.م',
                                                            style: context
                                                                .tabularStyle(
                                                              textTheme
                                                                  .labelSmall
                                                                  ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: partner
                                                                            .payableBalance >
                                                                        0
                                                                    ? colors
                                                                        .indigo
                                                                        .primary
                                                                    : colors
                                                                        .textSecondary,
                                                              ),
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                              height: 2),
                                                          _MiniTag(
                                                            label: partner
                                                                .paymentPolicy
                                                                .labelAr,
                                                            palette: partner
                                                                        .paymentPolicy ==
                                                                    PaymentPolicy
                                                                        .cash
                                                                ? colors.emerald
                                                                : colors.blue,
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
            initialViewRole: PartnerRole.supplier,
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
          color: selected ? colors.indigo.tintBg : colors.surface,
          border: Border.all(
            color: selected ? colors.indigo.tintBorder : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: selected ? colors.indigo.primary : colors.textSecondary,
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
                color: active ? colors.indigo.primary : colors.textSecondary,
              ),
            ),
          ),
          if (active) ...[
            const SizedBox(width: 2),
            Icon(
              asc ? Icons.arrow_upward : Icons.arrow_downward,
              size: 12,
              color: colors.indigo.primary,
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
