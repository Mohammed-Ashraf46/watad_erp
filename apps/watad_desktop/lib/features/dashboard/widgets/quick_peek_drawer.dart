import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:watad_core/watad_core.dart';
import '../models/dashboard_models.dart';
import 'dashboard_formatters.dart';

/// Slide-over detail drawer anchored to the end (Left in RTL) side of the
/// dashboard viewport. Solid elevated matte surface, `1px` border, dim scrim.
class WatadQuickPeekDrawer extends StatefulWidget {
  const WatadQuickPeekDrawer({
    super.key,
    required this.transaction,
    required this.onClose,
    required this.onOpenInTab,
    required this.onPrintCopy,
  });

  final RecentTransactionItem transaction;
  final VoidCallback onClose;
  final VoidCallback onOpenInTab;
  final VoidCallback onPrintCopy;

  @override
  State<WatadQuickPeekDrawer> createState() => _WatadQuickPeekDrawerState();
}

class _WatadQuickPeekDrawerState extends State<WatadQuickPeekDrawer> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final tx = widget.transaction;
    final typePalette = tx.type.tone.resolve(colors);

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onClose();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final drawerWidth = math.min(410.0, constraints.maxWidth * 0.92);

          return Stack(
            children: [
              // Dim Scrim (no blur)
              Positioned.fill(
                child: GestureDetector(
                  onTap: widget.onClose,
                  child: Container(color: colors.scrim),
                ),
              ),
              // Anchored End (Left in RTL) Drawer Panel
              PositionedDirectional(
                top: 0,
                bottom: 0,
                end: 0,
                width: drawerWidth,
                child: Material(
                  color: colors.panel,
                  child: Container(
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
                          padding: EdgeInsets.all(spacing.md),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            border: Border(
                              bottom: BorderSide(color: colors.border, width: 1),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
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
                                  tx.type.labelAr,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: typePalette.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  tx.code,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.tabularStyle(
                                    textTheme.titleSmall?.copyWith(
                                      color: colors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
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
                        ),
                        // Body
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.all(spacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Metadata Box
                                Container(
                                  padding: EdgeInsets.all(spacing.md),
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    border: Border.all(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      spacing.borderRadius,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      _MetaRow(label: 'الحالة', value: tx.statusLabel),
                                      const SizedBox(height: 6),
                                      _MetaRow(label: 'الوقت', value: tx.time),
                                      const SizedBox(height: 6),
                                      _MetaRow(label: 'نقطة البيع / الجهة', value: tx.terminal),
                                      const SizedBox(height: 6),
                                      _MetaRow(label: 'الكاشير / المورد', value: tx.partyOrCashier),
                                    ],
                                  ),
                                ),
                                SizedBox(height: spacing.md),
                                Text(
                                  'تفاصيل البنود',
                                  style: textTheme.titleSmall,
                                ),
                                SizedBox(height: spacing.sm),
                                Container(
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    border: Border.all(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      spacing.borderRadius,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Container(
                                        color: colors.tableHeader,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              flex: 4,
                                              child: Text(
                                                'الصنف',
                                                style: textTheme.labelSmall,
                                              ),
                                            ),
                                            Expanded(
                                              flex: 1,
                                              child: Text(
                                                'ك',
                                                textAlign: TextAlign.center,
                                                style: textTheme.labelSmall,
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'السعر',
                                                textAlign: TextAlign.end,
                                                style: textTheme.labelSmall,
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'الإجمالي',
                                                textAlign: TextAlign.end,
                                                style: textTheme.labelSmall,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: colors.border,
                                      ),
                                      for (var i = 0; i < tx.lines.length; i++) ...[
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                flex: 4,
                                                child: Text(
                                                  tx.lines[i].name,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: textTheme.bodySmall,
                                                ),
                                              ),
                                              Expanded(
                                                flex: 1,
                                                child: Text(
                                                  tx.lines[i].qty.toStringAsFixed(0),
                                                  textAlign: TextAlign.center,
                                                  style: context.tabularStyle(
                                                    textTheme.labelSmall,
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                flex: 2,
                                                child: Text(
                                                  tx.lines[i].unitPriceEgp
                                                      .toStringAsFixed(2),
                                                  textAlign: TextAlign.end,
                                                  style: context.tabularStyle(
                                                    textTheme.labelSmall,
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                flex: 2,
                                                child: Text(
                                                  tx.lines[i].lineTotalEgp
                                                      .toStringAsFixed(2),
                                                  textAlign: TextAlign.end,
                                                  style: context.tabularStyle(
                                                    textTheme.bodySmall?.copyWith(
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (i < tx.lines.length - 1)
                                          Divider(
                                            height: 1,
                                            thickness: 1,
                                            color: colors.border,
                                          ),
                                      ],
                                    ],
                                  ),
                                ),
                                SizedBox(height: spacing.md),
                                Text('تفاصيل السداد', style: textTheme.titleSmall),
                                SizedBox(height: spacing.sm),
                                Container(
                                  padding: EdgeInsets.all(spacing.md),
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    border: Border.all(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      spacing.borderRadius,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      for (final entry in tx.paymentBreakdown.entries)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 6),
                                          child: _MetaRow(
                                            label: entry.key,
                                            value: DashboardFormatters.formatEgp(
                                              entry.value,
                                            ),
                                          ),
                                        ),
                                      Divider(
                                        height: 12,
                                        thickness: 1,
                                        color: colors.border,
                                      ),
                                      Row(
                                        children: [
                                          Text(
                                            'صافي الفاتورة',
                                            style: textTheme.titleSmall,
                                          ),
                                          const Spacer(),
                                          Text(
                                            DashboardFormatters.formatEgp(
                                              tx.netTotalEgp,
                                            ),
                                            style: context.tabularStyle(
                                              textTheme.titleMedium?.copyWith(
                                                color: typePalette.primary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Footer Quick Actions
                        Container(
                          padding: EdgeInsets.all(spacing.md),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            border: Border(
                              top: BorderSide(color: colors.border, width: 1),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: widget.onPrintCopy,
                                  icon: const Icon(Icons.print_outlined, size: 16),
                                  label: const Text('طباعة نسخة'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: widget.onOpenInTab,
                                  icon: const Icon(
                                    Icons.open_in_new_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('فتح في تبويب مستقل'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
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
      ],
    );
  }
}
