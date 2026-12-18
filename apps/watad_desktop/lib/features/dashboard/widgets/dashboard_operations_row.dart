import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../models/dashboard_models.dart';
import 'dashboard_formatters.dart';

/// Live POS & Shifts Monitor Card.
class LiveShiftsCard extends StatelessWidget {
  const LiveShiftsCard({
    super.key,
    required this.shifts,
    this.onShiftTap,
  });

  final List<LiveShiftItem> shifts;
  final VoidCallback? onShiftTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm + 2,
            ),
            decoration: BoxDecoration(
              color: colors.panel,
              border: Border(bottom: BorderSide(color: colors.border, width: 1)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.point_of_sale_outlined,
                  size: 15,
                  color: colors.teal.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'مراقبة نقاط البيع والورديات',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${shifts.length} نقاط',
                  style: context.tabularStyle(textTheme.labelSmall),
                ),
              ],
            ),
          ),
          // Table Header
          Container(
            color: colors.tableHeader,
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text('النقطة', style: textTheme.labelSmall),
                ),
                Expanded(
                  flex: 3,
                  child: Text('الكاشير', style: textTheme.labelSmall),
                ),
                Expanded(
                  flex: 2,
                  child: Text('البدء', style: textTheme.labelSmall),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'مبيعات الدرج',
                    textAlign: TextAlign.end,
                    style: textTheme.labelSmall,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: Text(
                    'المزامنة',
                    textAlign: TextAlign.end,
                    style: textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: colors.border),
          for (var i = 0; i < shifts.length; i++) ...[
            InkWell(
              onTap: onShiftTap,
              child: _ShiftRow(shift: shifts[i], isAlt: i.isOdd),
            ),
            if (i < shifts.length - 1)
              Divider(height: 1, thickness: 1, color: colors.border),
          ],
        ],
      ),
    );
  }
}

class _ShiftRow extends StatelessWidget {
  const _ShiftRow({
    required this.shift,
    required this.isAlt,
  });

  final LiveShiftItem shift;
  final bool isAlt;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final statusPalette = shift.isOnline ? colors.emerald : colors.amber;

    return Container(
      color: isAlt ? colors.tableRowAlt : colors.surface,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm + 1,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              shift.terminalCode,
              style: context.tabularStyle(
                textTheme.bodySmall?.copyWith(
                  color: colors.teal.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              shift.cashierName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.textPrimary),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              shift.shiftStart,
              style: context.tabularStyle(textTheme.labelSmall),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              DashboardFormatters.formatEgp(shift.drawerSalesEgp),
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tabularStyle(
                textTheme.bodySmall?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: statusPalette.tintBg,
                  border: Border.all(
                    color: statusPalette.tintBorder,
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  shift.isOnline ? 'مفتوحة' : 'مغلقة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: statusPalette.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tabbed Smart Actionable Alerts Card (`نواقص المخزون`, `قرب الصلاحية`,
/// `تجاوزات الكاشير`).
class SmartAlertsCard extends StatelessWidget {
  const SmartAlertsCard({
    super.key,
    required this.selectedTab,
    required this.onTabChanged,
    required this.stockAlerts,
    required this.expiryAlerts,
    required this.auditAlerts,
  });

  final DashboardAlertsTab selectedTab;
  final ValueChanged<DashboardAlertsTab> onTabChanged;
  final List<StockAlertItem> stockAlerts;
  final List<ExpiryAlertItem> expiryAlerts;
  final List<AuditAlertItem> auditAlerts;

  int _countFor(DashboardAlertsTab tab) {
    return switch (tab) {
      DashboardAlertsTab.lowStock => stockAlerts.length,
      DashboardAlertsTab.nearExpiry => expiryAlerts.length,
      DashboardAlertsTab.auditOverrides => auditAlerts.length,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.md,
              vertical: spacing.sm,
            ),
            decoration: BoxDecoration(
              color: colors.panel,
              border: Border(bottom: BorderSide(color: colors.border, width: 1)),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final tab in DashboardAlertsTab.values)
                  _AlertTabPill(
                    tab: tab,
                    count: _countFor(tab),
                    isSelected: selectedTab == tab,
                    onTap: () => onTabChanged(tab),
                  ),
              ],
            ),
          ),
          if (selectedTab == DashboardAlertsTab.lowStock)
            for (var i = 0; i < stockAlerts.length; i++) ...[
              _StockAlertRow(item: stockAlerts[i]),
              if (i < stockAlerts.length - 1)
                Divider(height: 1, thickness: 1, color: colors.border),
            ]
          else if (selectedTab == DashboardAlertsTab.nearExpiry)
            for (var i = 0; i < expiryAlerts.length; i++) ...[
              _ExpiryAlertRow(item: expiryAlerts[i]),
              if (i < expiryAlerts.length - 1)
                Divider(height: 1, thickness: 1, color: colors.border),
            ]
          else
            for (var i = 0; i < auditAlerts.length; i++) ...[
              _AuditAlertRow(item: auditAlerts[i], textTheme: textTheme),
              if (i < auditAlerts.length - 1)
                Divider(height: 1, thickness: 1, color: colors.border),
            ],
        ],
      ),
    );
  }
}

class _AlertTabPill extends StatelessWidget {
  const _AlertTabPill({
    required this.tab,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  final DashboardAlertsTab tab;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final palette = tab.tone.resolve(colors);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? palette.tintBg : colors.surface,
          border: Border.all(
            color: isSelected ? palette.tintBorder : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tab.labelAr,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: isSelected ? palette.primary : colors.textSecondary,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected ? palette.primary : colors.panel,
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                '$count',
                style: context.tabularStyle(
                  Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: isSelected ? colors.onAccent : colors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockAlertRow extends StatelessWidget {
  const _StockAlertRow({required this.item});

  final StockAlertItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final ratio = (item.currentQty / item.minQty).clamp(0.0, 1.0);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm + 1,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  item.sku,
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${item.currentQty} / ${item.minQty} ${item.unit}',
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      color: colors.amber.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 4,
                    backgroundColor: colors.panel,
                    valueColor: AlwaysStoppedAnimation(colors.amber.primary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpiryAlertRow extends StatelessWidget {
  const _ExpiryAlertRow({required this.item});

  final ExpiryAlertItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm + 1,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'تشغيلة: ${item.batchCode} • الكمية: ${item.qtyAtRisk}',
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: colors.rose.tintBg,
              border: Border.all(color: colors.rose.tintBorder, width: 1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'باقي ${item.daysRemaining} أيام',
              style: context.tabularStyle(
                textTheme.labelSmall?.copyWith(
                  color: colors.rose.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditAlertRow extends StatelessWidget {
  const _AuditAlertRow({
    required this.item,
    required this.textTheme,
  });

  final AuditAlertItem item;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final palette = item.tone.resolve(colors);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm + 1,
      ),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 145),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: palette.tintBg,
                border: Border.all(color: palette.tintBorder, width: 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                item.actionType,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  color: palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.cashierName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'اعتماد: ${item.supervisorName} • ${item.time}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
            Text(
              item.amountEgp > 0 ? DashboardFormatters.formatEgp(item.amountEgp) : 'تدقيق',
              style: context.tabularStyle(
                textTheme.bodySmall?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
