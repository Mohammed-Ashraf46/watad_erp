import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../master_data/models/master_data_models.dart';
import '../../../master_data/providers/units_provider.dart';
import '../../models/product_models.dart';
import '../../providers/products_provider.dart';
import '../product_editor_draft.dart';

/// Tab 2: الوحدات والباركود والنكهات (plus contextual PLU / Bundle sections)
class TabUnitsBarcodes extends ConsumerWidget {
  const TabUnitsBarcodes({
    super.key,
    required this.controller,
  });

  final ProductEditorController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final units = ref.watch(unitsProvider);
    final draft = controller.draft;
    final base = draft.baseUnit;

    final defaultPurchId = draft.units
        .firstWhere((u) => u.isDefaultPurchase, orElse: () => base)
        .id;
    final defaultSaleId = draft.units
        .firstWhere((u) => u.isDefaultSale, orElse: () => base)
        .id;

    String unitNameOf(String unitId) {
      return units
          .firstWhere((u) => u.id == unitId, orElse: () => units.first)
          .nameAr;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'إعدادات الوحدات والافتراضيات'),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: WatadDropdownField<String>(
                  label: 'الوحدة الصغرى (الأساسية)',
                  value: units.any((u) => u.id == base.unitId)
                      ? base.unitId
                      : units.first.id,
                  items: [
                    for (final u in units)
                      DropdownMenuItem(value: u.id, child: Text(u.nameAr)),
                  ],
                  onChanged: (id) {
                    if (id != null) controller.setBaseUnitId(id);
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: WatadDropdownField<String>(
                  label: 'الوحدة الافتراضية للشراء',
                  value: defaultPurchId,
                  items: [
                    for (final u in draft.units)
                      DropdownMenuItem(
                        value: u.id,
                        child: Text(unitNameOf(u.unitId)),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) controller.setDefaultPurchaseUnit(id);
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: WatadDropdownField<String>(
                  label: 'الوحدة الافتراضية للبيع',
                  value: defaultSaleId,
                  items: [
                    for (final u in draft.units)
                      DropdownMenuItem(
                        value: u.id,
                        child: Text(unitNameOf(u.unitId)),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) controller.setDefaultSaleUnit(id);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => controller.addLargerUnit(units),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('إضافة وحدة أكبر (دستة / كرتونة)'),
            ),
          ),
          const SizedBox(height: 16),
          for (final u in draft.units) ...[
            _UnitBarcodeCard(
              controller: controller,
              unitConfig: u,
              availableUnits: units,
              baseUnitName: unitNameOf(base.unitId),
            ),
            const SizedBox(height: 14),
          ],
          if (draft.type == WatadProductType.weighted) ...[
            const SizedBox(height: 8),
            const WatadFormSection(title: 'إعدادات الميزان (PLU)'),
            const SizedBox(height: 16),
            _PluSettingsSection(controller: controller),
          ],
          if (draft.type == WatadProductType.bundle) ...[
            const SizedBox(height: 8),
            const WatadFormSection(title: 'مكونات الصنف المجمع (الكومبو)'),
            const SizedBox(height: 16),
            _BundleComponentsSection(
              controller: controller,
              colors: colors,
              spacing: spacing,
            ),
          ],
        ],
      ),
    );
  }
}

class _UnitBarcodeCard extends StatefulWidget {
  const _UnitBarcodeCard({
    required this.controller,
    required this.unitConfig,
    required this.availableUnits,
    required this.baseUnitName,
  });

  final ProductEditorController controller;
  final ProductUnitConfig unitConfig;
  final List<WatadUnit> availableUnits;
  final String baseUnitName;

  @override
  State<_UnitBarcodeCard> createState() => _UnitBarcodeCardState();
}

class _UnitBarcodeCardState extends State<_UnitBarcodeCard> {
  final TextEditingController _barcodeCtrl = TextEditingController();
  final TextEditingController _flavorCtrl = TextEditingController();
  late final TextEditingController _factorCtrl;
  String? _barcodeError;

