import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

import '../../engine/watad_report_engine.dart';
import '../../models/watad_report_column.dart';

@immutable
class _TableDisplayEntry<T> {
  const _TableDisplayEntry.sectionHeader(this.section)
      : row = null,
        subtotalSection = null;
  const _TableDisplayEntry.data(this.row)
      : section = null,
        subtotalSection = null;
  const _TableDisplayEntry.subtotal(this.subtotalSection)
      : section = null,
        row = null;

  final WatadReportSection<T>? section;
  final T? row;
  final WatadReportSection<T>? subtotalSection;
}

/// High-performance virtualized matte enterprise report table supporting dynamic
/// column sets, sorting, grouped sections with subtotals, and sticky grand totals.
class WatadReportTableView<T> extends StatefulWidget {
  const WatadReportTableView({
    super.key,
    required this.visibleColumns,
    required this.result,
    this.sortColumnId,
    this.sortAscending = true,
    required this.onSortColumn,
    this.selectedRowPredicate,
    this.onRowTap,
    this.grandTotalLabel,
    this.grandTotalOverrides,
  });

  final List<WatadReportColumn<T>> visibleColumns;
  final WatadReportResult<T> result;
  final String? sortColumnId;
  final bool sortAscending;
  final ValueChanged<String> onSortColumn;
  final bool Function(T row)? selectedRowPredicate;
  final ValueChanged<T>? onRowTap;
  final String? grandTotalLabel;
  final Map<String, String>? grandTotalOverrides;

  @override
  State<WatadReportTableView<T>> createState() =>
      _WatadReportTableViewState<T>();
}

class _WatadReportTableViewState<T> extends State<WatadReportTableView<T>> {
  final ScrollController _hScrollCtrl = ScrollController();
  bool _hasRemainingScroll = true;

  @override
  void initState() {
    super.initState();
    _hScrollCtrl.addListener(_syncScrollEdge);
  }

  @override
  void dispose() {
    _hScrollCtrl.removeListener(_syncScrollEdge);
    _hScrollCtrl.dispose();
    super.dispose();
  }

