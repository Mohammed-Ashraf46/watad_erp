import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../models/master_data_models.dart';
import '../providers/warehouses_provider.dart';

/// Screen 1: Warehouses Management (`إدارة المخازن`) with KPI strip, filterable
/// table/cards, and slide-over `WarehouseFormPanel`.
class WarehousesScreen extends ConsumerStatefulWidget {
  const WarehousesScreen({super.key});

  @override
  ConsumerState<WarehousesScreen> createState() => _WarehousesScreenState();
}

class _WarehousesScreenState extends ConsumerState<WarehousesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  WatadWarehouseType? _typeFilter;
  WatadWarehouse? _editingWarehouse;
  bool _isFormOpen = false;
  bool _isCreating = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openCreate() {
    setState(() {
      _isCreating = true;
      _editingWarehouse = const WatadWarehouse(
        id: '',
        code: '',
        name: '',
        type: WatadWarehouseType.mainStorage,
        managerName: '',
      );
      _isFormOpen = true;
    });
  }

  void _openEdit(WatadWarehouse warehouse) {
    setState(() {
      _isCreating = false;
      _editingWarehouse = warehouse;
      _isFormOpen = true;
    });
  }

  void _closeForm() {
    setState(() {
      _isFormOpen = false;
      _editingWarehouse = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final warehouses = ref.watch(warehousesProvider);
    final notifier = ref.read(warehousesProvider.notifier);

    final filtered = warehouses.where((w) {
      if (_typeFilter != null && w.type != _typeFilter) return false;
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return w.code.toLowerCase().contains(q) ||
          w.name.toLowerCase().contains(q) ||
          w.managerName.toLowerCase().contains(q);
    }).toList(growable: false);

    final salesCount =
        warehouses.where((w) => w.type == WatadWarehouseType.salesFloor).length;
    final coldCount = warehouses
        .where((w) => w.type == WatadWarehouseType.coldStorage)
        .length;
    final totalZones =
        warehouses.fold<int>(0, (sum, w) => sum + w.zones.length);

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header + Actions
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('إدارة المخازن', style: textTheme.titleLarge),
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
                          '${filtered.length} مخزن',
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
                        width: 240,
                        height: spacing.controlHeight,
                        child: TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _query = v),
                          style: textTheme.bodySmall,
                          decoration: const InputDecoration(
                            hintText: 'بحث بالكود، الاسم، أو الأمين...',
                            prefixIcon: Icon(Icons.search, size: 16),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: spacing.controlHeight,
                        child: FilledButton.icon(
                          onPressed: _openCreate,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('إضافة مخزن'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: spacing.md),
              // Compact KPI Strip
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 780
                      ? 4
                      : (constraints.maxWidth >= 460 ? 2 : 1);
                  final gap = spacing.sm;
                  final itemW = (constraints.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      _WhKpiBox(
                        width: itemW,
                        label: 'إجمالي المخازن',
                        value: '${warehouses.length}',
                        palette: colors.blue,
                      ),
                      _WhKpiBox(
                        width: itemW,
                        label: 'صالات البيع',
                        value: '$salesCount',
                        palette: colors.emerald,
                      ),
                      _WhKpiBox(
                        width: itemW,
                        label: 'الثلاجات والمجمدات',
                        value: '$coldCount',
                        palette: colors.teal,
                      ),
                      _WhKpiBox(
                        width: itemW,
                        label: 'إجمالي المواقع / الأرفف',
                        value: '$totalZones',
                        palette: colors.indigo,
                      ),
                    ],
                  );
                },
              ),
              SizedBox(height: spacing.sm),
              // Type Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChipPill(
                      label: 'الكل',
                      isSelected: _typeFilter == null,
                      palette: colors.blue,
                      onTap: () => setState(() => _typeFilter = null),
                    ),
                    const SizedBox(width: 6),
                    for (final type in WatadWarehouseType.values) ...[
                      _FilterChipPill(
                        label: type.labelAr,
                        isSelected: _typeFilter == type,
                        palette: type.colorKey.resolve(colors),
                        onTap: () => setState(() => _typeFilter = type),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              SizedBox(height: spacing.md),
              // Table / Responsive List
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.border, width: 1),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isCompactWidth = constraints.maxWidth < 740;
                      if (filtered.isEmpty) {
                        return Center(
                          child: Text(
                            'لا توجد مخازن مطابقة للبحث',
                            style: textTheme.bodySmall
                                ?.copyWith(color: colors.textMuted),
                          ),
                        );
                      }

                      if (isCompactWidth) {
                        return ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            thickness: 1,
                            color: colors.border,
                          ),
                          itemBuilder: (context, idx) => _CompactWarehouseCard(
                            warehouse: filtered[idx],
                            onEdit: () => _openEdit(filtered[idx]),
                            onToggleActive: () =>
                                notifier.toggleActive(filtered[idx].id),
                          ),
                        );
                      }

                      return Column(
                        children: [
                          Container(
                            height: spacing.rowHeight,
                            color: colors.tableHeader,
                            padding:
                                EdgeInsets.symmetric(horizontal: spacing.md),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text('الكود', style: textTheme.labelSmall),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text('اسم المخزن', style: textTheme.labelSmall),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text('النوع', style: textTheme.labelSmall),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text('أمين المخزن', style: textTheme.labelSmall),
                                ),
                                Expanded(
                                  flex: 4,
                                  child: Text('خصائص التشغيل', style: textTheme.labelSmall),
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Text(
                                    'المواقع',
                                    textAlign: TextAlign.center,
                                    style: textTheme.labelSmall,
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'الحالة',
                                    textAlign: TextAlign.center,
                                    style: textTheme.labelSmall,
                                  ),
                                ),
                                const SizedBox(width: 72),
                              ],
                            ),
                          ),
                          Divider(height: 1, thickness: 1, color: colors.border),
                          Expanded(
                            child: ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) => Divider(
                                height: 1,
                                thickness: 1,
                                color: colors.border,
                              ),
                              itemBuilder: (context, idx) => _WarehouseTableRow(
                                warehouse: filtered[idx],
                                isAlt: idx.isOdd,
                                onEdit: () => _openEdit(filtered[idx]),
                                onToggleActive: () =>
                                    notifier.toggleActive(filtered[idx].id),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_isFormOpen && _editingWarehouse != null)
          Positioned.fill(
            child: _WarehouseFormDrawer(
              initial: _editingWarehouse!,
              isCreating: _isCreating,
              onClose: _closeForm,
              onSave: (wh) {
                final err = notifier.saveWarehouse(wh, isNew: _isCreating);
                if (err == null) _closeForm();
                return err;
              },
              onDelete: _isCreating
                  ? null
                  : () {
                      final err =
                          notifier.deleteWarehouse(_editingWarehouse!.id);
                      if (err == null) _closeForm();
                      return err;
                    },
            ),
          ),
      ],
    );
  }
}

