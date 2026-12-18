import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/models/audit_models.dart';
import '../../../audit/providers/audit_log_provider.dart';
import '../../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../engine/watad_report_engine.dart';
import '../../engine/watad_report_excel_exporter.dart';
import '../../models/watad_report_column.dart';
import '../../models/watad_report_preset.dart';

/// Descriptor for a compact metric card in a report's slim KPI strip.
@immutable
class WatadReportKpiItem {
  const WatadReportKpiItem({
    required this.label,
    required this.value,
    required this.palette,
    required this.icon,
  });

  final String label;
  final String value;
  final WatadSemanticPalette palette;
  final IconData icon;
}

/// Unified enterprise-dense filter bar (`matte surface`, `1px` border, tight padding).
/// Forces `controlHeight = 32` (`32 + 4 = 36px` box height) for every `WatadTextField`
/// and `WatadDropdownField` inside so every control aligns on one straight `36px` baseline.
class WatadReportFilterBar extends StatelessWidget {
  const WatadReportFilterBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final viewH = MediaQuery.sizeOf(context).height;
    final normalizedTheme = Theme.of(context).copyWith(
      extensions: [
        colors,
        spacing.copyWith(controlHeight: 32.0),
      ],
    );

    return Theme(
      data: normalizedTheme,
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(bottom: BorderSide(color: colors.border)),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: math.max(120.0, viewH * 0.34),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Compact inline horizontal strip of preset pills embedded directly inside
/// [WatadReportHeaderBar] to eliminate redundant full-width preset rows.
class WatadReportInlinePresetsStrip extends StatelessWidget {
  const WatadReportInlinePresetsStrip({
    super.key,
    required this.presets,
    required this.activePresetId,
    required this.onApplyPreset,
    required this.onDeleteCustomPreset,
  });

  final List<WatadReportPreset> presets;
  final String? activePresetId;
  final ValueChanged<WatadReportPreset> onApplyPreset;
  final ValueChanged<String> onDeleteCustomPreset;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final preset in presets) ...[
            InkWell(
              onTap: () => onApplyPreset(preset),
              splashFactory: NoSplash.splashFactory,
              borderRadius: BorderRadius.circular(5),
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: activePresetId == preset.id
                      ? colors.accentSubtle
                      : colors.panel,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: activePresetId == preset.id
                        ? colors.accent
                        : colors.border,
                  ),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      preset.name,
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        color: activePresetId == preset.id
                            ? colors.accent
                            : colors.textSecondary,
                        fontWeight: activePresetId == preset.id
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                    if (!preset.isBuiltIn) ...[
                      const SizedBox(width: 5),
                      InkWell(
                        onTap: () => onDeleteCustomPreset(preset.id),
                        child: Icon(
                          Icons.close,
                          size: 12,
                          color: colors.rose.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 5),
          ],
        ],
      ),
    );
  }
}

/// Compact single-row top header (`~46px`) combining title, column badge,
/// inline presets/mode strip, and right-aligned action buttons.
class WatadReportHeaderBar extends StatelessWidget {
  const WatadReportHeaderBar({
    super.key,
    required this.title,
    required this.icon,
    required this.accentPalette,
    required this.visibleColumnCount,
    required this.totalColumnCount,
    required this.filtersExpanded,
    required this.onToggleFilters,
    required this.onSavePreset,
    this.activeFilterCount = 0,
    this.inlineCenterStrip,
    this.leadingBadge,
  });

