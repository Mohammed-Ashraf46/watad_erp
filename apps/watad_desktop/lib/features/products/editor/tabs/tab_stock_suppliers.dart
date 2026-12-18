import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../master_data/models/master_data_models.dart';
import '../../../master_data/providers/warehouses_provider.dart';
import '../../../partners/providers/partners_provider.dart';
import '../../models/product_models.dart';
import '../product_editor_draft.dart';

/// Tab 4: المخزون والتنبيهات والموردين
class TabStockSuppliers extends ConsumerStatefulWidget {
  const TabStockSuppliers({
    super.key,
    required this.controller,
  });

  final ProductEditorController controller;

  @override
  ConsumerState<TabStockSuppliers> createState() => _TabStockSuppliersState();
}

class _TabStockSuppliersState extends ConsumerState<TabStockSuppliers> {
  late final TextEditingController _expiryDaysCtrl;
  late final TextEditingController _stagnantDaysCtrl;
  final TextEditingController _supNameCtrl = TextEditingController();
  final TextEditingController _supCodeCtrl = TextEditingController();
  final TextEditingController _supCostCtrl = TextEditingController();
  bool _supPrimary = false;

  @override
  void initState() {
    super.initState();
    final d = widget.controller.draft;
    _expiryDaysCtrl = TextEditingController(text: '${d.expiryAlertDays}');
    _stagnantDaysCtrl = TextEditingController(text: '${d.stagnantAlertDays}');
  }

  @override
  void dispose() {
    _expiryDaysCtrl.dispose();
    _stagnantDaysCtrl.dispose();
    _supNameCtrl.dispose();
    _supCodeCtrl.dispose();
    _supCostCtrl.dispose();
    super.dispose();
  }

