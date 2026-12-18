import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../models/master_data_models.dart';
import '../providers/units_provider.dart';

/// Screen 3: Units of Measure (`إدارة الوحدات`) with fraction support badges
/// and fast inline/panel form supporting `Enter` submission.
class UnitsScreen extends ConsumerStatefulWidget {
  const UnitsScreen({super.key});

  @override
  ConsumerState<UnitsScreen> createState() => _UnitsScreenState();
}

class _UnitsScreenState extends ConsumerState<UnitsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _symbolCtrl = TextEditingController();

  String _query = '';
  WatadUnitKind? _kindFilter;
  WatadUnitKind _formKind = WatadUnitKind.count;
  bool _allowFractions = false;
  bool _isActive = true;
  String? _editingId;
  bool _showForm = false;
  String? _formError;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _symbolCtrl.dispose();
    super.dispose();
  }

  void _openCreate() {
    setState(() {
      _editingId = null;
      _codeCtrl.clear();
      _nameCtrl.clear();
      _symbolCtrl.clear();
      _formKind = WatadUnitKind.count;
      _allowFractions = false;
      _isActive = true;
      _formError = null;
      _showForm = true;
    });
  }

  void _openEdit(WatadUnit unit) {
    setState(() {
      _editingId = unit.id;
      _codeCtrl.text = unit.code;
      _nameCtrl.text = unit.nameAr;
      _symbolCtrl.text = unit.shortSymbol;
      _formKind = unit.unitKind;
      _allowFractions = unit.allowFractions;
      _isActive = unit.isActive;
      _formError = null;
      _showForm = true;
    });
  }

  void _submit() {
    final notifier = ref.read(unitsProvider.notifier);
    final isNew = _editingId == null;
    final err = notifier.saveUnit(
      WatadUnit(
        id: _editingId ?? '',
        code: _codeCtrl.text,
        nameAr: _nameCtrl.text,
        shortSymbol: _symbolCtrl.text,
        unitKind: _formKind,
        allowFractions: _allowFractions,
        isActive: _isActive,
      ),
      isNew: isNew,
    );
    if (err != null) {
      setState(() => _formError = err);
      return;
    }
    setState(() {
      _showForm = false;
      _formError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final units = ref.watch(unitsProvider);
    final notifier = ref.read(unitsProvider.notifier);

    final filtered = units.where((u) {
      if (_kindFilter != null && u.unitKind != _kindFilter) return false;
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return u.code.toLowerCase().contains(q) ||
          u.nameAr.toLowerCase().contains(q) ||
          u.shortSymbol.toLowerCase().contains(q);
    }).toList(growable: false);

    return Padding(
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('إدارة الوحدات', style: textTheme.titleLarge),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.panel,
                      border: Border.all(color: colors.border, width: 1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${filtered.length} وحدة',
                      style: context.tabularStyle(textTheme.labelSmall),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 230,
                    height: spacing.controlHeight,
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      style: textTheme.bodySmall,
                      decoration: const InputDecoration(
                        hintText: 'بحث بالكود أو الاسم...',
                        prefixIcon: Icon(Icons.search, size: 16),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: spacing.controlHeight,
                    child: FilledButton.icon(
                      onPressed: _openCreate,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('إضافة وحدة'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _UnitFilterChip(
                  label: 'الكل',
                  selected: _kindFilter == null,
                  palette: colors.blue,
                  onTap: () => setState(() => _kindFilter = null),
                ),
                const SizedBox(width: 6),
                for (final k in WatadUnitKind.values) ...[
                  _UnitFilterChip(
                    label: k.labelAr,
                    selected: _kindFilter == k,
                    palette: k.colorKey.resolve(colors),
                    onTap: () => setState(() => _kindFilter = k),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          if (_showForm) ...[
            SizedBox(height: spacing.md),
            Container(
              padding: EdgeInsets.all(spacing.md),
              decoration: BoxDecoration(
                color: colors.panel,
                border: Border.all(color: colors.borderStrong, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        _editingId == null ? 'وحدة جديدة' : 'تعديل الوحدة',
                        style: textTheme.titleSmall,
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => setState(() => _showForm = false),
                        icon: const Icon(Icons.close, size: 16),
                      ),
                    ],
                  ),
                  if (_formError != null) ...[
                    Text(
                      _formError!,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.rose.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Wrap(
                    spacing: 14,
                    runSpacing: 16,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      SizedBox(
                        width: 130,
                        child: WatadTextField(
                          controller: _codeCtrl,
                          label: 'الكود',
                          hintText: 'KG',
                          isRequired: true,
                          onSubmitted: (_) => _submit(),
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: WatadTextField(
                          controller: _nameCtrl,
                          label: 'الاسم العربي',
                          hintText: 'كيلوجرام',
                          isRequired: true,
                          onSubmitted: (_) => _submit(),
                        ),
                      ),
                      SizedBox(
                        width: 140,
                        child: WatadTextField(
                          controller: _symbolCtrl,
                          label: 'اختصار الإيصال',
                          hintText: 'كجم',
                          isRequired: true,
                          onSubmitted: (_) => _submit(),
                        ),
                      ),
                      SizedBox(
                        width: 150,
                        child: WatadDropdownField<WatadUnitKind>(
                          label: 'النوع',
                          value: _formKind,
                          items: [
                            for (final k in WatadUnitKind.values)
                              DropdownMenuItem(
                                value: k,
                                child: Text(k.labelAr),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _formKind = v;
                                if (v != WatadUnitKind.count) {
                                  _allowFractions = true;
                                }
                              });
                            }
                          },
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: WatadToggleRow(
                          label: 'يقبل الكسور (0.350)',
                          value: _allowFractions,
                          onChanged: (v) => setState(() => _allowFractions = v),
                        ),
                      ),
                      SizedBox(
                        height: spacing.controlHeight + 4,
                        child: FilledButton(
                          onPressed: _submit,
                          child: const Text('حفظ'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          SizedBox(height: spacing.md),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: Column(
                children: [
                  Container(
                    height: spacing.rowHeight,
                    color: colors.tableHeader,
                    padding: EdgeInsets.symmetric(horizontal: spacing.md),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text('الكود', style: textTheme.labelSmall),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text('اسم الوحدة', style: textTheme.labelSmall),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text('الإيصال', style: textTheme.labelSmall),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text('النوع', style: textTheme.labelSmall),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text('الكسور العشرية', style: textTheme.labelSmall),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'الحالة',
                            textAlign: TextAlign.center,
                            style: textTheme.labelSmall,
                          ),
                        ),
                        const SizedBox(width: 44),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: colors.border),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              'لا توجد وحدات مطابقة',
                              style: textTheme.bodySmall
                                  ?.copyWith(color: colors.textMuted),
                            ),
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              thickness: 1,
                              color: colors.border,
                            ),
                            itemBuilder: (context, idx) {
                              final u = filtered[idx];
                              final kindPal = u.unitKind.colorKey.resolve(colors);
                              final statusPal =
                                  u.isActive ? colors.emerald : colors.rose;
                              return Container(
                                height: spacing.rowHeight,
                                color: idx.isOdd
                                    ? colors.tableRowAlt
                                    : colors.surface,
                                padding: EdgeInsets.symmetric(
                                  horizontal: spacing.md,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        u.code,
                                        style: context.tabularStyle(
                                          textTheme.bodySmall?.copyWith(
                                            color: colors.accent,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        u.nameAr,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        u.shortSymbol,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall,
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Align(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: kindPal.tintBg,
                                            border: Border.all(
                                              color: kindPal.tintBorder,
                                              width: 1,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            u.unitKind.labelAr,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.labelSmall?.copyWith(
                                              fontSize: 10,
                                              color: kindPal.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Align(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: u.allowFractions
                                                ? colors.teal.tintBg
                                                : colors.panel,
                                            border: Border.all(
                                              color: u.allowFractions
                                                  ? colors.teal.tintBorder
                                                  : colors.border,
                                              width: 1,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            u.allowFractions
                                                ? 'يقبل الكسور (0.350)'
                                                : 'أعداد صحيحة فقط',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: context.tabularStyle(
                                              textTheme.labelSmall?.copyWith(
                                                fontSize: 10,
                                                color: u.allowFractions
                                                    ? colors.teal.primary
                                                    : colors.textMuted,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Center(
                                        child: InkWell(
                                          onTap: () =>
                                              notifier.toggleActive(u.id),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: statusPal.tintBg,
                                              border: Border.all(
                                                color: statusPal.tintBorder,
                                                width: 1,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              u.isActive ? 'نشط' : 'موقوف',
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                fontSize: 10,
                                                color: statusPal.primary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 44,
                                      child: IconButton(
                                        onPressed: () => _openEdit(u),
                                        tooltip: 'تعديل',
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 16,
                                          color: colors.textSecondary,
                                        ),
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
            ),
          ),
        ],
      ),
    );
  }
}

class _UnitFilterChip extends StatelessWidget {
  const _UnitFilterChip({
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
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? palette.tintBg : colors.surface,
          border: Border.all(
            color: selected ? palette.tintBorder : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected ? palette.primary : colors.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
        ),
      ),
    );
  }
}
