import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../models/partner_models.dart';
import '../providers/partner_groups_provider.dart';

/// Slide-over Quick Peek Drawer (`450px`, solid matte, `Esc` to close)
/// showing full partner identity, monthly/yearly performance & targets,
/// supplier rebate agreements or customer credit/addresses, and full-tab edit CTA.
class PartnerQuickPeekDrawer extends ConsumerStatefulWidget {
  const PartnerQuickPeekDrawer({
    super.key,
    required this.partner,
    required this.initialViewRole,
    required this.onClose,
    required this.onEditInTab,
  });

  final WatadPartner partner;
  final PartnerRole initialViewRole;
  final VoidCallback onClose;
  final VoidCallback onEditInTab;

  @override
  ConsumerState<PartnerQuickPeekDrawer> createState() =>
      _PartnerQuickPeekDrawerState();
}

class _PartnerQuickPeekDrawerState
    extends ConsumerState<PartnerQuickPeekDrawer> {
  late bool _showSupplierTab;

  @override
  void initState() {
    super.initState();
    _showSupplierTab = _resolveInitialTab();
  }

  @override
  void didUpdateWidget(covariant PartnerQuickPeekDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.partner.id != widget.partner.id ||
        oldWidget.initialViewRole != widget.initialViewRole) {
      _showSupplierTab = _resolveInitialTab();
    }
  }

  bool _resolveInitialTab() {
    if (!widget.partner.isDualRole) {
      return widget.partner.isSupplier;
    }
    return widget.initialViewRole != PartnerRole.customer;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final p = widget.partner;
    final groupsNotifier = ref.read(partnerGroupsProvider.notifier);
    final supGroup = groupsNotifier.byId(p.supplierGroupId);
    final cusGroup = groupsNotifier.byId(p.customerGroupId);

    final rolePalette = switch (p.role) {
      PartnerRole.supplier => colors.blue,
      PartnerRole.customer => colors.emerald,
      PartnerRole.both => colors.indigo,
    };

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Container(
              width: 450,
              height: double.infinity,
              decoration: BoxDecoration(
                color: colors.panel,
                border: BorderDirectional(
                  start: BorderSide(color: colors.borderStrong, width: 1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Container(
                    padding: EdgeInsets.all(spacing.md),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border(
                        bottom: BorderSide(color: colors.border, width: 1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: rolePalette.tintBg,
                                border: Border.all(
                                  color: rolePalette.tintBorder,
                                  width: 1,
                                ),
                                borderRadius: BorderRadius.circular(
                                  spacing.borderRadius,
                                ),
                              ),
                              child: Icon(
                                p.isDualRole
                                    ? Icons.swap_horiz_outlined
                                    : (p.isSupplier
                                        ? Icons.local_shipping_outlined
                                        : Icons.person_outline),
                                color: rolePalette.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      _Badge(
                                        label: p.code,
                                        palette: colors.blue,
                                        tabular: true,
                                      ),
                                      const SizedBox(width: 6),
                                      _Badge(
                                        label: p.role.labelAr,
                                        palette: rolePalette,
                                      ),
                                      if (!p.isActive) ...[
                                        const SizedBox(width: 6),
                                        _Badge(
                                          label: 'موقوف',
                                          palette: colors.rose,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    p.nameAr,
                                    style: textTheme.titleMedium,
                                  ),
                                  if (p.extraDescription.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      p.extraDescription,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            WatadAuditHistoryButton(
                              module: AuditModule.partners,
                              entityType: 'partner',
                              entityId: p.id,
                              entityCode: p.code,
                              entityTitle: p.nameAr,
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: widget.onClose,
                              tooltip: 'إغلاق (Esc)',
                              icon: Icon(
                                Icons.close,
                                size: 18,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            if (p.phone.isNotEmpty)
                              _IconMeta(
                                icon: Icons.phone_outlined,
                                text: p.phone,
                                tabular: true,
                              ),
                            if (supGroup != null && p.isSupplier)
                              _IconMeta(
                                icon: Icons.folder_outlined,
                                text: '${supGroup.code} ${supGroup.nameAr}',
                              ),
                            if (cusGroup != null && p.isCustomer)
                              _IconMeta(
                                icon: Icons.groups_outlined,
                                text: '${cusGroup.code} ${cusGroup.nameAr}',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Scrollable Body
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(spacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (p.isDualRole) ...[
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                border: Border.all(
                                  color: colors.border,
                                  width: 1,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _RoleSegment(
                                      label: 'أداء التوريد والمشتريات',
                                      selected: _showSupplierTab,
                                      onTap: () => setState(
                                        () => _showSupplierTab = true,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: _RoleSegment(
                                      label: 'أداء المبيعات والائتمان',
                                      selected: !_showSupplierTab,
                                      onTap: () => setState(
                                        () => _showSupplierTab = false,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Balances Strip
                          Row(
                            children: [
                              if (p.isSupplier)
                                Expanded(
                                  child: _SummaryStatBox(
                                    label: 'مستحق له (مورد)',
                                    value:
                                        '${WatadProductFormat.money(p.payableBalance)} ج.م',
                                    palette: colors.indigo,
                                  ),
                                ),
                              if (p.isSupplier && p.isCustomer)
                                const SizedBox(width: 8),
                              if (p.isCustomer)
                                Expanded(
                                  child: _SummaryStatBox(
                                    label: 'مستحق عليه (آجل)',
                                    value:
                                        '${WatadProductFormat.money(p.receivableBalance)} ج.م',
                                    palette: p.isOverCreditLimit
                                        ? colors.rose
                                        : colors.amber,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Monthly & Yearly Performance & Target Card
                          _PerformanceCard(
                            partner: p,
                            asSupplier: _showSupplierTab,
                          ),
                          const SizedBox(height: 12),

                          if (_showSupplierTab && p.isSupplier) ...[
                            _SupplierRebateStrip(partner: p),
                            const SizedBox(height: 12),
                            _ContactsSection(contacts: p.contacts),
                          ] else if (p.isCustomer) ...[
                            if (p.cashierPopupNote.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: p.isOverCreditLimit
                                      ? colors.rose.tintBg
                                      : colors.amber.tintBg,
                                  border: Border.all(
                                    color: p.isOverCreditLimit
                                        ? colors.rose.tintBorder
                                        : colors.amber.tintBorder,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.campaign_outlined,
                                      size: 16,
                                      color: p.isOverCreditLimit
                                          ? colors.rose.primary
                                          : colors.amber.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        p.cashierPopupNote,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: p.isOverCreditLimit
                                              ? colors.rose.primary
                                              : colors.amber.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            _CustomerCreditCard(partner: p),
                            const SizedBox(height: 12),
                            _DeliveryAddressesSection(
                              addresses: p.deliveryAddresses,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // Sticky Footer
                  Container(
                    padding: EdgeInsets.all(spacing.md),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border(
                        top: BorderSide(color: colors.border, width: 1),
                      ),
                    ),
                    child: FilledButton.icon(
                      onPressed: widget.onEditInTab,
                      icon: const Icon(Icons.open_in_new_outlined, size: 16),
                      label: const Text('فتح التعديل في تبويب كامل'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    );
  }
}

class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({
    required this.partner,
    required this.asSupplier,
  });

  final WatadPartner partner;
  final bool asSupplier;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final perf = partner.performance;

    final monthlyActual =
        asSupplier ? perf.monthlyPurchases : perf.monthlySales;
    final yearlyActual = asSupplier ? perf.yearlyPurchases : perf.yearlySales;
    final monthlyTarget = asSupplier
        ? partner.rebateAgreement.monthlyTarget
        : perf.monthlyTargetSales;
    final yearlyTarget = asSupplier
        ? partner.rebateAgreement.yearlyTarget
        : perf.yearlyTargetSales;
    final monthlyPct = asSupplier
        ? partner.monthlyPurchaseTargetPercent
        : partner.monthlySalesTargetPercent;
    final yearlyPct = asSupplier
        ? partner.yearlyPurchaseTargetPercent
        : partner.yearlySalesTargetPercent;

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.bar_chart_outlined,
                size: 16,
                color: colors.emerald.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  asSupplier
                      ? 'أداء المشتريات والتارجت'
                      : 'أداء المبيعات والطلبات',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${perf.yearlyOrdersCount} فاتورة/سنة',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SummaryStatBox(
                  label: 'الشهر الحالي',
                  value: '${WatadProductFormat.money(monthlyActual)} ج.م',
                  palette: colors.blue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryStatBox(
                  label: 'السنة الحالية',
                  value: '${WatadProductFormat.money(yearlyActual)} ج.م',
                  palette: colors.emerald,
                ),
              ),
            ],
          ),
          if (monthlyTarget > 0) ...[
            const SizedBox(height: 12),
            _TargetProgressRow(
              title: 'التارجت الشهري',
              actual: monthlyActual,
              target: monthlyTarget,
              percent: monthlyPct,
            ),
          ],
          if (yearlyTarget > 0) ...[
            const SizedBox(height: 10),
            _TargetProgressRow(
              title: 'التارجت السنوي',
              actual: yearlyActual,
              target: yearlyTarget,
              percent: yearlyPct,
            ),
          ],
        ],
      ),
    );
  }
}

class _TargetProgressRow extends StatelessWidget {
  const _TargetProgressRow({
    required this.title,
    required this.actual,
    required this.target,
    required this.percent,
  });

  final String title;
  final double actual;
  final double target;
  final double percent;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final achieved = percent >= 100;
    final barPalette = achieved
        ? colors.emerald
        : (percent >= 80 ? colors.blue : colors.amber);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 2,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              title,
              style: textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '${WatadProductFormat.money(actual, decimals: 0)} / ${WatadProductFormat.money(target, decimals: 0)} ج.م (${percent.toStringAsFixed(1)}%)',
              style: context.tabularStyle(
                textTheme.labelSmall?.copyWith(
                  color: barPalette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: (percent / 100).clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: colors.panel,
            valueColor: AlwaysStoppedAnimation<Color>(barPalette.primary),
          ),
        ),
      ],
    );
  }
}

class _SupplierRebateStrip extends StatelessWidget {
  const _SupplierRebateStrip({required this.partner});

  final WatadPartner partner;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final r = partner.rebateAgreement;

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('الخصومات والتعاقد', style: textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Badge(
                label:
                    'خصم فاتورة ${r.invoiceDiscountPercent.toStringAsFixed(1)}%',
                palette: colors.blue,
                tabular: true,
              ),
              _Badge(
                label:
                    'تعجيل سداد ${r.earlyPaymentDiscountPercent.toStringAsFixed(1)}%',
                palette: colors.teal,
                tabular: true,
              ),
              _Badge(
                label: 'بونص تارجت ${r.targetBonusPercent.toStringAsFixed(1)}%',
                palette: colors.emerald,
                tabular: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'إجمالي الخصومات المكتسبة:',
                style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
              ),
              Text(
                '${WatadProductFormat.money(partner.performance.totalDiscountsEarned)} ج.م',
                style: context.tabularStyle(
                  textTheme.labelMedium?.copyWith(
                    color: colors.emerald.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (partner.estimatedYearlyBonusAmount > 0) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'البونص السنوي المتوقع:',
                  style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
                Text(
                  '${WatadProductFormat.money(partner.estimatedYearlyBonusAmount)} ج.م',
                  style: context.tabularStyle(
                    textTheme.labelMedium?.copyWith(
                      color: colors.indigo.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ContactsSection extends StatelessWidget {
  const _ContactsSection({required this.contacts});

  final List<PartnerContactPerson> contacts;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('مسؤولو التواصل والمناديب', style: textTheme.titleSmall),
          const SizedBox(height: 8),
          if (contacts.isEmpty)
            Text(
              'لا توجد بيانات مناديب مسجلة.',
              style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
            )
          else
            for (final c in contacts) ...[
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                c.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (c.isPrimary) ...[
                              const SizedBox(width: 6),
                              _Badge(
                                label: 'أساسي',
                                palette: colors.emerald,
                              ),
                            ],
                          ],
                        ),
                        Text(
                          c.roleTitle,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    c.phone,
                    style: context.tabularStyle(textTheme.labelSmall),
                  ),
                ],
              ),
              if (c != contacts.last) Divider(height: 12, color: colors.border),
            ],
        ],
      ),
    );
  }
}

class _CustomerCreditCard extends StatelessWidget {
  const _CustomerCreditCard({required this.partner});

  final WatadPartner partner;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('سياسة التسعير والائتمان والولاء', style: textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Badge(
                label: 'شريحة: ${partner.priceTier.labelAr}',
                palette: colors.blue,
              ),
              if (partner.fixedDiscountPercent > 0)
                _Badge(
                  label:
                      'خصم ${partner.fixedDiscountPercent.toStringAsFixed(1)}%',
                  palette: colors.emerald,
                  tabular: true,
                ),
              if (partner.loyaltyPoints > 0)
                _Badge(
                  label:
                      '${WatadProductFormat.money(partner.loyaltyPoints.toDouble(), decimals: 0)} نقطة ولاء',
                  palette: colors.amber,
                  tabular: true,
                ),
            ],
          ),
          if (partner.allowCredit && partner.creditLimit > 0) ...[
            const SizedBox(height: 12),
            _TargetProgressRow(
              title: 'استهلاك حد الائتمان',
              actual: partner.receivableBalance,
              target: partner.creditLimit,
              percent: partner.creditUsagePercent,
            ),
          ],
        ],
      ),
    );
  }
}

class _DeliveryAddressesSection extends StatelessWidget {
  const _DeliveryAddressesSection({required this.addresses});

  final List<PartnerDeliveryAddress> addresses;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('عناوين التوصيل', style: textTheme.titleSmall),
          const SizedBox(height: 8),
          if (addresses.isEmpty)
            Text(
              'لا توجد عناوين توصيل مسجلة.',
              style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
            )
          else
            for (final a in addresses) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                '${a.label} — ${a.area}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (a.isDefault) ...[
                              const SizedBox(width: 6),
                              _Badge(
                                label: 'افتراضي',
                                palette: colors.emerald,
                              ),
                            ],
                          ],
                        ),
                        if (a.streetDetails.isNotEmpty)
                          Text(
                            a.streetDetails,
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    a.deliveryFee > 0
                        ? '${WatadProductFormat.money(a.deliveryFee, decimals: 0)} ج.م'
                        : 'مجاني',
                    style: context.tabularStyle(textTheme.labelSmall),
                  ),
                ],
              ),
              if (a != addresses.last)
                Divider(height: 12, color: colors.border),
            ],
        ],
      ),
    );
  }
}

class _RoleSegment extends StatelessWidget {
  const _RoleSegment({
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
      borderRadius: BorderRadius.circular(3),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? colors.indigo.tintBg : Colors.transparent,
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: textTheme.labelSmall?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.indigo.primary : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _SummaryStatBox extends StatelessWidget {
  const _SummaryStatBox({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: context.tabularStyle(
              textTheme.titleSmall?.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.palette,
    this.tabular = false,
  });

  final String label;
  final WatadSemanticPalette palette;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final baseStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: palette.primary,
          fontWeight: FontWeight.w600,
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: tabular ? context.tabularStyle(baseStyle) : baseStyle,
      ),
    );
  }
}

class _IconMeta extends StatelessWidget {
  const _IconMeta({
    required this.icon,
    required this.text,
    this.tabular = false,
  });

  final IconData icon;
  final String text;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: colors.textSecondary,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: colors.textMuted),
        const SizedBox(width: 4),
        Text(text, style: tabular ? context.tabularStyle(style) : style),
      ],
    );
  }
}

abstract final class WatadProductFormat {
  static String money(double value, {int decimals = 2}) {
    return WatadPartner.formatNumber(value, decimals: decimals);
  }
}
