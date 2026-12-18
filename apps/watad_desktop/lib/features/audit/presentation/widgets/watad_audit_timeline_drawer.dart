import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../models/audit_models.dart';
import '../../providers/audit_log_provider.dart';
import 'audit_ui_helpers.dart';

enum _TimelineFilter {
  all('الكل'),
  changes('التعديلات'),
  notes('الملاحظات'),
  critical('حرج');

  const _TimelineFilter(this.labelAr);
  final String labelAr;
}

/// Opens [WatadAuditTimelineDrawer] as a slide-over right-hand/left-hand
/// enterprise drawer (`480px`, `Esc` to close).
Future<void> showWatadAuditTimelineDrawer(
  BuildContext context, {
  required AuditModule module,
  required String entityType,
  required String entityId,
  required String entityCode,
  required String entityTitle,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'إغلاق سجل التدقيق',
    barrierColor: Colors.black.withValues(alpha: 0.42),
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (dialogContext, _, _) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Material(
            color: Colors.transparent,
            child: WatadAuditTimelineDrawer(
              module: module,
              entityType: entityType,
              entityId: entityId,
              entityCode: entityCode,
              entityTitle: entityTitle,
              onClose: () => Navigator.of(dialogContext).pop(),
            ),
          ),
        ),
      );
    },
  );
}

/// Compact `34px` enterprise header button displaying live audit event count
/// for a specific entity and opening [WatadAuditTimelineDrawer].
class WatadAuditHistoryButton extends ConsumerWidget {
  const WatadAuditHistoryButton({
    super.key,
    required this.module,
    required this.entityType,
    required this.entityId,
    required this.entityCode,
    required this.entityTitle,
  });

  final AuditModule module;
  final String entityType;
  final String entityId;
  final String entityCode;
  final String entityTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final count = ref.watch(
      entityAuditCountProvider((entityType: entityType, entityId: entityId)),
    );

