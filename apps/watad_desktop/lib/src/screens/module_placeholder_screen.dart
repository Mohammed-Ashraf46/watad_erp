import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../../features/workspace/navigation_registry.dart';
import '../workspace/watad_module.dart';

/// Clean enterprise placeholder screen for upcoming ERP sub-screens.
class ModulePlaceholderScreen extends StatelessWidget {
  const ModulePlaceholderScreen({
    super.key,
    required this.module,
    this.title,
    this.domainTitle,
    this.tone,
  });

  final WatadModuleType module;
  final String? title;
  final String? domainTitle;
  final NavSemanticTone? tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final palette = (tone ?? NavSemanticTone.blue).resolve(colors);
    final displayTitle = title ?? module.labelAr;
    final displayDomain = domainTitle ?? module.labelEn;

    return Padding(
      padding: EdgeInsets.all(spacing.lg),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.border, width: 1),
          borderRadius: BorderRadius.circular(spacing.borderRadius),
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(spacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: palette.tintBg,
                    border: Border.all(color: palette.tintBorder, width: 1),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                  ),
                  child: Icon(module.icon, size: 24, color: palette.primary),
                ),
                SizedBox(height: spacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.tintBg,
                    border: Border.all(color: palette.tintBorder, width: 1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    displayDomain,
                    style: textTheme.labelSmall?.copyWith(
                      color: palette.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(displayTitle, style: textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'الشاشة مهيأة ضمن نظام وتد وجاهزة للربط بقاعدة البيانات في المرحلة القادمة.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
                SizedBox(height: spacing.md),
                Text(
                  'تلميح: استخدم Ctrl+K للبحث السريع أو اسحب التبويب للأسفل لفصله كنافذة عائمة.',
                  textAlign: TextAlign.center,
                  style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