  final String title;
  final IconData icon;
  final WatadSemanticPalette accentPalette;
  final int visibleColumnCount;
  final int totalColumnCount;
  final bool filtersExpanded;
  final VoidCallback onToggleFilters;
  final VoidCallback onSavePreset;
  final int activeFilterCount;
  final Widget? inlineCenterStrip;
  final Widget? leadingBadge;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    final titleGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: accentPalette.tintBg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: accentPalette.tintBorder),
          ),
          child: Icon(icon, size: 15, color: accentPalette.primary),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: colors.blue.tintBg,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: colors.blue.tintBorder),
          ),
          child: Text(
            'الأعمدة ($visibleColumnCount/$totalColumnCount)',
            style: context.tabularStyle(
              textTheme.labelSmall?.copyWith(
                fontSize: 11,
                color: colors.blue.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (leadingBadge != null) ...[
          const SizedBox(width: 6),
          leadingBadge!,
        ],
      ],
    );

    final filterLabel = filtersExpanded
        ? 'طي الفلاتر'
        : (activeFilterCount > 0 ? 'الفلاتر ($activeFilterCount)' : 'إظهار الفلاتر');

    final actionsGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 30,
          child: OutlinedButton.icon(
            onPressed: onSavePreset,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            icon: const Icon(Icons.bookmark_add_outlined, size: 14),
            label: const Text('حفظ كقالب', style: TextStyle(fontSize: 12)),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          height: 30,
          child: OutlinedButton.icon(
            onPressed: onToggleFilters,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              backgroundColor:
                  !filtersExpanded && activeFilterCount > 0
                      ? colors.indigo.tintBg
                      : null,
            ),
            icon: Icon(
              filtersExpanded
                  ? Icons.filter_list_off_outlined
                  : Icons.filter_list_outlined,
              size: 14,
            ),
            label: Text(
              filterLabel,
              style: context.tabularStyle(const TextStyle(fontSize: 12)),
            ),
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: LayoutBuilder(
        builder: (_, cons) {
          if (cons.maxWidth >= 1060) {
            return Row(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: titleGroup,
                ),
                if (inlineCenterStrip != null) ...[
                  const SizedBox(width: 12),
                  Expanded(child: inlineCenterStrip!),
                  const SizedBox(width: 12),
                ] else
                  const Spacer(),
                actionsGroup,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  titleGroup,
                  actionsGroup,
                ],
              ),
              if (inlineCenterStrip != null) ...[
                const SizedBox(height: 6),
                inlineCenterStrip!,
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Slim enterprise KPI strip (`~52px` on wide desktop) maximizing vertical table space.
class WatadReportKpiStrip extends StatelessWidget {
  const WatadReportKpiStrip({super.key, required this.items});

  final List<WatadReportKpiItem> items;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    Widget buildCard(WatadReportKpiItem item) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: item.palette.tintBg,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: item.palette.tintBorder),
              ),
              child: Icon(item.icon, size: 14, color: item.palette.primary),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.textMuted,
                      fontSize: 10,
                    ),
                  ),
                  Text(
                    item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tabularStyle(
                      textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: LayoutBuilder(
        builder: (_, cons) {
          if (cons.maxWidth >= 1050) {
            return Row(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: buildCard(items[i])),
                ],
              ],
            );
          }
          return Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final item in items) SizedBox(width: 205, child: buildCard(item)),
            ],
          );
        },
      ),
    );
  }
}

/// Shared checkbox toggle pill aligned strictly to `36px` control height.
class WatadReportTogglePill extends StatelessWidget {
  const WatadReportTogglePill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.tone,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final WatadSemanticPalette? tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final pal = tone ?? colors.emerald;
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(spacing.borderRadius),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? pal.tintBg : colors.panel,
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          border: Border.all(color: active ? pal.tintBorder : colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? Icons.check_box : Icons.check_box_outline_blank,
              size: 16,
              color: active ? pal.primary : colors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(
                color: active ? pal.primary : colors.textSecondary,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared stat pill used inside the pinned bottom footer.
class WatadReportFooterStatPill extends StatelessWidget {
  const WatadReportFooterStatPill({
    super.key,
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: palette.tintBg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: palette.tintBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.primary,
                ),
          ),
          Text(
            value,
            style: context.tabularStyle(
              Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: palette.primary,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared flush 100%-width bottom footer guaranteed zero overflow from 720px to 4K.
class WatadReportBottomFooter extends StatelessWidget {
  const WatadReportBottomFooter({
    super.key,
    required this.footerKey,
    required this.statPills,
    required this.visibleColumnCount,
    required this.totalColumnCount,
    required this.hasRows,
    required this.onOpenColumnChooser,
    required this.onExportExcel,
    required this.onOpenPdfPreview,
    this.extraActions = const [],
  });

  final Key footerKey;
  final List<Widget> statPills;
  final int visibleColumnCount;
  final int totalColumnCount;
  final bool hasRows;
  final VoidCallback onOpenColumnChooser;
  final VoidCallback onExportExcel;
  final VoidCallback onOpenPdfPreview;
  final List<Widget> extraActions;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Container(
      key: footerKey,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.borderStrong, width: 1),
        ),
      ),
      child: LayoutBuilder(
        builder: (_, cons) {
          final wide = cons.maxWidth >= 1180;
          final statsWrap = Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: statPills,
          );
          final actionsWrap = Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.end,
            children: [
              ...extraActions,
              SizedBox(
                height: 34,
                child: OutlinedButton.icon(
                  onPressed: onOpenColumnChooser,
                  icon: const Icon(Icons.view_column_outlined, size: 15),
                  label: Text(
                    'تخصيص الأعمدة ($visibleColumnCount/$totalColumnCount)',
                  ),
                ),
              ),
              SizedBox(
                height: 34,
                child: OutlinedButton.icon(
                  onPressed: hasRows ? onExportExcel : null,
                  icon: Icon(
                    Icons.table_view_outlined,
                    size: 15,
                    color: colors.emerald.primary,
                  ),
                  label: const Text('تصدير Excel'),
                ),
              ),
              SizedBox(
                height: 34,
                child: FilledButton.icon(
                  onPressed: hasRows ? onOpenPdfPreview : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.indigo.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                  label: const Text('معاينة وطباعة PDF (Ctrl+P)'),
                ),
              ),
            ],
          );

          if (wide) {
            return Row(
              children: [
                Expanded(child: statsWrap),
                const SizedBox(width: 10),
                Flexible(flex: 2, child: actionsWrap),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              statsWrap,
              const SizedBox(height: 6),
              actionsWrap,
            ],
          );
        },
      ),
    );
  }
}

/// Shared save-custom-preset dialog used by all report screens.
Future<String?> showWatadReportSavePresetDialog(BuildContext context) async {
  final ctrl = TextEditingController();
  final res = await showDialog<String>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text('حفظ تخطيط التقرير كقالب مخصص'),
        content: SizedBox(
          width: 340,
          child: WatadTextField(
            label: 'اسم القالب',
            controller: ctrl,
            hintText: 'مثال: ملخص شهري معتمد',
            onSubmitted: (v) => Navigator.of(ctx).pop(v),
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('حفظ القالب'),
          ),
        ],
      ),
    ),
  );
  ctrl.dispose();
  return res;
}