class _WhKpiBox extends StatelessWidget {
  const _WhKpiBox({
    required this.width,
    required this.label,
    required this.value,
    required this.palette,
  });

  final double width;
  final String label;
  final String value;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return Container(
      width: width,
      padding: EdgeInsets.symmetric(
        horizontal: spacing.md,
        vertical: spacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 24,
            decoration: BoxDecoration(
              color: palette.primary,
              borderRadius: BorderRadius.circular(2),
            ),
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
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                Text(
                  value,
                  style: context.tabularStyle(
                    Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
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

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.isSelected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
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
          color: isSelected ? palette.tintBg : colors.surface,
          border: Border.all(
            color: isSelected ? palette.tintBorder : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: isSelected ? palette.primary : colors.textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
        ),
      ),
    );
  }
}

class _WarehouseTableRow extends StatelessWidget {
  const _WarehouseTableRow({
    required this.warehouse,
    required this.isAlt,
    required this.onEdit,
    required this.onToggleActive,
  });

  final WatadWarehouse warehouse;
  final bool isAlt;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final typePalette = warehouse.type.colorKey.resolve(colors);
    final statusPalette = warehouse.isActive ? colors.emerald : colors.rose;

    return Container(
      height: math.max(spacing.rowHeight, 42),
      color: isAlt ? colors.tableRowAlt : colors.surface,
      padding: EdgeInsets.symmetric(horizontal: spacing.md),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              warehouse.code,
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
              warehouse.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            flex: 3,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: typePalette.tintBg,
                  border: Border.all(color: typePalette.tintBorder, width: 1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  warehouse.type.labelAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: typePalette.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              warehouse.managerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall,
            ),
          ),
          Expanded(
            flex: 4,
            child: Wrap(
              spacing: 4,
              runSpacing: 2,
              children: [
                if (warehouse.isDefaultPos)
                  _OpBadge('افتراضي كاشير', colors.emerald),
                if (warehouse.isDefaultPurchase)
                  _OpBadge('افتراضي مشتريات', colors.blue),
                if (warehouse.allowNegativeStock)
                  _OpBadge('يسمح بالسالب', colors.amber),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              '${warehouse.zones.length}',
              textAlign: TextAlign.center,
              style: context.tabularStyle(textTheme.bodySmall),
            ),
          ),
          Expanded(
            flex: 2,
            child: Center(
              child: InkWell(
                onTap: onToggleActive,
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: statusPalette.tintBg,
                    border: Border.all(
                      color: statusPalette.tintBorder,
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    warehouse.isActive ? 'نشط' : 'موقوف',
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: statusPalette.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 72,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  onPressed: onEdit,
                  tooltip: 'تعديل المخزن',
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: colors.textSecondary,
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

class _CompactWarehouseCard extends StatelessWidget {
  const _CompactWarehouseCard({
    required this.warehouse,
    required this.onEdit,
    required this.onToggleActive,
  });

  final WatadWarehouse warehouse;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final typePalette = warehouse.type.colorKey.resolve(colors);

    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  warehouse.code,
                  style: context.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      color: colors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    warehouse.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onToggleActive,
                  icon: Icon(
                    warehouse.isActive
                        ? Icons.check_circle_outline
                        : Icons.pause_circle_outline,
                    size: 16,
                    color: warehouse.isActive
                        ? colors.emerald.primary
                        : colors.rose.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                _OpBadge(warehouse.type.labelAr, typePalette),
                if (warehouse.isDefaultPos)
                  _OpBadge('افتراضي كاشير', colors.emerald),
                if (warehouse.isDefaultPurchase)
                  _OpBadge('افتراضي مشتريات', colors.blue),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OpBadge extends StatelessWidget {
  const _OpBadge(this.label, this.palette);

  final String label;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: palette.primary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _WarehouseFormDrawer extends StatefulWidget {
  const _WarehouseFormDrawer({
    required this.initial,
    required this.isCreating,
    required this.onClose,
    required this.onSave,
    this.onDelete,
  });

  final WatadWarehouse initial;
  final bool isCreating;
  final VoidCallback onClose;
  final String? Function(WatadWarehouse) onSave;
  final String? Function()? onDelete;

  @override
  State<_WarehouseFormDrawer> createState() => _WarehouseFormDrawerState();
}

class _WarehouseFormDrawerState extends State<_WarehouseFormDrawer> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _managerCtrl;
  late final TextEditingController _notesCtrl;
  final TextEditingController _zoneInputCtrl = TextEditingController();

  late WatadWarehouseType _type;
  late bool _isDefaultPos;
  late bool _isDefaultPurchase;
  late bool _allowNegativeStock;
  late bool _isActive;
  late List<String> _zones;
  String? _error;

  @override
  void initState() {
    super.initState();
    _codeCtrl = TextEditingController(text: widget.initial.code);
    _nameCtrl = TextEditingController(text: widget.initial.name);
    _managerCtrl = TextEditingController(text: widget.initial.managerName);
    _notesCtrl = TextEditingController(text: widget.initial.notes);
    _type = widget.initial.type;
    _isDefaultPos = widget.initial.isDefaultPos;
    _isDefaultPurchase = widget.initial.isDefaultPurchase;
    _allowNegativeStock = widget.initial.allowNegativeStock;
    _isActive = widget.initial.isActive;
    _zones = List<String>.from(widget.initial.zones);
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _managerCtrl.dispose();
    _notesCtrl.dispose();
    _zoneInputCtrl.dispose();
    super.dispose();
  }

  void _addZone() {
    final text = _zoneInputCtrl.text.trim();
    if (text.isEmpty) return;
    if (!_zones.contains(text)) {
      setState(() => _zones = [..._zones, text]);
    }
    _zoneInputCtrl.clear();
  }

  void _submit() {
    final model = widget.initial.copyWith(
      code: _codeCtrl.text,
      name: _nameCtrl.text,
      managerName: _managerCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      type: _type,
      isDefaultPos: _isDefaultPos,
      isDefaultPurchase: _isDefaultPurchase,
      allowNegativeStock: _allowNegativeStock,
      isActive: _isActive,
      zones: _zones,
    );
    final err = widget.onSave(model);
    if (err != null) {
      setState(() => _error = err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(480.0, constraints.maxWidth * 0.94);
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: widget.onClose,
                child: Container(color: colors.scrim),
              ),
            ),
            PositionedDirectional(
              top: 0,
              bottom: 0,
              end: 0,
              width: width,
              child: Material(
                color: colors.panel,
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.panel,
                    border: BorderDirectional(
                      start: BorderSide(color: colors.borderStrong, width: 1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          border: Border(
                            bottom: BorderSide(color: colors.border, width: 1),
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              widget.isCreating ? 'إضافة مخزن جديد' : 'تعديل المخزن',
                              style: textTheme.titleMedium,
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: widget.onClose,
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_error != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: colors.rose.tintBg,
                                    border: Border.all(
                                      color: colors.rose.tintBorder,
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    _error!,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.rose.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              const WatadFormSection(title: 'البيانات الأساسية'),
                              const SizedBox(height: 16),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: WatadTextField(
                                      controller: _codeCtrl,
                                      label: 'الكود',
                                      hintText: 'WH-01',
                                      isRequired: true,
                                      textStyle:
                                          context.tabularStyle(textTheme.bodySmall),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    flex: 3,
                                    child: WatadTextField(
                                      controller: _nameCtrl,
                                      label: 'اسم المخزن',
                                      hintText: 'مثال: صالة العرض الرئيسية',
                                      isRequired: true,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: WatadDropdownField<WatadWarehouseType>(
                                      label: 'نوع المخزن',
                                      value: _type,
                                      isRequired: true,
                                      items: [
                                        for (final t in WatadWarehouseType.values)
                                          DropdownMenuItem(
                                            value: t,
                                            child: Text(t.labelAr),
                                          ),
                                      ],
                                      onChanged: (v) {
                                        if (v != null) setState(() => _type = v);
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: WatadTextField(
                                      controller: _managerCtrl,
                                      label: 'أمين المخزن المسؤول',
                                      hintText: 'اسم الموظف',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              const WatadFormSection(title: 'الممرات والمواقع (Zones)'),
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: WatadTextField(
                                      controller: _zoneInputCtrl,
                                      hintText: 'أضف موقع (مثال: ممر A) ثم Enter',
                                      onSubmitted: (_) => _addZone(),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    height: spacing.controlHeight + 4,
                                    child: OutlinedButton.icon(
                                      onPressed: _addZone,
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('إضافة'),
                                    ),
                                  ),
                                ],
                              ),
                              if (_zones.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final z in _zones)
                                      Chip(
                                        label: Text(z, style: textTheme.labelSmall),
                                        deleteIcon: const Icon(Icons.close, size: 14),
                                        onDeleted: () => setState(
                                          () => _zones =
                                              _zones.where((e) => e != z).toList(),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 20),
                              const WatadFormSection(title: 'إعدادات التشغيل والافتراضيات'),
                              const SizedBox(height: 14),
                              WatadToggleRow(
                                label: 'افتراضي لنقاط البيع (POS)',
                                value: _isDefaultPos,
                                useSwitch: true,
                                onChanged: (v) =>
                                    setState(() => _isDefaultPos = v),
                              ),
                              const SizedBox(height: 10),
                              WatadToggleRow(
                                label: 'افتراضي لاستلام المشتريات',
                                value: _isDefaultPurchase,
                                useSwitch: true,
                                onChanged: (v) =>
                                    setState(() => _isDefaultPurchase = v),
                              ),
                              const SizedBox(height: 10),
                              WatadToggleRow(
                                label: 'السماح بالصرف على المكشوف (سالب)',
                                value: _allowNegativeStock,
                                onChanged: (v) =>
                                    setState(() => _allowNegativeStock = v),
                              ),
                              const SizedBox(height: 10),
                              WatadToggleRow(
                                label: 'المخزن نشط',
                                value: _isActive,
                                onChanged: (v) => setState(() => _isActive = v),
                              ),
                              const SizedBox(height: 16),
                              WatadTextField(
                                controller: _notesCtrl,
                                label: 'ملاحظات',
                                hintText: 'ملاحظات تشغيلية إضافية...',
                                maxLines: 2,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          border: Border(
                            top: BorderSide(color: colors.border, width: 1),
                          ),
                        ),
                        child: Row(
                          children: [
                            if (widget.onDelete != null)
                              TextButton.icon(
                                onPressed: () {
                                  final err = widget.onDelete!();
                                  if (err != null) {
                                    setState(() => _error = err);
                                  }
                                },
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color: colors.rose.primary,
                                ),
                                label: Text(
                                  'حذف',
                                  style: TextStyle(color: colors.rose.primary),
                                ),
                              ),
                            const Spacer(),
                            OutlinedButton(
                              onPressed: widget.onClose,
                              child: const Text('إلغاء'),
                            ),
                            const SizedBox(width: 10),
                            FilledButton(
                              onPressed: _submit,
                              child: const Text('حفظ المخزن'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
