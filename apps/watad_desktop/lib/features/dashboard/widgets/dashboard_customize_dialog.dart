import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../models/dashboard_models.dart';
import '../state/dashboard_controller.dart';

/// Solid matte dialog for toggling dashboard section visibility and order.
class DashboardCustomizeDialog extends ConsumerWidget {
  const DashboardCustomizeDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final layout = ref.watch(dashboardControllerProvider).layoutConfig;
    final controller = ref.read(dashboardControllerProvider.notifier);

    return Dialog(
      backgroundColor: colors.panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.borderStrong, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius + 2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: EdgeInsets.all(spacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.tune_outlined, size: 18, color: colors.accent),
                  const SizedBox(width: 8),
                  Text('تخصيص لوحة التحكم', style: textTheme.titleMedium),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, size: 18, color: colors.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'إظهار أو إخفاء الأقسام وإعادة ترتيبها حسب أولويات التشغيل.',
                style: textTheme.bodySmall,
              ),
              SizedBox(height: spacing.md),
              Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.border, width: 1),
                  borderRadius: BorderRadius.circular(spacing.borderRadius),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < layout.order.length; i++) ...[
                      _SectionOrderRow(
                        section: layout.order[i],
                        isVisible: layout.isVisible(layout.order[i]),
                        canMoveUp: i > 0,
                        canMoveDown: i < layout.order.length - 1,
                        onToggle: () =>
                            controller.toggleSectionVisibility(layout.order[i]),
                        onMoveUp: () =>
                            controller.moveSection(layout.order[i], -1),
                        onMoveDown: () =>
                            controller.moveSection(layout.order[i], 1),
                      ),
                      if (i < layout.order.length - 1)
                        Divider(height: 1, thickness: 1, color: colors.border),
                    ],
                  ],
                ),
              ),
              SizedBox(height: spacing.lg),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: controller.resetLayout,
                    icon: const Icon(Icons.restart_alt_outlined, size: 16),
                    label: const Text('استعادة الافتراضي'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('تم'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionOrderRow extends StatelessWidget {
  const _SectionOrderRow({
    required this.section,
    required this.isVisible,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onToggle,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final DashboardSectionId section;
  final bool isVisible;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onToggle;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Checkbox(
            value: isVisible,
            onChanged: (_) => onToggle(),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              section.labelAr,
              style: textTheme.bodySmall?.copyWith(
                color: isVisible ? colors.textPrimary : colors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            onPressed: canMoveUp ? onMoveUp : null,
            tooltip: 'تحريك لأعلى',
            icon: const Icon(Icons.keyboard_arrow_up, size: 18),
          ),
          IconButton(
            onPressed: canMoveDown ? onMoveDown : null,
            tooltip: 'تحريك لأسفل',
            icon: const Icon(Icons.keyboard_arrow_down, size: 18),
          ),
        ],
      ),
    );
  }
}