/// Shared Excel (.xlsx) export helper writing only [visibleColumns] (WYSIWYG),
/// prompting Windows Save File Dialog (with `Documents/Watad_Reports/` fallback),
/// and recording an immutable audit event under [AuditModule.reports].
Future<void> exportWatadReportExcel<T>({
  required BuildContext context,
  required WidgetRef ref,
  required WatadFloatingToastController toast,
  required String reportTitle,
  required String sheetName,
  required String filePrefix,
  required String entityCode,
  required Map<String, String> activeFiltersSummary,
  required List<WatadReportColumn<T>> visibleColumns,
  required WatadReportResult<T> result,
  String storeName = 'مول البركة',
}) async {
  final now = DateTime.now();
  final stamp =
      '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
  final defaultFileName = '${filePrefix}_$stamp.xlsx';

  final bytes = WatadReportExcelExporter.buildXlsxBytes<T>(
    reportTitle: reportTitle,
    sheetName: sheetName,
    activeFiltersSummary: activeFiltersSummary,
    visibleColumns: visibleColumns,
    result: result,
    storeName: storeName,
    exportedAt: now,
  );

  String? targetPath;
  var pickerAvailable = true;
  try {
    targetPath = await FilePicker.platform.saveFile(
      dialogTitle: 'حفظ $reportTitle (Excel)',
      fileName: defaultFileName,
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
  } catch (_) {
    pickerAvailable = false;
  }

  if (pickerAvailable && targetPath == null) {
    return;
  }

  if (!pickerAvailable || targetPath == null || targetPath.trim().isEmpty) {
    final home = Platform.environment['USERPROFILE'] ?? '.';
    final dir = Directory(
      '$home${Platform.pathSeparator}Documents${Platform.pathSeparator}Watad_Reports',
    );
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    targetPath = '${dir.path}${Platform.pathSeparator}$defaultFileName';
  } else if (!targetPath.toLowerCase().endsWith('.xlsx')) {
    targetPath = '$targetPath.xlsx';
  }

  try {
    await File(targetPath).writeAsBytes(bytes, flush: true);
  } catch (e) {
    if (!context.mounted) return;
    toast.show(
      context,
      message: 'تعذر كتابة ملف Excel: $e',
      tone: WatadToastTone.error,
    );
    return;
  }

  ref.read(auditLogProvider.notifier).record(
        module: AuditModule.reports,
        action: AuditAction.exported,
        severity: AuditSeverity.info,
        entityType: 'report_excel',
        entityId: 'rxlsx_${DateTime.now().microsecondsSinceEpoch}',
        entityCode: entityCode,
        entityTitle: reportTitle,
        summaryAr:
            'تصدير Excel لتقرير "$reportTitle" (${visibleColumns.length} عمود • ${result.totalRowCount} سطر)',
      );

  if (!context.mounted) return;
  toast.show(
    context,
    message: 'تم تصدير Excel بنجاح: $targetPath',
    tone: WatadToastTone.success,
  );
}