    return Tooltip(
      message: 'عرض سجل التعديلات والملاحظات الداخلية',
      child: InkWell(
        onTap: () => showWatadAuditTimelineDrawer(
          context,
          module: module,
          entityType: entityType,
          entityId: entityId,
          entityCode: entityCode,
          entityTitle: entityTitle,
        ),
        splashFactory: NoSplash.splashFactory,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: colors.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.history_rounded,
                size: 16,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'السجل',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: colors.indigo.tintBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.indigo.tintBorder),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.indigo.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

/// Reusable Odoo-Chatter-style Timeline & Internal Notes Drawer (`480px`).
class WatadAuditTimelineDrawer extends ConsumerStatefulWidget {
  const WatadAuditTimelineDrawer({
    super.key,
    required this.module,
    required this.entityType,
    required this.entityId,
    required this.entityCode,
    required this.entityTitle,
    required this.onClose,
  });

  final AuditModule module;
  final String entityType;
  final String entityId;
  final String entityCode;
  final String entityTitle;
  final VoidCallback onClose;

  @override
  ConsumerState<WatadAuditTimelineDrawer> createState() =>
      _WatadAuditTimelineDrawerState();
}

class _WatadAuditTimelineDrawerState
    extends ConsumerState<WatadAuditTimelineDrawer> {
  final TextEditingController _noteController = TextEditingController();
  _TimelineFilter _filter = _TimelineFilter.all;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _submitNote() {
    final text = _noteController.text.trim();
    if (text.isEmpty) return;
    ref.read(auditLogProvider.notifier).addInternalNote(
          module: widget.module,
          entityType: widget.entityType,
          entityId: widget.entityId,
          entityCode: widget.entityCode,
          entityTitle: widget.entityTitle,
          noteText: text,
        );
    _noteController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final allEvents = ref.watch(
      entityAuditEventsProvider(
        (entityType: widget.entityType, entityId: widget.entityId),
      ),
    );

    final filteredEvents = switch (_filter) {
      _TimelineFilter.all => allEvents,
      _TimelineFilter.changes =>
        allEvents.where((e) => !e.isInternalNote).toList(growable: false),
      _TimelineFilter.notes =>
        allEvents.where((e) => e.isInternalNote).toList(growable: false),
      _TimelineFilter.critical => allEvents
          .where((e) => e.severity == AuditSeverity.critical)
          .toList(growable: false),
    };

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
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
              // Top Header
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
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: colors.indigo.tintBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: colors.indigo.tintBorder),
                      ),
                      child: Icon(
                        Icons.history_rounded,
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
                              Flexible(
                                child: Text(
                                  'سجل التدقيق والملاحظات',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              AuditTagPill(
                                label: widget.entityCode,
                                palette: colors.blue,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.entityTitle,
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
                    IconButton(
                      onPressed: widget.onClose,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      tooltip: 'إغلاق (Esc)',
                      style: IconButton.styleFrom(
                        splashFactory: NoSplash.splashFactory,
                        foregroundColor: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              // Pinned Chatter Internal Note Composer
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.canvas,
                  border: Border(
                    bottom: BorderSide(color: colors.border),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CallbackShortcuts(
                      bindings: {
                        const SingleActivator(
                          LogicalKeyboardKey.enter,
                          control: true,
                        ): _submitNote,
                      },
                      child: TextField(
                        controller: _noteController,
                        minLines: 2,
                        maxLines: 3,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'أضف ملاحظة داخلية...',
                          hintStyle: TextStyle(
                            fontSize: 12.5,
                            color: colors.textMuted,
                          ),
                          filled: true,
                          fillColor: colors.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(color: colors.borderStrong),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(color: colors.borderStrong),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(color: colors.teal.primary),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: colors.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'ملاحظة داخلية للفريق (Ctrl+Enter للإرسال)',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 30,
                          child: FilledButton.icon(
                            onPressed: _submitNote,
                            icon: const Icon(Icons.send_rounded, size: 14),
                            label: const Text(
                              'إرسال',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.teal.primary,
                              foregroundColor: Colors.white,
                              splashFactory: NoSplash.splashFactory,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Filter Pills
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(
                    bottom: BorderSide(color: colors.border),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final tab in _TimelineFilter.values)
                            InkWell(
                              onTap: () => setState(() => _filter = tab),
                              splashFactory: NoSplash.splashFactory,
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _filter == tab
                                      ? colors.indigo.tintBg
                                      : colors.canvas,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _filter == tab
                                        ? colors.indigo.tintBorder
                                        : colors.border,
                                  ),
                                ),
                                child: Text(
                                  tab.labelAr,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: _filter == tab
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: _filter == tab
                                        ? colors.indigo.primary
                                        : colors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${filteredEvents.length} حدث',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.textMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),

              // Chronological Timeline
              Expanded(
                child: RepaintBoundary(
                  child: filteredEvents.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.history_toggle_off_rounded,
                                size: 36,
                                color: colors.textMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'لا توجد أحداث مطابقة لهذا الفلتر',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: filteredEvents.length,
                          itemBuilder: (context, index) {
                            final event = filteredEvents[index];
                            final isLast = index == filteredEvents.length - 1;
                            return _TimelineEventCard(
                              event: event,
                              isLast: isLast,
                            );
                          },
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

class _TimelineEventCard extends StatelessWidget {
  const _TimelineEventCard({
    required this.event,
    required this.isLast,
  });

  final AuditEvent event;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final actionPalette = auditSemanticPalette(colors, event.action.colorKey);
    final severityPalette =
        auditSemanticPalette(colors, event.severity.colorKey);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline track & dot
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    color: actionPalette.tintBg,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: actionPalette.primary,
                      width: 2,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: colors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Event Card
          Expanded(
            child: Container(
              margin: EdgeInsets.only(bottom: isLast ? 4 : 12),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: event.isInternalNote
                    ? colors.teal.tintBg.withValues(alpha: 0.45)
                    : colors.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: event.isInternalNote
                      ? colors.teal.tintBorder
                      : colors.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 11,
                        backgroundColor: colors.blue.tintBg,
                        child: Text(
                          auditActorInitials(event.actorName),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: colors.blue.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${event.actorName} · ${event.actorRoleAr}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        formatAuditTimestamp(event.timestamp),
                        style: TextStyle(
                          fontSize: 10.5,
                          color: colors.textMuted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      AuditTagPill(
                        label: event.action.labelAr,
                        palette: actionPalette,
                      ),
                      if (event.severity != AuditSeverity.info)
                        AuditTagPill(
                          label: event.severity.labelAr,
                          palette: severityPalette,
                        ),
                      AuditTagPill(
                        label: event.terminalCode,
                        palette: colors.indigo,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    event.summaryAr,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                  if (event.note != null && event.note!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colors.canvas,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: colors.border),
                      ),
                      child: Text(
                        event.note!,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                  if (event.diffs.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    AuditDiffTable(diffs: event.diffs),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
