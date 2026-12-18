import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

import '../../../master_data/models/master_data_models.dart';
import '../../models/audit_models.dart';

/// Resolves a [MasterSemanticColor] key into [WatadSemanticPalette].
WatadSemanticPalette auditSemanticPalette(
  WatadColors colors,
  MasterSemanticColor key,
) {
  return switch (key) {
    MasterSemanticColor.emerald => colors.emerald,
    MasterSemanticColor.teal => colors.teal,
    MasterSemanticColor.blue => colors.blue,
    MasterSemanticColor.indigo => colors.indigo,
    MasterSemanticColor.amber => colors.amber,
    MasterSemanticColor.rose => colors.rose,
  };
}

/// Formats [dt] as `YYYY-MM-DD · HH:mm` for enterprise audit tables and drawers.
String formatAuditTimestamp(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '$y-$m-$d · $hh:$mm';
}

/// Extracts clean 1-2 Arabic initials for actor avatar badges.
String auditActorInitials(String fullName) {
  final parts = fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '؟';
  if (parts.length == 1) return parts.first.characters.take(2).toString();
  return '${parts.first.characters.first}${parts[1].characters.first}';
}

/// Reusable semantic tag pill for audit modules, actions, and severities.
class AuditTagPill extends StatelessWidget {
  const AuditTagPill({
    super.key,
    required this.label,
    required this.palette,
    this.icon,
    this.fontSize = 11,
  });

  final String label;
  final WatadSemanticPalette palette;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: palette.tintBg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: palette.tintBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 1, color: palette.primary),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: palette.primary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact `قبل | بعد` diff table used in both [WatadAuditTimelineDrawer]
/// and [AuditEventDetailDrawer].
class AuditDiffTable extends StatelessWidget {
  const AuditDiffTable({
    super.key,
    required this.diffs,
  });

  final List<AuditFieldDiff> diffs;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Container(
      decoration: BoxDecoration(
        color: colors.canvas,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colors.panel,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(5)),
              border: Border(bottom: BorderSide(color: colors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'الحقل',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'قبل',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.rose.primary,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'بعد',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.emerald.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < diffs.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                border: i == diffs.length - 1
                    ? null
                    : Border(bottom: BorderSide(color: colors.border)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        if (diffs[i].isSensitive) ...[
                          Icon(
                            Icons.shield_outlined,
                            size: 12,
                            color: colors.amber.primary,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            diffs[i].fieldLabelAr,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Container(
                      margin: const EdgeInsetsDirectional.only(end: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.rose.tintBg,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        diffs[i].oldValue,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.rose.primary,
                          decoration: TextDecoration.lineThrough,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.emerald.tintBg,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        diffs[i].newValue,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.emerald.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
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
}
