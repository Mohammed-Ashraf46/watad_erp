import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../models/dashboard_models.dart';
import 'dashboard_formatters.dart';

/// Top Moving Products Card (40% on wide screens).
class TopProductsCard extends StatelessWidget {
  const TopProductsCard({
    super.key,
    required this.products,
  });

  final List<TopProductItem> products;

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
                  Icons.local_fire_department_outlined,
                  size: 15,
                  color: colors.emerald.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'الأصناف الأكثر حركة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: 8),
                Text('أعلى 6 أصناف', style: textTheme.labelSmall),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(spacing.md),
            child: Column(
              children: [
                for (var i = 0; i < products.length; i++) ...[
                  _TopProductRow(item: products[i]),
                  if (i < products.length - 1) const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopProductRow extends StatelessWidget {
  const _TopProductRow({required this.item});

  final TopProductItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final palette = item.tone.resolve(colors);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.tintBg,
                border: Border.all(color: palette.tintBorder, width: 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${item.rank}',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: palette.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${item.qtySold} وحدة',
              style: context.tabularStyle(
                textTheme.labelSmall?.copyWith(color: colors.textMuted),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              DashboardFormatters.formatEgp(item.totalEgp),
              style: context.tabularStyle(
                textTheme.bodySmall?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: item.ratio.clamp(0.0, 1.0),
            minHeight: 4,
            backgroundColor: colors.panel,
            valueColor: AlwaysStoppedAnimation(palette.primary),
          ),
        ),
      ],
    );
  }
}

/// Recent Transactions Table (60% on wide screens) with row click to open
/// [WatadQuickPeekDrawer].
class RecentTransactionsCard extends StatelessWidget {
  const RecentTransactionsCard({
    super.key,
    required this.transactions,
    required this.selectedCode,
    required this.onSelectTransaction,
  });

  final List<RecentTransactionItem> transactions;
  final String? selectedCode;
  final ValueChanged<RecentTransactionItem> onSelectTransaction;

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
                  Icons.receipt_long_outlined,
                  size: 15,
                  color: colors.blue.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'أحدث الحركات والفواتير',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'اضغط على أي صف للمعاينة السريعة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
                  ),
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
                  flex: 3,
                  child: Text('رقم الحركة', style: textTheme.labelSmall),
                ),
                Expanded(
                  flex: 2,
                  child: Text('النوع', style: textTheme.labelSmall),
                ),
                Expanded(
                  flex: 3,
                  child: Text('الكاشير / الطرف', style: textTheme.labelSmall),
                ),
                Expanded(
                  flex: 2,
                  child: Text('الدفع', style: textTheme.labelSmall),
                ),
                Expanded(
                  flex: 2,
                  child: Text('الوقت', style: textTheme.labelSmall),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'الصافي',
                    textAlign: TextAlign.end,
                    style: textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: colors.border),
          for (var i = 0; i < transactions.length; i++) ...[
            _TransactionRow(
              item: transactions[i],
              isAlt: i.isOdd,
              isSelected: transactions[i].code == selectedCode,
              onTap: () => onSelectTransaction(transactions[i]),
            ),
            if (i < transactions.length - 1)
              Divider(height: 1, thickness: 1, color: colors.border),
          ],
        ],
      ),
    );
  }
}

class _TransactionRow extends StatefulWidget {
  const _TransactionRow({
    required this.item,
    required this.isAlt,
    required this.isSelected,
    required this.onTap,
  });

  final RecentTransactionItem item;
  final bool isAlt;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_TransactionRow> createState() => _TransactionRowState();
}

class _TransactionRowState extends State<_TransactionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final typePalette = widget.item.type.tone.resolve(colors);

    final bg = widget.isSelected
        ? colors.accentSubtle
        : (_hovered
            ? colors.tableRowHover
            : (widget.isAlt ? colors.tableRowAlt : colors.surface));

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          color: bg,
          padding: EdgeInsets.symmetric(
            horizontal: spacing.md,
            vertical: spacing.sm + 1,
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  widget.item.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      color: colors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: typePalette.tintBg,
                      border: Border.all(
                        color: typePalette.tintBorder,
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      widget.item.type.labelAr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: typePalette.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  widget.item.partyOrCashier,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: colors.textPrimary),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  widget.item.paymentMethod,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall,
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  widget.item.time,
                  style: context.tabularStyle(textTheme.labelSmall),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  DashboardFormatters.formatEgp(
                    widget.item.netTotalEgp,
                    withCurrency: false,
                  ),
                  textAlign: TextAlign.end,
                  style: context.tabularStyle(
                    textTheme.bodySmall?.copyWith(
                      color: widget.item.netTotalEgp < 0
                          ? colors.rose.primary
                          : colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