  void _syncScrollEdge() {
    if (!_hScrollCtrl.hasClients) return;
    final next = _hScrollCtrl.position.extentAfter > 4.0;
    if (next != _hasRemainingScroll && mounted) {
      setState(() => _hasRemainingScroll = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final visibleColumns = widget.visibleColumns;
    final result = widget.result;
    final sortColumnId = widget.sortColumnId;
    final sortAscending = widget.sortAscending;
    final onSortColumn = widget.onSortColumn;
    final selectedRowPredicate = widget.selectedRowPredicate;
    final onRowTap = widget.onRowTap;
    final grandTotalLabel = widget.grandTotalLabel;
    final grandTotalOverrides = widget.grandTotalOverrides;

    if (visibleColumns.isEmpty) {
      return Center(
        child: Text(
          'يرجى اختيار عمود واحد على الأقل للعرض.',
          style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
        ),
      );
    }

    final displayEntries = <_TableDisplayEntry<T>>[];
    if (result.isGrouped) {
      for (final section in result.sections) {
        displayEntries.add(_TableDisplayEntry.sectionHeader(section));
        for (final row in section.rows) {
          displayEntries.add(_TableDisplayEntry.data(row));
        }
        displayEntries.add(_TableDisplayEntry.subtotal(section));
      }
    } else {
      for (final row in result.flatRows) {
        displayEntries.add(_TableDisplayEntry.data(row));
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: LayoutBuilder(
          builder: (_, cons) {
            final viewportW = cons.maxWidth;
            final rawSumW = visibleColumns.fold<double>(
              0.0,
              (s, c) => s + c.width,
            );
            final scale =
                rawSumW > 0 && rawSumW < viewportW ? (viewportW / rawSumW) : 1.0;
            final colWidths = [
              for (final c in visibleColumns) c.width * scale,
            ];
            final totalTableWidth = colWidths.fold<double>(0.0, (s, w) => s + w);
            final hasHorizontalOverflow = totalTableWidth > viewportW + 1.0;

            return Stack(
              children: [
                Scrollbar(
                  controller: _hScrollCtrl,
                  thumbVisibility: hasHorizontalOverflow,
                  scrollbarOrientation: ScrollbarOrientation.bottom,
                  child: SingleChildScrollView(
                    controller: _hScrollCtrl,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: totalTableWidth,
                      height: cons.maxHeight,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                    // 1. Pinned Column Headers Row
                    Container(
                      height: 38,
                      decoration: BoxDecoration(
                        color: colors.panel,
                        border: Border(
                          bottom: BorderSide(color: colors.borderStrong),
                        ),
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < visibleColumns.length; i++)
                            SizedBox(
                              width: colWidths[i],
                              height: 38,
                              child: InkWell(
                                onTap: () =>
                                    onSortColumn(visibleColumns[i].id),
                                splashFactory: NoSplash.splashFactory,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          visibleColumns[i].label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign:
                                              visibleColumns[i].alignment,
                                          style:
                                              textTheme.labelSmall?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: sortColumnId ==
                                                    visibleColumns[i].id
                                                ? colors.indigo.primary
                                                : colors.textSecondary,
                                          ),
                                        ),
                                      ),
                                      if (sortColumnId == visibleColumns[i].id)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(right: 4),
                                          child: Icon(
                                            sortAscending
                                                ? Icons.arrow_upward
                                                : Icons.arrow_downward,
                                            size: 13,
                                            color: colors.indigo.primary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    // 2. Virtualized Body
                    Expanded(
                      child: displayEntries.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.inbox_outlined,
                                    size: 36,
                                    color: colors.textMuted,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'لا توجد بنود مطابقة للفلاتر الحالية.',
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: colors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : RepaintBoundary(
                              child: ListView.builder(
                                itemCount: displayEntries.length,
                                itemBuilder: (ctx, idx) {
                                  final entry = displayEntries[idx];

                                  if (entry.section != null) {
                                    final sec = entry.section!;
                                    return Container(
                                      height: 34,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.indigo.tintBg,
                                        border: Border(
                                          bottom: BorderSide(
                                            color: colors.indigo.tintBorder,
                                          ),
                                        ),
                                      ),
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        '${sec.title}  (${sec.rows.length} سطر)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.tabularStyle(
                                          textTheme.labelMedium?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: colors.indigo.primary,
                                          ),
                                        ),
                                      ),
                                    );
                                  }

                                  if (entry.subtotalSection != null) {
                                    final sec = entry.subtotalSection!;
                                    return _SummaryStripRow<T>(
                                      label: 'مجموع ${sec.title}',
                                      visibleColumns: visibleColumns,
                                      colWidths: colWidths,
                                      totals: sec.groupTotals,
                                      bgColor: colors.blue.tintBg,
                                      fgColor: colors.blue.primary,
                                      borderColor: colors.blue.tintBorder,
                                    );
                                  }

                                  final row = entry.row as T;
                                  final isSelected =
                                      selectedRowPredicate?.call(row) ?? false;
                                  return InkWell(
                                    onTap: onRowTap != null
                                        ? () => onRowTap(row)
                                        : null,
                                    splashFactory: NoSplash.splashFactory,
                                    child: Container(
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? colors.blue.tintBg
                                            : (idx.isOdd
                                                ? colors.panel
                                                    .withValues(alpha: 0.45)
                                                : colors.surface),
                                        border: Border(
                                          bottom: BorderSide(
                                            color: colors.border
                                                .withValues(alpha: 0.7),
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          for (var c = 0;
                                              c < visibleColumns.length;
                                              c++)
                                            Container(
                                              width: colWidths[c],
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                              ),
                                              alignment: _cellAlignment(
                                                visibleColumns[c],
                                              ),
                                              child: visibleColumns[c]
                                                  .buildDefaultCell(ctx, row),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),

                    // 3. Sticky Grand Totals Row
                    if (result.flatRows.isNotEmpty && cons.maxHeight >= 96)
                      _SummaryStripRow<T>(
                        label: grandTotalLabel ??
                            'الإجمالي (${result.totalRowCount})',
                        visibleColumns: visibleColumns,
                        colWidths: colWidths,
                        totals: result.grandTotals,
                        valueOverrides: grandTotalOverrides,
                        bgColor: colors.emerald.tintBg,
                        fgColor: colors.emerald.primary,
                        borderColor: colors.emerald.tintBorder,
                        isTopBorder: true,
                      ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (hasHorizontalOverflow && _hasRemainingScroll)
                  PositionedDirectional(
                    end: 4,
                    top: 6,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.panel,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: colors.borderStrong),
                        ),
                        child: Icon(
                          Icons.chevron_left_rounded,
                          size: 16,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  static Alignment _cellAlignment<T>(WatadReportColumn<T> col) {
    if (col.alignment == TextAlign.center) return Alignment.center;
    if (col.alignment == TextAlign.end || col.isNumeric) {
      return Alignment.centerLeft;
    }
    return Alignment.centerRight;
  }
}

class _SummaryStripRow<T> extends StatelessWidget {
  const _SummaryStripRow({
    required this.label,
    required this.visibleColumns,
    required this.colWidths,
    required this.totals,
    this.valueOverrides,
    required this.bgColor,
    required this.fgColor,
    required this.borderColor,
    this.isTopBorder = false,
  });

  final String label;
  final List<WatadReportColumn<T>> visibleColumns;
  final List<double> colWidths;
  final Map<String, double> totals;
  final Map<String, String>? valueOverrides;
  final Color bgColor;
  final Color fgColor;
  final Color borderColor;
  final bool isTopBorder;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          top: isTopBorder ? BorderSide(color: borderColor) : BorderSide.none,
          bottom:
              !isTopBorder ? BorderSide(color: borderColor) : BorderSide.none,
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < visibleColumns.length; i++)
            Container(
              width: colWidths[i],
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: i == 0
                  ? Alignment.centerRight
                  : (visibleColumns[i].isNumeric
                      ? Alignment.centerLeft
                      : Alignment.center),
              child: i == 0
                  ? Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          color: fgColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  : (valueOverrides?.containsKey(visibleColumns[i].id) == true
                      ? Text(
                          valueOverrides![visibleColumns[i].id]!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tabularStyle(
                            textTheme.labelSmall?.copyWith(
                              color: fgColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : (totals.containsKey(visibleColumns[i].id)
                          ? Text(
                              visibleColumns[i]
                                  .formatTotal(totals[visibleColumns[i].id]!),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  color: fgColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            )
                          : const SizedBox.shrink())),
            ),
        ],
      ),
    );
  }
}
