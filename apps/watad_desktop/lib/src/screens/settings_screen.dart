import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../workspace/workspace_models.dart';
import '../workspace/workspace_notifier.dart';

/// Live Settings screen for Theme Mode, Accent Color, UI Density, and
/// Navigation Layout preferences.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(themeControllerProvider);
    final controller = ref.read(themeControllerProvider.notifier);
    final workspace = ref.watch(workspaceProvider);
    final workspaceNotifier = ref.read(workspaceProvider.notifier);

    return SingleChildScrollView(
      padding: EdgeInsets.all(spacing.lg),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 840),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('إعدادات المظهر وواجهة الاستخدام', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'تخصيص نظام الألوان، اللون الأساسي، كثافة الجداول، ونمط التنقل العلوي.',
              style: textTheme.bodySmall,
            ),
            SizedBox(height: spacing.lg),

            // Navigation Style & Dock
            _SettingsSection(
              title: 'نمط التنقل العلوي (Navigation Style)',
              colors: colors,
              spacing: spacing,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: spacing.sm,
                    runSpacing: spacing.sm,
                    children: [
                      for (final style in WatadNavigationStyle.values)
                        _ChoiceChipCard(
                          label: style.labelAr,
                          subtitle: style.labelEn,
                          selected: workspace.navigationStyle == style,
                          colors: colors,
                          spacing: spacing,
                          onTap: () => workspaceNotifier.setNavigationStyle(style),
                        ),
                    ],
                  ),
                  SizedBox(height: spacing.md),
                  Row(
                    children: [
                      Switch(
                        value: workspace.showBottomDock,
                        onChanged: workspaceNotifier.setShowBottomDock,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'إظهار شريط الوصول السريع السفلي (Bottom Dock)',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: spacing.md),

            // Theme Mode
            _SettingsSection(
              title: 'نمط المظهر (Theme Mode)',
              colors: colors,
              spacing: spacing,
              child: Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: [
                  for (final mode in WatadThemeMode.values)
                    _ChoiceChipCard(
                      label: mode.labelAr,
                      subtitle: mode.labelEn,
                      selected: settings.mode == mode,
                      colors: colors,
                      spacing: spacing,
                      onTap: () => controller.setThemeMode(mode),
                    ),
                ],
              ),
            ),
            SizedBox(height: spacing.md),

            // Accent Color
            _SettingsSection(
              title: 'اللون المؤسسي (Accent Color)',
              colors: colors,
              spacing: spacing,
              child: Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: [
                  for (final accent in WatadAccent.values)
                    _AccentChipCard(
                      accent: accent,
                      selected: settings.accent == accent,
                      colors: colors,
                      spacing: spacing,
                      onTap: () => controller.setAccent(accent),
                    ),
                ],
              ),
            ),
            SizedBox(height: spacing.md),

            // UI Density
            _SettingsSection(
              title: 'كثافة الواجهة (UI Density)',
              colors: colors,
              spacing: spacing,
              child: Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.sm,
                children: [
                  for (final density in WatadDensity.values)
                    _ChoiceChipCard(
                      label: density.labelAr,
                      subtitle: density.labelEn,
                      selected: settings.density == density,
                      colors: colors,
                      spacing: spacing,
                      onTap: () => controller.setDensity(density),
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

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.colors,
    required this.spacing,
    required this.child,
  });

  final String title;
  final WatadColors colors;
  final WatadSpacing spacing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          SizedBox(height: spacing.md),
          child,
        ],
      ),
    );
  }
}

class _ChoiceChipCard extends StatelessWidget {
  const _ChoiceChipCard({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.colors,
    required this.spacing,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final bool selected;
  final WatadColors colors;
  final WatadSpacing spacing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        width: 210,
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(
          color: selected ? colors.accentSubtle : colors.panel,
          border: Border.all(
            color: selected ? colors.accent : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 16,
              color: selected ? colors.accent : colors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.labelSmall,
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

class _AccentChipCard extends StatelessWidget {
  const _AccentChipCard({
    required this.accent,
    required this.selected,
    required this.colors,
    required this.spacing,
    required this.onTap,
  });

  final WatadAccent accent;
  final bool selected;
  final WatadColors colors;
  final WatadSpacing spacing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        width: 185,
        padding: EdgeInsets.all(spacing.md),
        decoration: BoxDecoration(
          color: selected ? colors.accentSubtle : colors.panel,
          border: Border.all(
            color: selected ? colors.accent : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Row(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: accent.primary,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                accent.labelAr,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            if (selected) Icon(Icons.check, size: 15, color: colors.accent),
          ],
        ),
      ),
    );
  }
}