  void _addSupplier() {
    final name = _supNameCtrl.text.trim();
    if (name.isEmpty) return;
    widget.controller.addSupplier(
      ProductSupplierLink(
        supplierName: name,
        supplierItemCode: _supCodeCtrl.text.trim(),
        lastCostFromSupplier: double.tryParse(_supCostCtrl.text.trim()) ?? 0,
        isPrimary: _supPrimary,
      ),
    );
    _supNameCtrl.clear();
    _supCodeCtrl.clear();
    _supCostCtrl.clear();
    setState(() => _supPrimary = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final warehouses =
        ref.watch(warehousesProvider).where((w) => w.isActive).toList();
    ref.watch(partnersProvider);
    final partnerSuppliers =
        ref.read(partnersProvider.notifier).activeSupplierNames;
    final draft = widget.controller.draft;
    final stockMap = {
      for (final ws in draft.warehouseStocks) ws.warehouseId: ws,
    };

    String? thresholdWarning;
    for (final ws in draft.warehouseStocks) {
      if (ws.minStock > 0 && ws.criticalStock > ws.minStock) {
        thresholdWarning = 'تنبيه: حد الخطر الحرج يتجاوز حد النقص في أحد المخازن.';
        break;
      }
      if (ws.maxStock > 0 && ws.minStock > ws.maxStock) {
        thresholdWarning = 'تنبيه: حد النقص يتجاوز الحد الأقصى في أحد المخازن.';
        break;
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'حدود المخزون والأرصدة بالمخازن'),
          const SizedBox(height: 12),
          if (thresholdWarning != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.rose.tintBg,
                border: Border.all(color: colors.rose.tintBorder, width: 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                thresholdWarning,
                style: textTheme.labelSmall?.copyWith(
                  color: colors.rose.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border, width: 1),
              borderRadius: BorderRadius.circular(spacing.borderRadius),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth < 760 ? 760.0 : constraints.maxWidth;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: w,
                    child: Column(
                      children: [
                        Container(
                          height: 36,
                          color: colors.tableHeader,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text('المخزن', style: textTheme.labelSmall),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text('الرصيد', style: textTheme.labelSmall),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text('حد النقص', style: textTheme.labelSmall),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text('حد الخطر', style: textTheme.labelSmall),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text('الحد الأقصى', style: textTheme.labelSmall),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text('إعادة الطلب', style: textTheme.labelSmall),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text('موقع الرف/الممر', style: textTheme.labelSmall),
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 1, thickness: 1, color: colors.border),
                        for (var i = 0; i < warehouses.length; i++) ...[
                          _WarehouseThresholdRow(
                            warehouse: warehouses[i],
                            stock: stockMap[warehouses[i].id] ??
                                ProductWarehouseStock(
                                  warehouseId: warehouses[i].id,
                                  currentQty: 0,
                                ),
                            isNewMode: widget.controller.isNewMode,
                            onChanged: widget.controller.upsertWarehouseStock,
                          ),
                          if (i < warehouses.length - 1)
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: colors.border,
                            ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 22),
          const WatadFormSection(title: 'تنبيهات الصلاحية والركود'),
          const SizedBox(height: 16),
          WatadToggleRow(
            label: 'تتبع تاريخ الصلاحية',
            subtitle: 'تفعيل التنبيه قبل انتهاء صلاحية التشغيلات',
            value: draft.trackExpiry,
            useSwitch: true,
            onChanged: widget.controller.setTrackExpiry,
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: WatadTextField(
                  controller: _expiryDaysCtrl,
                  label: 'التنبيه قبل الانتهاء بـ (أيام)',
                  readOnly: !draft.trackExpiry,
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (v) => widget.controller
                      .setExpiryAlertDays(int.tryParse(v.trim()) ?? 0),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: WatadTextField(
                  controller: _stagnantDaysCtrl,
                  label: 'تنبيه الصنف الراكد (أيام بدون بيع)',
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (v) => widget.controller
                      .setStagnantAlertDays(int.tryParse(v.trim()) ?? 30),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const WatadFormSection(title: 'الموردون المرتبطون'),
          if (partnerSuppliers.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'موردون مسجلون:',
                  style: textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
                for (final s in partnerSuppliers)
                  ActionChip(
                    label: Text(s, style: textTheme.labelSmall),
                    backgroundColor: colors.panel,
                    side: BorderSide(color: colors.border),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _supNameCtrl.text = s),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 210,
                child: WatadTextField(
                  controller: _supNameCtrl,
                  label: 'اسم المورد',
                  hintText: 'شركة التوريدات...',
                ),
              ),
              SizedBox(
                width: 140,
                child: WatadTextField(
                  controller: _supCodeCtrl,
                  label: 'كود الصنف لديه',
                  hintText: 'SUP-01',
                ),
              ),
              SizedBox(
                width: 120,
                child: WatadTextField(
                  controller: _supCostCtrl,
                  label: 'آخر تكلفة',
                  hintText: '0.00',
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                ),
              ),
              SizedBox(
                width: 145,
                child: WatadToggleRow(
                  label: 'مورد أساسي',
                  value: _supPrimary,
                  onChanged: (v) => setState(() => _supPrimary = v),
                ),
              ),
              SizedBox(
                height: spacing.controlHeight + 4,
                child: FilledButton(
                  onPressed: _addSupplier,
                  child: const Text('ربط مورد'),
                ),
              ),
            ],
          ),
          if (draft.suppliers.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < draft.suppliers.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              draft.suppliers[i].supplierName,
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            draft.suppliers[i].supplierItemCode,
                            style: context.tabularStyle(textTheme.labelSmall),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${draft.suppliers[i].lastCostFromSupplier.toStringAsFixed(2)} ج.م',
                            style: context.tabularStyle(textTheme.bodySmall),
                          ),
                          if (draft.suppliers[i].isPrimary) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.emerald.tintBg,
                                border: Border.all(
                                  color: colors.emerald.tintBorder,
                                  width: 1,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'أساسي',
                                style: textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: colors.emerald.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                          IconButton(
                            onPressed: () => widget.controller.removeSupplier(i),
                            icon: Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: colors.rose.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i < draft.suppliers.length - 1)
                      Divider(height: 1, thickness: 1, color: colors.border),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WarehouseThresholdRow extends StatefulWidget {
  const _WarehouseThresholdRow({
    required this.warehouse,
    required this.stock,
    required this.isNewMode,
    required this.onChanged,
  });

  final WatadWarehouse warehouse;
  final ProductWarehouseStock stock;
  final bool isNewMode;
  final ValueChanged<ProductWarehouseStock> onChanged;

  @override
  State<_WarehouseThresholdRow> createState() => _WarehouseThresholdRowState();
}

class _WarehouseThresholdRowState extends State<_WarehouseThresholdRow> {
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _minCtrl;
  late final TextEditingController _critCtrl;
  late final TextEditingController _maxCtrl;
  late final TextEditingController _reorderCtrl;
  late final TextEditingController _shelfCtrl;

  @override
  void initState() {
    super.initState();
    final s = widget.stock;
    _qtyCtrl = TextEditingController(text: _fmtNum(s.currentQty));
    _minCtrl = TextEditingController(text: _fmtNum(s.minStock));
    _critCtrl = TextEditingController(text: _fmtNum(s.criticalStock));
    _maxCtrl = TextEditingController(text: _fmtNum(s.maxStock));
    _reorderCtrl = TextEditingController(text: _fmtNum(s.reorderQty));
    _shelfCtrl = TextEditingController(text: s.shelfLocation ?? '');
  }

  String _fmtNum(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _minCtrl.dispose();
    _critCtrl.dispose();
    _maxCtrl.dispose();
    _reorderCtrl.dispose();
    _shelfCtrl.dispose();
    super.dispose();
  }

  void _emit({String? zoneOverride}) {
    widget.onChanged(
      ProductWarehouseStock(
        warehouseId: widget.warehouse.id,
        currentQty: double.tryParse(_qtyCtrl.text.trim()) ?? 0,
        minStock: double.tryParse(_minCtrl.text.trim()) ?? 0,
        criticalStock: double.tryParse(_critCtrl.text.trim()) ?? 0,
        maxStock: double.tryParse(_maxCtrl.text.trim()) ?? 0,
        reorderQty: double.tryParse(_reorderCtrl.text.trim()) ?? 0,
        shelfLocation: zoneOverride ??
            (_shelfCtrl.text.trim().isEmpty ? null : _shelfCtrl.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final zones = widget.warehouse.zones;
    final currentZone = zones.contains(widget.stock.shelfLocation)
        ? widget.stock.shelfLocation
        : (zones.isNotEmpty ? zones.first : null);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.warehouse.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  widget.warehouse.type.labelAr,
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: widget.warehouse.type.colorKey.resolve(colors).primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: WatadTextField(
              controller: _qtyCtrl,
              readOnly: !widget.isNewMode,
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodySmall),
              onChanged: (_) => _emit(),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: WatadTextField(
              controller: _minCtrl,
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodySmall),
              onChanged: (_) => _emit(),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: WatadTextField(
              controller: _critCtrl,
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodySmall),
              onChanged: (_) => _emit(),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: WatadTextField(
              controller: _maxCtrl,
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodySmall),
              onChanged: (_) => _emit(),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: WatadTextField(
              controller: _reorderCtrl,
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodySmall),
              onChanged: (_) => _emit(),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 3,
            child: zones.isNotEmpty
                ? Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border.all(color: colors.border, width: 1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: currentZone,
                        isExpanded: true,
                        dropdownColor: colors.panel,
                        elevation: 0,
                        style: textTheme.labelSmall,
                        items: [
                          for (final z in zones)
                            DropdownMenuItem(value: z, child: Text(z)),
                        ],
                        onChanged: (v) {
                          if (v != null) _emit(zoneOverride: v);
                        },
                      ),
                    ),
                  )
                : WatadTextField(
                    controller: _shelfCtrl,
                    hintText: 'ممر / رف',
                    onChanged: (_) => _emit(),
                  ),
          ),
        ],
      ),
    );
  }
}
