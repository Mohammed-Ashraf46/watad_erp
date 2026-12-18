import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

import '../../models/watad_report_column.dart';

/// Grouped Report Column Chooser & Order Organizer dialog.
class WatadReportColumnChooserDialog<T> extends StatefulWidget {
  const WatadReportColumnChooserDialog({
    super.key,
    required this.allColumns,
    required this.selectedColumnIds,
    required this.defaultColumnIds,
    required this.essentialColumnIds,
    required this.onSaveCustomPreset,
  });

  final List<WatadReportColumn<T>> allColumns;
  final List<String> selectedColumnIds;
  final List<String> defaultColumnIds;
  final List<String> essentialColumnIds;
  final ValueChanged<({String name, List<String> columnIds})> onSaveCustomPreset;

  static Future<List<String>?> show<T>(
    BuildContext context, {
    required List<WatadReportColumn<T>> allColumns,
    required List<String> selectedColumnIds,
    required List<String> defaultColumnIds,
    required List<String> essentialColumnIds,
    required ValueChanged<({String name, List<String> columnIds})>
        onSaveCustomPreset,
  }) {
    return showDialog<List<String>>(
      context: context,
      builder: (_) => WatadReportColumnChooserDialog<T>(
        allColumns: allColumns,
        selectedColumnIds: selectedColumnIds,
        defaultColumnIds: defaultColumnIds,
        essentialColumnIds: essentialColumnIds,
        onSaveCustomPreset: onSaveCustomPreset,
      ),
    );
  }

  @override
  State<WatadReportColumnChooserDialog<T>> createState() =>
      _WatadReportColumnChooserDialogState<T>();
}

class _WatadReportColumnChooserDialogState<T>
    extends State<WatadReportColumnChooserDialog<T>> {
  late List<String> _selectedIds;
  final TextEditingController _presetCtrl = TextEditingController();
  String _search = '';

  @override
  void initState() {
    super.initState();
    _selectedIds = List<String>.from(widget.selectedColumnIds);
  }

  @override
  void dispose() {
    _presetCtrl.dispose();
    super.dispose();
  }

  void _toggleColumn(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        if (_selectedIds.length <= 1) return;
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _moveSelected(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _selectedIds.length) return;
    setState(() {
      final item = _selectedIds.removeAt(index);
      _selectedIds.insert(target, item);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final colById = {for (final c in widget.allColumns) c.id: c};
    final q = _search.trim().toLowerCase();

    final grouped =
        <WatadReportColumnCategory, List<WatadReportColumn<T>>>{};
    for (final col in widget.allColumns) {
      if (q.isNotEmpty && !col.label.toLowerCase().contains(q)) continue;
      grouped.putIfAbsent(col.category, () => []).add(col);
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860, maxHeight: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(bottom: BorderSide(color: colors.border)),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(10)),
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
                        Icons.view_column_outlined,
                        size: 17,
                        color: colors.indigo.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تخصيص وترتيب أعمدة التقرير',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'الأعمدة الظاهرة هنا هي فقط التي ستظهر في الجدول وتصدير Excel و PDF (${_selectedIds.length} / ${widget.allColumns.length})',
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),

              // Quick Toolbar
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 220,
                      child: WatadTextField(
                        hintText: 'بحث في الأعمدة...',
                        prefixIcon: const Icon(Icons.search, size: 16),
                        onChanged: (v) => setState(() => _search = v),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _selectedIds = [
                          for (final c in widget.allColumns) c.id,
                        ];
                      }),
                      child: const Text('تحديد الكل'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _selectedIds = List<String>.from(
                          widget.essentialColumnIds,
                        );
                      }),
                      child: const Text('الأساسي فقط'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _selectedIds = List<String>.from(
                          widget.defaultColumnIds,
                        );
                      }),
                      child: const Text('استعادة الافتراضي'),
                    ),
                  ],
                ),
              ),

              // Body: Left grouped checkboxes, Right selected order
              Expanded(
                child: LayoutBuilder(
                  builder: (_, cons) {
                    final split = cons.maxWidth >= 620;
                    final groupsList = ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        for (final cat in WatadReportColumnCategory.values)
                          if (grouped.containsKey(cat)) ...[
                            Text(
                              cat.labelAr,
                              style: textTheme.labelMedium?.copyWith(
                                color: colors.indigo.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final col in grouped[cat]!)
                                  _ColumnCheckChip(
                                    label: col.label,
                                    selected: _selectedIds.contains(col.id),
                                    onTap: () => _toggleColumn(col.id),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                      ],
                    );

                    final orderPanel = Container(
                      decoration: BoxDecoration(
                        color: colors.panel,
                        border: Border(
                          right: split
                              ? BorderSide(color: colors.border)
                              : BorderSide.none,
                          top: split
                              ? BorderSide.none
                              : BorderSide(color: colors.border),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: colors.border),
                              ),
                            ),
                            child: Text(
                              'ترتيب العرض (${_selectedIds.length})',
                              style: context.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListView.builder(
                              padding: const EdgeInsets.all(8),
                              itemCount: _selectedIds.length,
                              itemBuilder: (_, idx) {
                                final id = _selectedIds[idx];
                                final col = colById[id];
                                if (col == null) return const SizedBox.shrink();
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(color: colors.border),
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        '${idx + 1}.',
                                        style: context.tabularStyle(
                                          textTheme.labelSmall?.copyWith(
                                            color: colors.textMuted,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          col.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.labelSmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: idx == 0
                                            ? null
                                            : () => _moveSelected(idx, -1),
                                        icon: const Icon(
                                          Icons.arrow_upward,
                                          size: 14,
                                        ),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 24,
                                          minHeight: 24,
                                        ),
                                      ),
                                      IconButton(
                                        onPressed:
                                            idx == _selectedIds.length - 1
                                                ? null
                                                : () => _moveSelected(idx, 1),
                                        icon: const Icon(
                                          Icons.arrow_downward,
                                          size: 14,
                                        ),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 24,
                                          minHeight: 24,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    );

                    if (split) {
                      return Row(
                        children: [
                          Expanded(flex: 6, child: groupsList),
                          Expanded(flex: 4, child: orderPanel),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Expanded(flex: 6, child: groupsList),
                        Expanded(flex: 4, child: orderPanel),
                      ],
                    );
                  },
                ),
              ),

              // Bottom Save-as-Preset & Apply Actions
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(top: BorderSide(color: colors.border)),
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(10)),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 210,
                          child: WatadTextField(
                            controller: _presetCtrl,
                            hintText: 'اسم قالب جديد (اختياري)...',
                          ),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton.icon(
                          onPressed: () {
                            final name = _presetCtrl.text.trim();
                            if (name.isEmpty) return;
                            widget.onSaveCustomPreset((
                              name: name,
                              columnIds: List<String>.from(_selectedIds),
                            ));
                            Navigator.of(context).pop(_selectedIds);
                          },
                          icon: const Icon(Icons.bookmark_add_outlined, size: 15),
                          label: const Text('حفظ وتطبيق'),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('إلغاء'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: () =>
                              Navigator.of(context).pop(_selectedIds),
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('تطبيق الأعمدة'),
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
    );
  }
}

class _ColumnCheckChip extends StatelessWidget {
  const _ColumnCheckChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? colors.emerald.tintBg : colors.surface,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: selected ? colors.emerald.tintBorder : colors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check_box : Icons.check_box_outline_blank,
              size: 16,
              color: selected ? colors.emerald.primary : colors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(
                color: selected ? colors.emerald.primary : colors.textPrimary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
