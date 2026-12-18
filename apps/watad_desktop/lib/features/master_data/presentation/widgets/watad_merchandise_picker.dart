import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../models/master_data_models.dart';
import '../../providers/categories_provider.dart';
import '../../utils/merchandise_hierarchy_resolver.dart';

/// Enterprise 3-Level Merchandise Picker (`القطاع ← القسم ← المجموعة`)
/// with instant Group Code reverse auto-fill and inline `+` quick add.
class WatadMerchandisePicker extends ConsumerStatefulWidget {
  const WatadMerchandisePicker({
    super.key,
    required this.selectedCategoryId,
    required this.onGroupSelected,
    this.onIncompleteSelection,
    this.errorText,
    this.compact = false,
  });

  final String? selectedCategoryId;
  final void Function(String groupId, ResolvedMerchandisePath path)
      onGroupSelected;
  final VoidCallback? onIncompleteSelection;
  final String? errorText;
  final bool compact;

  @override
  ConsumerState<WatadMerchandisePicker> createState() =>
      _WatadMerchandisePickerState();
}

class _WatadMerchandisePickerState
    extends ConsumerState<WatadMerchandisePicker> {
  final TextEditingController _quickCodeCtrl = TextEditingController();
  String? _sectorId;
  String? _departmentId;
  String? _groupId;
  String? _quickCodeError;
  bool _quickCodeSuccess = false;

  @override
  void initState() {
    super.initState();
    _syncFromExternal(widget.selectedCategoryId);
  }

  @override
  void didUpdateWidget(covariant WatadMerchandisePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedCategoryId != widget.selectedCategoryId &&
        widget.selectedCategoryId != _groupId) {
      _syncFromExternal(widget.selectedCategoryId);
    }
  }

  void _syncFromExternal(String? categoryId) {
    if (categoryId == null || categoryId.isEmpty) {
      _sectorId = null;
      _departmentId = null;
      _groupId = null;
      return;
    }
    final resolver = ref.read(merchandiseHierarchyProvider);
    final path = resolver.resolvePath(categoryId);
    _sectorId = path.sector?.id;
    _departmentId = path.department?.id;
    _groupId = path.group?.id;
    if (path.group != null) {
      _quickCodeCtrl.text = path.group!.code;
    }
  }

  @override
  void dispose() {
    _quickCodeCtrl.dispose();
    super.dispose();
  }

  void _applyQuickGroupCode() {
    final raw = _quickCodeCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _quickCodeError = null;
        _quickCodeSuccess = false;
      });
      return;
    }
    final resolver = ref.read(merchandiseHierarchyProvider);
    final group = resolver.findGroupByCode(raw);
    if (group == null) {
      setState(() {
        _quickCodeError = 'كود المجموعة غير موجود في المستوى الثالث';
        _quickCodeSuccess = false;
      });
      return;
    }
    final path = resolver.resolvePath(group.id);
    setState(() {
      _sectorId = path.sector?.id;
      _departmentId = path.department?.id;
      _groupId = group.id;
      _quickCodeError = null;
      _quickCodeSuccess = true;
    });
    widget.onGroupSelected(group.id, path);
  }

  Future<void> _openQuickAddDialog({
    required WatadCategoryLevel level,
    required WatadCategoryNode parent,
  }) async {
    final created = await showDialog<WatadCategoryNode>(
      context: context,
      builder: (_) => _QuickAddCategoryNodeDialog(
        level: level,
        parent: parent,
      ),
    );
    if (created == null || !mounted) return;

    final resolver = ref.read(merchandiseHierarchyProvider);
    final path = resolver.resolvePath(created.id);
    setState(() {
      _quickCodeError = null;
      if (created.level == WatadCategoryLevel.department) {
        _sectorId = parent.id;
        _departmentId = created.id;
        _groupId = null;
        widget.onIncompleteSelection?.call();
      } else if (created.level == WatadCategoryLevel.group) {
        _sectorId = path.sector?.id;
        _departmentId = path.department?.id;
        _groupId = created.id;
        _quickCodeCtrl.text = created.code;
        _quickCodeSuccess = true;
        widget.onGroupSelected(created.id, path);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final resolver = ref.watch(merchandiseHierarchyProvider);

    final sectors = resolver.sectors();
    final validSector =
        sectors.any((s) => s.id == _sectorId) ? _sectorId : null;

    final departments = resolver.departmentsFor(validSector);
    final validDept =
        departments.any((d) => d.id == _departmentId) ? _departmentId : null;

    final groups = resolver.groupsFor(
      sectorId: validSector,
      departmentId: validDept,
    );
    final validGroup = groups.any((g) => g.id == _groupId) ? _groupId : null;

    final selectedSectorNode = resolver.byId(validSector);
    final selectedDeptNode = resolver.byId(validDept);
    final resolvedPath = validGroup != null
        ? resolver.resolvePath(validGroup)
        : ResolvedMerchandisePath(
            sector: selectedSectorNode,
            department: selectedDeptNode,
          );
    final inherited = validGroup != null
        ? resolver.resolveInheritedDefaults(validGroup)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quick Group Code Jump Field
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: WatadTextField(
                controller: _quickCodeCtrl,
                label: 'كود المجموعة السريع',
                hintText: 'اكتب كود المجموعة مثل 101 أو 366 واضغط Enter',
                keyboardType: TextInputType.number,
                errorText: _quickCodeError,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                textStyle: context.tabularStyle(textTheme.bodySmall),
                prefixIcon: Icon(
                  Icons.bolt_outlined,
                  size: 16,
                  color: _quickCodeSuccess
                      ? colors.emerald.primary
                      : colors.indigo.primary,
                ),
                onChanged: (_) {
                  if (_quickCodeError != null || _quickCodeSuccess) {
                    setState(() {
                      _quickCodeError = null;
                      _quickCodeSuccess = false;
                    });
                  }
                },
                onSubmitted: (_) => _applyQuickGroupCode(),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: spacing.controlHeight + 4,
              child: OutlinedButton(
                onPressed: _applyQuickGroupCode,
                child: const Text('تطبيق'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3 Synchronized Cascading Dropdowns
        LayoutBuilder(
          builder: (context, constraints) {
            final isThreeCol = constraints.maxWidth >= 620;
            final colWidth = isThreeCol
                ? (constraints.maxWidth - 28) / 3
                : constraints.maxWidth;

            return Wrap(
              spacing: 14,
              runSpacing: 12,
              children: [
                // Level 1: Sector
                SizedBox(
                  width: colWidth,
                  child: WatadDropdownField<String?>(
                    label: 'القطاع (المستوى 1)',
                    isRequired: true,
                    value: validSector,
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('اختر القطاع...'),
                      ),
                      for (final s in sectors)
                        DropdownMenuItem<String?>(
                          value: s.id,
                          child: Text(
                            '${s.code} — ${s.nameAr}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _sectorId = val;
                        _departmentId = null;
                        _groupId = null;
                        _quickCodeCtrl.clear();
                        _quickCodeError = null;
                        _quickCodeSuccess = false;
                      });
                      widget.onIncompleteSelection?.call();
                    },
                  ),
                ),

                // Level 2: Department + Quick Add
                SizedBox(
                  width: colWidth,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: WatadDropdownField<String?>(
                          label: 'القسم / التصنيف (المستوى 2)',
                          isRequired: true,
                          value: validDept,
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                validSector == null
                                    ? 'اختر القطاع أولاً'
                                    : 'اختر القسم...',
                              ),
                            ),
                            for (final d in departments)
                              DropdownMenuItem<String?>(
                                value: d.id,
                                child: Text(
                                  '${d.code} — ${d.nameAr}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (val) {
                            if (val == null) {
                              setState(() {
                                _departmentId = null;
                                _groupId = null;
                                _quickCodeCtrl.clear();
                                _quickCodeSuccess = false;
                              });
                              widget.onIncompleteSelection?.call();
                              return;
                            }
                            final path = resolver.resolvePath(val);
                            setState(() {
                              _sectorId = path.sector?.id ?? _sectorId;
                              _departmentId = val;
                              _groupId = null;
                              _quickCodeCtrl.clear();
                              _quickCodeSuccess = false;
                            });
                            widget.onIncompleteSelection?.call();
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: spacing.controlHeight + 4,
                        width: 34,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: selectedSectorNode == null
                              ? null
                              : () => _openQuickAddDialog(
                                    level: WatadCategoryLevel.department,
                                    parent: selectedSectorNode,
                                  ),
                          child: const Tooltip(
                            message: 'إضافة قسم جديد تحت القطاع',
                            child: Icon(Icons.add, size: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Level 3: Group + Quick Add
                SizedBox(
                  width: colWidth,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: WatadDropdownField<String?>(
                          label: 'المجموعة (المستوى 3)',
                          isRequired: true,
                          errorText: widget.errorText,
                          value: validGroup,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('اختر المجموعة...'),
                            ),
                            for (final g in groups)
                              DropdownMenuItem<String?>(
                                value: g.id,
                                child: Text(
                                  '${g.code} — ${g.nameAr}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (val) {
                            if (val == null) {
                              setState(() {
                                _groupId = null;
                                _quickCodeCtrl.clear();
                                _quickCodeSuccess = false;
                              });
                              widget.onIncompleteSelection?.call();
                              return;
                            }
                            final path = resolver.resolvePath(val);
                            setState(() {
                              _sectorId = path.sector?.id ?? _sectorId;
                              _departmentId =
                                  path.department?.id ?? _departmentId;
                              _groupId = val;
                              if (path.group != null) {
                                _quickCodeCtrl.text = path.group!.code;
                              }
                              _quickCodeError = null;
                              _quickCodeSuccess = false;
                            });
                            widget.onGroupSelected(val, path);
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: spacing.controlHeight + 4,
                        width: 34,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: selectedDeptNode == null
                              ? null
                              : () => _openQuickAddDialog(
                                    level: WatadCategoryLevel.group,
                                    parent: selectedDeptNode,
                                  ),
                          child: const Tooltip(
                            message: 'إضافة مجموعة جديدة تحت القسم',
                            child: Icon(Icons.add, size: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),

        // Live Breadcrumb & Inheritance Summary Bar
        if (resolvedPath.isCompleteLeaf && inherited != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: colors.emerald.tintBg,
              border: Border.all(color: colors.emerald.tintBorder, width: 1),
              borderRadius: BorderRadius.circular(spacing.borderRadius),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.account_tree_outlined,
                      size: 14,
                      color: colors.emerald.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        resolvedPath.fullBreadcrumb,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.emerald.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  '• قطاع ${inherited.sectorNature.labelAr} • ضريبة ${inherited.defaultVatPercent?.toStringAsFixed(0) ?? 14}% • هامش مستهدف ${inherited.targetMarginPercent?.toStringAsFixed(1) ?? '-'}%',
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      color: colors.teal.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: colors.amber.tintBg,
              border: Border.all(color: colors.amber.tintBorder, width: 1),
              borderRadius: BorderRadius.circular(spacing.borderRadius),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 14,
                  color: colors.amber.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'يرجى تحديد المجموعة (المستوى الثالث) لإتمام تصنيف الصنف.',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.amber.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _QuickAddCategoryNodeDialog extends ConsumerStatefulWidget {
  const _QuickAddCategoryNodeDialog({
    required this.level,
    required this.parent,
  });

  final WatadCategoryLevel level;
  final WatadCategoryNode parent;

  @override
  ConsumerState<_QuickAddCategoryNodeDialog> createState() =>
      _QuickAddCategoryNodeDialogState();
}

class _QuickAddCategoryNodeDialogState
    extends ConsumerState<_QuickAddCategoryNodeDialog> {
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final node = WatadCategoryNode(
      id: '',
      code: _codeCtrl.text.trim(),
      nameAr: _nameCtrl.text.trim(),
      parentId: widget.parent.id,
      level: widget.level,
      sectorNature: widget.parent.sectorNature,
      semanticColorKey: widget.parent.semanticColorKey,
      targetMarginPercent: widget.parent.targetMarginPercent,
      defaultVatPercent: widget.parent.defaultVatPercent,
    );
    final res = ref.read(categoriesProvider.notifier).saveNode(
          node,
          isNew: true,
        );
    if (res.error != null) {
      setState(() => _error = res.error);
      return;
    }
    Navigator.of(context).pop(res.saved);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          side: BorderSide(color: colors.borderStrong, width: 1),
        ),
        title: Text(
          widget.level == WatadCategoryLevel.department
              ? 'إضافة قسم جديد تحت ${widget.parent.nameAr}'
              : 'إضافة مجموعة جديدة تحت ${widget.parent.nameAr}',
          style: textTheme.titleSmall,
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WatadTextField(
                controller: _codeCtrl,
                label: 'الكود الرقمي',
                hintText: widget.level == WatadCategoryLevel.department
                    ? 'مثال: 0105'
                    : 'مثال: 118',
                isRequired: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
              const SizedBox(height: 12),
              WatadTextField(
                controller: _nameCtrl,
                label: 'الاسم العربي',
                hintText: widget.level == WatadCategoryLevel.department
                    ? 'مثال: مخبوزات'
                    : 'مثال: بسكويت وكيك',
                isRequired: true,
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.rose.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: _submit,
            child: const Text('حفظ وإضافة'),
          ),
        ],
      ),
    );
  }
}
