import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../models/audit_models.dart';
import '../providers/audit_log_provider.dart';
import 'widgets/audit_ui_helpers.dart';
import 'widgets/watad_audit_timeline_drawer.dart';

/// Centralized Global Audit Trail & Compliance Screen (`audit_log`).
class AuditLogScreen extends ConsumerStatefulWidget {
  const AuditLogScreen({super.key});

  @override
  ConsumerState<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends ConsumerState<AuditLogScreen> {
  final TextEditingController _searchController = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  AuditEvent? _selectedEvent;

  @override
  void dispose() {
    _toast.dismiss();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _exportJsonSummary(List<AuditEvent> events) async {
    final payload = jsonEncode(events.map((e) => e.toJson()).toList());
    await Clipboard.setData(ClipboardData(text: payload));
    if (!mounted) return;
    _toast.show(
      context,
      message: 'تم نسخ ${events.length} سجل تدقيق بصيغة JSON إلى الحافظة',
      tone: WatadToastTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final allEvents = ref.watch(auditLogProvider);
    final filteredEvents = ref.watch(filteredAuditEventsProvider);
    final filter = ref.watch(auditLogFilterProvider);
    final kpis = ref.watch(auditLogKpiProvider);

    final actorNames = <String>{
      for (final e in allEvents) e.actorName,
    }.toList()
      ..sort();

    return Stack(
      children: [
        Column(
          children: [
            // Top Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  bottom: BorderSide(color: colors.border),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colors.indigo.tintBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.indigo.tintBorder),
                    ),
                    child: Icon(
                      Icons.verified_user_outlined,
                      size: 18,
                      color: colors.indigo.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'سجل الرقابة والمراجعة الشامل',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            AuditTagPill(
                              label: 'سجل غير قابل للحذف (Append-Only)',
                              palette: colors.emerald,
                              icon: Icons.lock_outline_rounded,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'مراقبة لحظية لجميع التعديلات، الأسعار، الصلاحيات، والملاحظات الداخلية عبر النظام',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 34,
                    child: OutlinedButton.icon(
                      onPressed: filteredEvents.isEmpty
                          ? null
                          : () => _exportJsonSummary(filteredEvents),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text(
                        'نسخ السجل (JSON)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.textPrimary,
                        side: BorderSide(color: colors.borderStrong),
                        splashFactory: NoSplash.splashFactory,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 4-Card Compact KPI Strip
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Row(
                children: [
                  Expanded(
                    child: _AuditKpiCard(
                      label: 'إجمالي الأحداث المسجلة',
                      value: '${kpis.totalEvents}',
                      icon: Icons.receipt_long_rounded,
                      palette: colors.blue,
                      isActive: !filter.hasActiveFilters,
                      onTap: () {
                        _searchController.clear();
                        ref.read(auditLogFilterProvider.notifier).resetAll();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AuditKpiCard(
                      label: 'أحداث اليوم',
                      value: '${kpis.todayEvents}',
                      icon: Icons.today_rounded,
                      palette: colors.teal,
                      isActive: filter.datePreset == AuditDatePreset.today,
                      onTap: () => ref
                          .read(auditLogFilterProvider.notifier)
                          .setDatePreset(
                            filter.datePreset == AuditDatePreset.today
                                ? AuditDatePreset.all
                                : AuditDatePreset.today,
                          ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AuditKpiCard(
                      label: 'أحداث حرجة',
                      value: '${kpis.criticalEvents}',
                      icon: Icons.gpp_maybe_outlined,
                      palette: colors.rose,
                      isActive: filter.severity == AuditSeverity.critical,
                      onTap: () => ref
                          .read(auditLogFilterProvider.notifier)
                          .setSeverity(
                            filter.severity == AuditSeverity.critical
                                ? null
                                : AuditSeverity.critical,
                          ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AuditKpiCard(
                      label: 'تعديلات الأسعار والائتمان',
                      value: '${kpis.priceAndCreditEvents}',
                      icon: Icons.price_change_outlined,
                      palette: colors.amber,
                      isActive: filter.action == AuditAction.priceChanged,
                      onTap: () => ref
                          .read(auditLogFilterProvider.notifier)
                          .setAction(
                            filter.action == AuditAction.priceChanged
                                ? null
                                : AuditAction.priceChanged,
                          ),
                    ),
                  ),
                ],
              ),
            ),

            // Filter Bar
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 18),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.border),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Severity segmented pills
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: colors.canvas,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: colors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SeverityTab(
                          label: 'الكل',
                          selected: filter.severity == null,
                          palette: colors.indigo,
                          onTap: () => ref
                              .read(auditLogFilterProvider.notifier)
                              .setSeverity(null),
                        ),
                        for (final sev in AuditSeverity.values)
                          _SeverityTab(
                            label: sev.labelAr,
                            selected: filter.severity == sev,
                            palette: auditSemanticPalette(colors, sev.colorKey),
                            onTap: () => ref
                                .read(auditLogFilterProvider.notifier)
                                .setSeverity(sev),
                          ),
                      ],
                    ),
                  ),

                  // Search box
                  SizedBox(
                    width: 260,
                    height: 34,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => ref
                          .read(auditLogFilterProvider.notifier)
                          .setSearchQuery(v),
                      style: TextStyle(fontSize: 12.5, color: colors.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'بحث بالكود، المستند، الموظف...',
                        hintStyle:
                            TextStyle(fontSize: 12, color: colors.textMuted),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 16,
                          color: colors.textMuted,
                        ),
                        suffixIcon: filter.searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 15),
                                onPressed: () {
                                  _searchController.clear();
                                  ref
                                      .read(auditLogFilterProvider.notifier)
                                      .setSearchQuery('');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: colors.canvas,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide(color: colors.borderStrong),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide(color: colors.borderStrong),
                        ),
                      ),
                    ),
                  ),

                  // Module Dropdown
                  _FilterDropdown<AuditModule?>(
                    value: filter.module,
                    width: 155,
                    items: [
                      const DropdownMenuItem<AuditModule?>(
                        value: null,
                        child: Text('كل الأقسام'),
                      ),
                      for (final m in AuditModule.values)
                        DropdownMenuItem<AuditModule?>(
                          value: m,
                          child: Text(m.labelAr),
                        ),
                    ],
                    onChanged: (v) =>
                        ref.read(auditLogFilterProvider.notifier).setModule(v),
                  ),

                  // Action Dropdown
                  _FilterDropdown<AuditAction?>(
                    value: filter.action,
                    width: 145,
                    items: [
                      const DropdownMenuItem<AuditAction?>(
                        value: null,
                        child: Text('كل الإجراءات'),
                      ),
                      for (final a in AuditAction.values)
                        DropdownMenuItem<AuditAction?>(
                          value: a,
                          child: Text(a.labelAr),
                        ),
                    ],
                    onChanged: (v) =>
                        ref.read(auditLogFilterProvider.notifier).setAction(v),
                  ),

                  // Actor Dropdown
                  _FilterDropdown<String?>(
                    value: filter.actorName,
                    width: 150,
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('كل المستخدمين'),
                      ),
                      for (final name in actorNames)
                        DropdownMenuItem<String?>(
                          value: name,
                          child: Text(name),
                        ),
                    ],
                    onChanged: (v) => ref
                        .read(auditLogFilterProvider.notifier)
                        .setActorName(v),
                  ),

                  // Date Preset Dropdown
                  _FilterDropdown<AuditDatePreset>(
                    value: filter.datePreset,
                    width: 130,
                    items: [
                      for (final preset in AuditDatePreset.values)
                        DropdownMenuItem<AuditDatePreset>(
                          value: preset,
                          child: Text(preset.labelAr),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        ref
                            .read(auditLogFilterProvider.notifier)
                            .setDatePreset(v);
                      }
                    },
                  ),

                  // Internal notes filter chip
                  FilterChip(
                    selected: filter.internalNotesOnly,
                    label: Text(
                      'الملاحظات الداخلية (${kpis.internalNotesCount})',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: filter.internalNotesOnly
                            ? colors.teal.primary
                            : colors.textSecondary,
                      ),
                    ),
                    selectedColor: colors.teal.tintBg,
                    backgroundColor: colors.canvas,
                    side: BorderSide(
                      color: filter.internalNotesOnly
                          ? colors.teal.tintBorder
                          : colors.borderStrong,
                    ),
                    showCheckmark: false,
                    onSelected: (v) => ref
                        .read(auditLogFilterProvider.notifier)
                        .setInternalNotesOnly(v),
                  ),

                  if (filter.hasActiveFilters)
                    TextButton.icon(
                      onPressed: () {
                        _searchController.clear();
                        ref.read(auditLogFilterProvider.notifier).resetAll();
                      },
                      icon: const Icon(Icons.filter_alt_off_outlined, size: 15),
                      label: const Text(
                        'مسح الفلاتر',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.rose.primary,
                        splashFactory: NoSplash.splashFactory,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // Enterprise Audit Table
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    // Table Header
                    Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: colors.panel,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(7),
                        ),
                        border: Border(
                          bottom: BorderSide(color: colors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          _TableHeaderCell('الوقت والتاريخ', flex: 2),
                          _TableHeaderCell('القسم', flex: 2),
                          _TableHeaderCell('الإجراء', flex: 2),
                          _TableHeaderCell('المستند / الكود', flex: 3),
                          _TableHeaderCell('الملخص والتعديلات', flex: 4),
                          _TableHeaderCell('المستخدم والطرفية', flex: 2),
                          _TableHeaderCell('المستوى', flex: 1),
                        ],
                      ),
                    ),

                    // Rows
                    Expanded(
                      child: RepaintBoundary(
                        child: filteredEvents.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.manage_search_rounded,
                                      size: 40,
                                      color: colors.textMuted,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'لا توجد أحداث تدقيق مطابقة لمعايير البحث',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.builder(
                                itemCount: filteredEvents.length,
                                itemBuilder: (context, index) {
                                  final event = filteredEvents[index];
                                  final isSelected =
                                      _selectedEvent?.id == event.id;
                                  return _AuditTableRow(
                                    event: event,
                                    isSelected: isSelected,
                                    onTap: () =>
                                        setState(() => _selectedEvent = event),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // Slide-over Detail Drawer
        if (_selectedEvent != null)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _selectedEvent = null),
              child: Container(
                color: Colors.black.withValues(alpha: 0.36),
                alignment: AlignmentDirectional.centerEnd,
                child: GestureDetector(
                  onTap: () {},
                  child: AuditEventDetailDrawer(
                    event: _selectedEvent!,
                    onClose: () => setState(() => _selectedEvent = null),
                    onOpenEntityTimeline: () {
                      final ev = _selectedEvent!;
                      setState(() => _selectedEvent = null);
                      showWatadAuditTimelineDrawer(
                        context,
                        module: ev.module,
                        entityType: ev.entityType,
                        entityId: ev.entityId,
                        entityCode: ev.entityCode,
                        entityTitle: ev.entityTitle,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AuditKpiCard extends StatelessWidget {
  const _AuditKpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.palette,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final WatadSemanticPalette palette;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? palette.tintBg.withValues(alpha: 0.5) : colors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? palette.tintBorder : colors.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: palette.tintBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: palette.tintBorder),
              ),
              child: Icon(icon, size: 17, color: palette.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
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

class _SeverityTab extends StatelessWidget {
  const _SeverityTab({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final WatadSemanticPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? palette.tintBg : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: selected ? palette.tintBorder : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? palette.primary : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.value,
    required this.width,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final double width;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Container(
      width: width,
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.canvas,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.borderStrong),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          dropdownColor: colors.panel,
          style: TextStyle(fontSize: 12, color: colors.textPrimary),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _TableHeaderCell extends StatelessWidget {
  const _TableHeaderCell(this.text, {required this.flex});

  final String text;
  final int flex;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        ),
      ),
    );
  }
}

class _AuditTableRow extends StatelessWidget {
  const _AuditTableRow({
    required this.event,
    required this.isSelected,
    required this.onTap,
  });

  final AuditEvent event;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final modulePalette = auditSemanticPalette(colors, event.module.colorKey);
    final actionPalette = auditSemanticPalette(colors, event.action.colorKey);
    final severityPalette =
        auditSemanticPalette(colors, event.severity.colorKey);

    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.indigo.tintBg.withValues(alpha: 0.4)
              : colors.surface,
          border: Border(
            bottom: BorderSide(color: colors.border),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Text(
                formatAuditTimestamp(event.timestamp),
                style: TextStyle(
                  fontSize: 11.5,
                  color: colors.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AuditTagPill(
                  label: event.module.labelAr,
                  palette: modulePalette,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AuditTagPill(
                  label: event.action.labelAr,
                  palette: actionPalette,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.entityTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      event.entityCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.summaryAr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (event.diffs.isNotEmpty)
                      Text(
                        '${event.diffs.length} حقول معدلة',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: colors.indigo.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else if (event.note != null && event.note!.isNotEmpty)
                      Text(
                        event.note!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.actorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  Text(
                    event.terminalCode,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 1,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AuditTagPill(
                  label: event.severity.labelAr,
                  palette: severityPalette,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Slide-over Event Detail Drawer (`480px`, `Esc` to close).
class AuditEventDetailDrawer extends StatelessWidget {
  const AuditEventDetailDrawer({
    super.key,
    required this.event,
    required this.onClose,
    required this.onOpenEntityTimeline,
  });

  final AuditEvent event;
  final VoidCallback onClose;
  final VoidCallback onOpenEntityTimeline;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final modulePalette = auditSemanticPalette(colors, event.module.colorKey);
    final actionPalette = auditSemanticPalette(colors, event.action.colorKey);
    final severityPalette =
        auditSemanticPalette(colors, event.severity.colorKey);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          color: colors.surface,
          child: Container(
            width: 480,
            height: double.infinity,
            decoration: BoxDecoration(
              color: colors.surface,
              border: BorderDirectional(
                start: BorderSide(color: colors.borderStrong),
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: colors.panel,
                    border: Border(
                      bottom: BorderSide(color: colors.border),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.fact_check_outlined,
                        size: 20,
                        color: colors.indigo.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'تفاصيل حدث التدقيق',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: onClose,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        tooltip: 'إغلاق (Esc)',
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            AuditTagPill(
                              label: event.module.labelAr,
                              palette: modulePalette,
                            ),
                            AuditTagPill(
                              label: event.action.labelAr,
                              palette: actionPalette,
                            ),
                            AuditTagPill(
                              label: event.severity.labelAr,
                              palette: severityPalette,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          event.entityTitle,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          event.summaryAr,
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.canvas,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            children: [
                              _DetailMetaRow(
                                'الكود / المرجع',
                                event.entityCode,
                              ),
                              _DetailMetaRow(
                                'المستخدم المنفذ',
                                '${event.actorName} (${event.actorRoleAr})',
                              ),
                              _DetailMetaRow(
                                'الفرع والطرفية',
                                '${event.branchName} · ${event.terminalCode}',
                              ),
                              _DetailMetaRow(
                                'التوقيت الدقيق',
                                formatAuditTimestamp(event.timestamp),
                              ),
                            ],
                          ),
                        ),
                        if (event.note != null &&
                            event.note!.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            'الملاحظة / السبب',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colors.teal.tintBg.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: colors.teal.tintBorder),
                            ),
                            child: Text(
                              event.note!,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: colors.textPrimary,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                        if (event.diffs.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            'سجل التغييرات (قبل / بعد)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AuditDiffTable(diffs: event.diffs),
                        ],
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.panel,
                    border: Border(
                      top: BorderSide(color: colors.border),
                    ),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 36,
                    child: FilledButton.icon(
                      onPressed: onOpenEntityTimeline,
                      icon: const Icon(Icons.history_rounded, size: 17),
                      label: const Text(
                        'عرض سجل المستند بالكامل',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.indigo.primary,
                        foregroundColor: Colors.white,
                        splashFactory: NoSplash.splashFactory,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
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

class _DetailMetaRow extends StatelessWidget {
  const _DetailMetaRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                color: colors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