  @override
  void initState() {
    super.initState();
    _factorCtrl = TextEditingController(
      text: widget.unitConfig.conversionFactor.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    _flavorCtrl.dispose();
    _factorCtrl.dispose();
    super.dispose();
  }

  void _addBarcode() {
    final err = widget.controller.addBarcodeToUnit(
      widget.unitConfig.id,
      _barcodeCtrl.text,
      variantLabel: _flavorCtrl.text,
    );
    if (err != null) {
      setState(() => _barcodeError = err);
      return;
    }
    setState(() {
      _barcodeError = null;
      _barcodeCtrl.clear();
      _flavorCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final u = widget.unitConfig;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(
          color: u.isBaseUnit ? colors.blue.tintBorder : colors.borderStrong,
          width: 1,
        ),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Unit Header Row
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 160,
                child: WatadDropdownField<String>(
                  label: 'الوحدة',
                  value: widget.availableUnits.any((a) => a.id == u.unitId)
                      ? u.unitId
                      : widget.availableUnits.first.id,
                  items: [
                    for (final item in widget.availableUnits)
                      DropdownMenuItem(
                        value: item.id,
                        child: Text(item.nameAr),
                      ),
                  ],
                  onChanged: u.isBaseUnit
                      ? null
                      : (id) {
                          if (id != null) {
                            widget.controller.updateUnitConfig(
                              u.id,
                              u.copyWith(unitId: id),
                            );
                          }
                        },
                ),
              ),
              SizedBox(
                width: 160,
                child: WatadTextField(
                  controller: _factorCtrl,
                  label: 'معامل التحويل (${widget.baseUnitName})',
                  readOnly: u.isBaseUnit,
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (v) {
                    final parsed = double.tryParse(v.trim()) ?? 1;
                    widget.controller.updateUnitConfig(
                      u.id,
                      u.copyWith(conversionFactor: parsed),
                    );
                  },
                ),
              ),
              if (u.isBaseUnit)
                _UnitBadge('وحدة أساسية', colors.blue)
              else
                IconButton(
                  onPressed: () => widget.controller.removeUnitConfig(u.id),
                  tooltip: 'حذف الوحدة',
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: colors.rose.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, thickness: 1, color: colors.border),
          const SizedBox(height: 12),
          // Multi-Barcode & Flavor Alias Entry
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 210,
                child: WatadTextField(
                  controller: _barcodeCtrl,
                  label: 'الباركود',
                  hintText: 'امسح أو اكتب الباركود...',
                  errorText: _barcodeError,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                  onChanged: (_) {
                    if (_barcodeError != null) {
                      setState(() => _barcodeError = null);
                    }
                  },
                  onSubmitted: (_) => _addBarcode(),
                ),
              ),
              SizedBox(
                width: 210,
                child: WatadTextField(
                  controller: _flavorCtrl,
                  label: 'النكهة / الطعم / الوصف',
                  hintText: 'مثال: جبنة متبلة، شطة وليمون...',
                  onSubmitted: (_) => _addBarcode(),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: _barcodeError != null ? 20 : 0),
                child: SizedBox(
                  height: 40,
                  child: FilledButton(
                    onPressed: _addBarcode,
                    child: const Text('إضافة'),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: _barcodeError != null ? 20 : 0),
                child: SizedBox(
                  height: 40,
                  child: OutlinedButton(
                    onPressed: () {
                      _barcodeCtrl.text = widget.controller.generateEan13();
                      setState(() => _barcodeError = null);
                    },
                    child: const Text('توليد EAN-13'),
                  ),
                ),
              ),
            ],
          ),
          if (u.barcodes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in u.barcodes)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: b.isPrimary ? colors.accentSubtle : colors.panel,
                      border: Border.all(
                        color: b.isPrimary
                            ? colors.accent
                            : colors.borderStrong,
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => widget.controller
                              .setPrimaryBarcode(u.id, b.barcode),
                          child: Icon(
                            b.isPrimary ? Icons.star : Icons.star_border,
                            size: 14,
                            color: b.isPrimary
                                ? colors.accent
                                : colors.textMuted,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          b.barcode,
                          style: context.tabularStyle(
                            textTheme.labelSmall?.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (b.variantLabel != null &&
                            b.variantLabel!.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: colors.indigo.tintBg,
                              border: Border.all(
                                color: colors.indigo.tintBorder,
                                width: 1,
                              ),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              b.variantLabel!,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: colors.indigo.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () =>
                              widget.controller.removeBarcode(u.id, b.barcode),
                          child: Icon(
                            Icons.close,
                            size: 13,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PluSettingsSection extends StatefulWidget {
  const _PluSettingsSection({required this.controller});

  final ProductEditorController controller;

  @override
  State<_PluSettingsSection> createState() => _PluSettingsSectionState();
}

class _PluSettingsSectionState extends State<_PluSettingsSection> {
  late final TextEditingController _pluCtrl;

  @override
  void initState() {
    super.initState();
    _pluCtrl = TextEditingController(text: widget.controller.draft.pluCode ?? '');
  }

  @override
  void dispose() {
    _pluCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: WatadTextField(
            controller: _pluCtrl,
            label: 'كود الميزان (PLU — 5 أرقام)',
            hintText: '04120',
            keyboardType: TextInputType.number,
            textStyle: context.tabularStyle(Theme.of(context).textTheme.bodySmall),
            onChanged: widget.controller.setPluCode,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: WatadDropdownField<bool>(
            label: 'طريقة البيع على الميزان',
            value: widget.controller.draft.scaleSoldByWeight,
            items: const [
              DropdownMenuItem(value: true, child: Text('يباع بالوزن (كجم)')),
              DropdownMenuItem(value: false, child: Text('يباع بالسعر')),
            ],
            onChanged: (v) {
              if (v != null) widget.controller.setScaleSoldByWeight(v);
            },
          ),
        ),
      ],
    );
  }
}

class _BundleComponentsSection extends ConsumerStatefulWidget {
  const _BundleComponentsSection({
    required this.controller,
    required this.colors,
    required this.spacing,
  });

  final ProductEditorController controller;
  final WatadColors colors;
  final WatadSpacing spacing;

  @override
  ConsumerState<_BundleComponentsSection> createState() =>
      _BundleComponentsSectionState();
}

class _BundleComponentsSectionState
    extends ConsumerState<_BundleComponentsSection> {
  String? _selectedProdId;
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = ref
        .watch(productsProvider)
        .products
        .where((p) => p.id != widget.controller.draft.id)
        .toList(growable: false);
    final prodMap = {for (final p in products) p.id: p};
    final components = widget.controller.draft.bundleComponents;

    final selectedId = _selectedProdId ??
        (products.isNotEmpty ? products.first.id : null);

    double totalComponentCost = 0;
    for (final c in components) {
      final comp = prodMap[c.componentProductId];
      if (comp != null) {
        totalComponentCost += comp.averageCost * c.qtyInBaseUnit;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (products.isNotEmpty && selectedId != null)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 260,
                child: WatadDropdownField<String>(
                  label: 'اختر صنفاً للإضافة',
                  value: selectedId,
                  items: [
                    for (final p in products)
                      DropdownMenuItem(
                        value: p.id,
                        child: Text('${p.itemCode} — ${p.nameAr}'),
                      ),
                  ],
                  onChanged: (id) => setState(() => _selectedProdId = id),
                ),
              ),
              SizedBox(
                width: 110,
                child: WatadTextField(
                  controller: _qtyCtrl,
                  label: 'الكمية',
                  keyboardType: TextInputType.number,
                ),
              ),
              SizedBox(
                height: widget.spacing.controlHeight + 4,
                child: FilledButton(
                  onPressed: () {
                    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 1;
                    widget.controller.addBundleComponent(selectedId, qty);
                  },
                  child: const Text('إضافة للمكون'),
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        if (components.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              color: widget.colors.surface,
              border: Border.all(color: widget.colors.border, width: 1),
              borderRadius: BorderRadius.circular(widget.spacing.borderRadius),
            ),
            child: Column(
              children: [
                for (final c in components)
                  ListTile(
                    dense: true,
                    title: Text(
                      prodMap[c.componentProductId]?.nameAr ??
                          c.componentProductId,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('الكمية: ${c.qtyInBaseUnit}'),
                        IconButton(
                          onPressed: () => widget.controller
                              .removeBundleComponent(c.componentProductId),
                          icon: Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: widget.colors.rose.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    'إجمالي تكلفة المكونات: ${totalComponentCost.toStringAsFixed(2)} ج.م',
                    style: context.tabularStyle(
                      Theme.of(context).textTheme.labelMedium,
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

class _UnitBadge extends StatelessWidget {
  const _UnitBadge(this.label, this.palette);

  final String label;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: palette.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
