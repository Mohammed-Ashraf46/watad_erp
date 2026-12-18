import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../products/providers/products_provider.dart';
import '../models/master_data_models.dart';
import '../providers/categories_provider.dart';

/// Screen 2: Merchandise Hierarchy Tree (`شجرة التصنيفات والمجموعات`)
/// Responsive two-pane split: Interactive Tree Browser + Node Inspector/Editor.
class CategoriesTreeScreen extends ConsumerStatefulWidget {
  const CategoriesTreeScreen({super.key});

  @override
  ConsumerState<CategoriesTreeScreen> createState() =>
      _CategoriesTreeScreenState();
}

class _CategoriesTreeScreenState extends ConsumerState<CategoriesTreeScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _nameArCtrl = TextEditingController();
  final TextEditingController _nameEnCtrl = TextEditingController();
  final TextEditingController _marginCtrl = TextEditingController();
  final TextEditingController _vatCtrl = TextEditingController();

  String _query = '';
  WatadSectorNature? _sectorFilter;
  final Set<String> _expandedIds = <String>{'cat_01', 'cat_0101', 'cat_02', 'cat_0201'};

  String? _selectedNodeId;
  bool _isCreating = false;
  String? _formParentId;
  WatadCategoryLevel _formLevel = WatadCategoryLevel.division;
  WatadSectorNature _formSector = WatadSectorNature.food;
  MasterSemanticColor _formColor = MasterSemanticColor.emerald;
  bool _formActive = true;
  String? _formError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nodes = ref.read(categoriesProvider);
      if (nodes.isNotEmpty) {
        _selectNode(nodes.first);
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _codeCtrl.dispose();
    _nameArCtrl.dispose();
    _nameEnCtrl.dispose();
    _marginCtrl.dispose();
    _vatCtrl.dispose();
    super.dispose();
  }

  void _selectNode(WatadCategoryNode node) {
    setState(() {
      _isCreating = false;
      _selectedNodeId = node.id;
      _formParentId = node.parentId;
      _formLevel = node.level;
      _formSector = node.sectorNature;
      _formColor = node.semanticColorKey;
      _formActive = node.isActive;
      _codeCtrl.text = node.code;
      _nameArCtrl.text = node.nameAr;
      _nameEnCtrl.text = node.nameEn;
      _marginCtrl.text = node.targetMarginPercent?.toString() ?? '';
      _vatCtrl.text = node.defaultVatPercent?.toString() ?? '';
      _formError = null;
    });
  }

  void _startCreateRoot() {
    setState(() {
      _isCreating = true;
      _selectedNodeId = null;
      _formParentId = null;
      _formLevel = WatadCategoryLevel.division;
      _formSector = WatadSectorNature.food;
      _formColor = MasterSemanticColor.emerald;
      _formActive = true;
      _codeCtrl.clear();
      _nameArCtrl.clear();
      _nameEnCtrl.clear();
      _marginCtrl.text = '18.0';
      _vatCtrl.text = '14.0';
      _formError = null;
    });
  }

  void _startCreateChild(WatadCategoryNode parent) {
    final childLevel = parent.level.childLevel;
    if (childLevel == null) {
      setState(() {
        _formError = 'المجموعة (${parent.nameAr}) هي المستوى الأخير في الشجرة.';
      });
      return;
    }
    setState(() {
      _isCreating = true;
      _selectedNodeId = null;
      _formParentId = parent.id;
      _formLevel = childLevel;
      _formSector = parent.sectorNature;
      _formColor = parent.semanticColorKey;
      _formActive = true;
      _expandedIds.add(parent.id);
      _codeCtrl.clear();
      _nameArCtrl.clear();
      _nameEnCtrl.clear();
      _marginCtrl.text = parent.targetMarginPercent?.toString() ?? '';
      _vatCtrl.text = parent.defaultVatPercent?.toString() ?? '';
      _formError = null;
    });
  }

  void _saveForm() {
    final notifier = ref.read(categoriesProvider.notifier);
    final existing = _selectedNodeId != null
        ? ref
            .read(categoriesProvider)
            .cast<WatadCategoryNode?>()
            .firstWhere((n) => n?.id == _selectedNodeId, orElse: () => null)
        : null;

    final margin = double.tryParse(_marginCtrl.text.trim());
    final vat = double.tryParse(_vatCtrl.text.trim());

    final input = WatadCategoryNode(
      id: _isCreating ? '' : (_selectedNodeId ?? ''),
      code: _codeCtrl.text,
      nameAr: _nameArCtrl.text,
      nameEn: _nameEnCtrl.text.trim(),
      parentId: _formParentId,
      level: _formLevel,
      sectorNature: _formSector,
      semanticColorKey: _formColor,
      targetMarginPercent: margin,
      defaultVatPercent: vat,
      isActive: _formActive,
      mockProductCount: existing?.mockProductCount ?? 0,
    );

    final result = notifier.saveNode(input, isNew: _isCreating);
    if (result.error != null) {
      setState(() => _formError = result.error);
      return;
    }
    if (result.saved != null) {
      if (_formParentId != null) {
        _expandedIds.add(_formParentId!);
      }
      _selectNode(result.saved!);
    }
  }

  void _deleteSelected() {
    final id = _selectedNodeId;
    if (id == null) return;
    final notifier = ref.read(categoriesProvider.notifier);
    final err = notifier.deleteNode(id);
    if (err != null) {
      setState(() => _formError = err);
      return;
    }
    final remaining = ref.read(categoriesProvider);
    if (remaining.isNotEmpty) {
      _selectNode(remaining.first);
    } else {
      _startCreateRoot();
    }
  }

  Set<String> _computeVisibleIds(List<WatadCategoryNode> all) {
    final q = _query.trim().toLowerCase();
    final map = {for (final n in all) n.id: n};
    final visible = <String>{};

    for (final node in all) {
      final matchesSector =
          _sectorFilter == null || node.sectorNature == _sectorFilter;
      final matchesQuery = q.isEmpty ||
          node.code.toLowerCase().contains(q) ||
          node.nameAr.toLowerCase().contains(q) ||
          node.nameEn.toLowerCase().contains(q);

      if (matchesSector && matchesQuery) {
        // Include node and all ancestors so tree path is visible
        WatadCategoryNode? cur = node;
        var guard = 0;
        while (cur != null && guard < 10) {
          visible.add(cur.id);
          if (q.isNotEmpty && cur.parentId != null) {
            _expandedIds.add(cur.parentId!);
          }
          cur = cur.parentId != null ? map[cur.parentId] : null;
          guard++;
        }
      }
    }
    return visible;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final allNodes = ref.watch(categoriesProvider);
    final notifier = ref.read(categoriesProvider.notifier);
    final resolver = ref.watch(merchandiseHierarchyProvider);
    final allProducts = ref.watch(productsProvider).products;

    // Live product count rolled up from Level 3 Groups -> Departments -> Sectors
    final rolledUpCounts = <String, int>{};
    for (final p in allProducts) {
      final path = resolver.resolvePath(p.categoryId);
      if (path.group != null) {
        rolledUpCounts[path.group!.id] =
            (rolledUpCounts[path.group!.id] ?? 0) + 1;
      }
      if (path.department != null) {
        rolledUpCounts[path.department!.id] =
            (rolledUpCounts[path.department!.id] ?? 0) + 1;
      }
      if (path.sector != null) {
        rolledUpCounts[path.sector!.id] =
            (rolledUpCounts[path.sector!.id] ?? 0) + 1;
      }
    }

    final visibleIds = _computeVisibleIds(allNodes);
    final selectedNode = _selectedNodeId != null
        ? allNodes
            .cast<WatadCategoryNode?>()
            .firstWhere((n) => n?.id == _selectedNodeId, orElse: () => null)
        : null;

    final flatTreeRows = <_TreeRowEntry>[];
    void collectRows(String? parentId, int depth) {
      for (final node in allNodes) {
        if (node.parentId != parentId) continue;
        if (!visibleIds.contains(node.id)) continue;
        final hasChild =
            allNodes.any((c) => c.parentId == node.id && visibleIds.contains(c.id));
        final isExpanded =
            _query.trim().isNotEmpty || _expandedIds.contains(node.id);
        flatTreeRows.add(
          _TreeRowEntry(
            node: node,
            depth: depth,
            hasChildren: hasChild,
            isExpanded: isExpanded,
          ),
        );
        if (hasChild && isExpanded) {
          collectRows(node.id, depth + 1);
        }
      }
    }

    collectRows(null, 0);

    final treePane = Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.all(spacing.sm),
            decoration: BoxDecoration(
              color: colors.panel,
              border: Border(bottom: BorderSide(color: colors.border, width: 1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  style: textTheme.bodySmall,
                  decoration: const InputDecoration(
                    hintText: 'بحث بالكود الرقمي (مثال: 366) أو اسم التصنيف...',
                    prefixIcon: Icon(Icons.search, size: 16),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _SectorPill(
                        label: 'الكل',
                        selected: _sectorFilter == null,
                        palette: colors.blue,
                        onTap: () => setState(() => _sectorFilter = null),
                      ),
                      const SizedBox(width: 4),
                      for (final sec in WatadSectorNature.values) ...[
                        _SectorPill(
                          label: sec.labelAr,
                          selected: _sectorFilter == sec,
                          palette: sec.colorKey.resolve(colors),
                          onTap: () => setState(() => _sectorFilter = sec),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _startCreateRoot,
                      icon: const Icon(Icons.add, size: 14),
                      label: const Text('قطاع رئيسي'),
                    ),
                    Tooltip(
                      message: selectedNode != null &&
                              selectedNode.level == WatadCategoryLevel.group
                          ? 'المجموعة هي المستوى الأخير الذي تُربط به الأصناف'
                          : 'إضافة مستوى فرعي تحت العقدة المحددة',
                      child: OutlinedButton.icon(
                        onPressed: selectedNode != null &&
                                selectedNode.level.childLevel != null
                            ? () => _startCreateChild(selectedNode)
                            : null,
                        icon: const Icon(
                          Icons.subdirectory_arrow_left,
                          size: 14,
                        ),
                        label: Text(
                          selectedNode?.level == WatadCategoryLevel.division
                              ? '+ قسم فرعي'
                              : (selectedNode?.level ==
                                      WatadCategoryLevel.department
                                  ? '+ مجموعة'
                                  : 'فرع / مجموعة'),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _expandedIds.addAll(allNodes.map((n) => n.id));
                        });
                      },
                      child: const Text('توسيع الكل'),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(_expandedIds.clear);
                      },
                      child: const Text('طي الكل'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: flatTreeRows.isEmpty
                ? Center(
                    child: Text(
                      'لا توجد تصنيفات مطابقة',
                      style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: flatTreeRows.length,
                    itemBuilder: (context, idx) {
                      final entry = flatTreeRows[idx];
                      final node = entry.node;
                      final isSelected = !_isCreating && node.id == _selectedNodeId;
                      final palette = node.semanticColorKey.resolve(colors);
                      final q = _query.trim().toLowerCase();
                      final isDirectHit = q.isNotEmpty &&
                          (node.code.toLowerCase().contains(q) ||
                              node.nameAr.toLowerCase().contains(q));

                      return InkWell(
                        onTap: () => _selectNode(node),
                        child: Container(
                          height: 38,
                          padding: EdgeInsetsDirectional.only(
                            start: 10.0 + entry.depth * 18.0,
                            end: 10,
                          ),
                          color: isSelected
                              ? colors.accentSubtle
                              : (isDirectHit ? palette.tintBg : Colors.transparent),
                          child: Row(
                            children: [
                              if (entry.hasChildren)
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      if (entry.isExpanded) {
                                        _expandedIds.remove(node.id);
                                      } else {
                                        _expandedIds.add(node.id);
                                      }
                                    });
                                  },
                                  child: Icon(
                                    entry.isExpanded
                                        ? Icons.keyboard_arrow_down
                                        : Icons.keyboard_arrow_left,
                                    size: 16,
                                    color: colors.textSecondary,
                                  ),
                                )
                              else
                                const SizedBox(width: 16),
                              const SizedBox(width: 4),
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: palette.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.tintBg,
                                  border: Border.all(
                                    color: palette.tintBorder,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(
                                  node.code,
                                  style: context.tabularStyle(
                                    textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      color: palette.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  node.nameAr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.textPrimary,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.panel,
                                  border: Border.all(color: colors.border),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(
                                  node.level.shortLabelAr,
                                  style: textTheme.labelSmall?.copyWith(
                                    fontSize: 9.5,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${rolledUpCounts[node.id] ?? 0}',
                                style: context.tabularStyle(
                                  textTheme.labelSmall?.copyWith(
                                    fontSize: 10,
                                    color: colors.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );

    final breadcrumb = selectedNode != null && !_isCreating
        ? notifier.breadcrumbFor(selectedNode.id)
        : (_formParentId != null
            ? notifier.breadcrumbFor(_formParentId!)
            : const <WatadCategoryNode>[]);

    final inspectorPane = Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Breadcrumb
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _isCreating ? 'تصنيف جديد:' : 'المسار:',
                  style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
                if (breadcrumb.isEmpty)
                  Text('قطاع رئيسي', style: textTheme.labelSmall)
                else
                  for (var i = 0; i < breadcrumb.length; i++) ...[
                    if (i > 0)
                      Icon(
                        Icons.chevron_left,
                        size: 14,
                        color: colors.textMuted,
                      ),
                    Text(
                      '${breadcrumb[i].code} ${breadcrumb[i].nameAr}',
                      style: context.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
              ],
            ),
            const SizedBox(height: 12),
            // Inheritance Hint Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.blue.tintBg,
                border: Border.all(color: colors.blue.tintBorder, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 15, color: colors.blue.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'أي صنف جديد داخل هذه المجموعة يرث طبيعة القطاع والهامش والضريبة تلقائياً.',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.blue.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_formError != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.rose.tintBg,
                  border: Border.all(color: colors.rose.tintBorder, width: 1),
                  borderRadius: BorderRadius.circular(spacing.borderRadius),
                ),
                child: Text(
                  _formError!,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.rose.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: WatadTextField(
                    controller: _codeCtrl,
                    label: 'الكود الرقمي (فريد)',
                    hintText: 'مثال: 366',
                    isRequired: true,
                    textStyle: context.tabularStyle(textTheme.bodySmall),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 3,
                  child: WatadLabeledField(
                    label: 'المستوى',
                    child: Container(
                      height: spacing.controlHeight + 4,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: AlignmentDirectional.centerStart,
                      decoration: BoxDecoration(
                        color: colors.panel,
                        border: Border.all(color: colors.border, width: 1),
                        borderRadius: BorderRadius.circular(spacing.borderRadius),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _formColor.resolve(colors).tintBg,
                          border: Border.all(
                            color: _formColor.resolve(colors).tintBorder,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          _formLevel.labelAr,
                          style: textTheme.labelSmall?.copyWith(
                            color: _formColor.resolve(colors).primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: WatadTextField(
                    controller: _nameArCtrl,
                    label: 'الاسم العربي',
                    hintText: 'مثال: أجهزة تكييف',
                    isRequired: true,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: WatadTextField(
                    controller: _nameEnCtrl,
                    label: 'الاسم الإنجليزي',
                    hintText: 'Air Conditioners',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            WatadDropdownField<WatadSectorNature>(
              label: 'طبيعة القطاع',
              value: _formSector,
              items: [
                for (final s in WatadSectorNature.values)
                  DropdownMenuItem(value: s, child: Text(s.labelAr)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _formSector = v);
              },
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: WatadTextField(
                    controller: _marginCtrl,
                    label: 'هامش الربح المستهدف %',
                    hintText: '18.0',
                    keyboardType: TextInputType.number,
                    textStyle: context.tabularStyle(textTheme.bodySmall),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: WatadTextField(
                    controller: _vatCtrl,
                    label: 'ضريبة القيمة المضافة %',
                    hintText: '14.0',
                    keyboardType: TextInputType.number,
                    textStyle: context.tabularStyle(textTheme.bodySmall),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            WatadLabeledField(
              label: 'اللون الدلالي',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in MasterSemanticColor.values)
                    InkWell(
                      onTap: () => setState(() => _formColor = c),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: c.resolve(colors).primary,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: _formColor == c
                                ? colors.textPrimary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: _formColor == c
                            ? Icon(Icons.check, size: 16, color: colors.onAccent)
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            WatadToggleRow(
              label: 'التصنيف نشط',
              value: _formActive,
              useSwitch: true,
              onChanged: (v) => setState(() => _formActive = v),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              children: [
                if (!_isCreating && _selectedNodeId != null)
                  OutlinedButton.icon(
                    onPressed: _deleteSelected,
                    icon: Icon(
                      Icons.delete_outline,
                      size: 16,
                      color: colors.rose.primary,
                    ),
                    label: Text(
                      'حذف التصنيف',
                      style: TextStyle(color: colors.rose.primary),
                    ),
                  )
                else
                  const SizedBox.shrink(),
                FilledButton.icon(
                  onPressed: _saveForm,
                  icon: const Icon(Icons.save_outlined, size: 16),
                  label: Text(_isCreating ? 'إضافة التصنيف' : 'حفظ التعديلات'),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('شجرة التصنيفات والمجموعات', style: textTheme.titleLarge),
          SizedBox(height: spacing.md),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 820;
                if (!isWide) {
                  return SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        RepaintBoundary(
                          child: SizedBox(height: 300, child: treePane),
                        ),
                        SizedBox(height: spacing.md),
                        RepaintBoundary(child: inspectorPane),
                      ],
                    ),
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 45,
                      child: RepaintBoundary(child: treePane),
                    ),
                    SizedBox(width: spacing.md),
                    Expanded(
                      flex: 55,
                      child: RepaintBoundary(child: inspectorPane),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TreeRowEntry {
  const _TreeRowEntry({
    required this.node,
    required this.depth,
    required this.hasChildren,
    required this.isExpanded,
  });

  final WatadCategoryNode node;
  final int depth;
  final bool hasChildren;
  final bool isExpanded;
}

class _SectorPill extends StatelessWidget {
  const _SectorPill({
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                fontSize: 10,
                color: selected ? palette.primary : colors.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
        ),
      ),
    );
  }
}
