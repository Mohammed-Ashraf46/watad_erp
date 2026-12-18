import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/providers/categories_provider.dart';
import '../../master_data/providers/units_provider.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../models/product_models.dart';
import '../providers/products_provider.dart';
import 'product_editor_draft.dart';
import 'quick_add_panel.dart';
import 'tabs/tab_basics.dart';
import 'tabs/tab_pos_controls.dart';
import 'tabs/tab_pricing_costs.dart';
import 'tabs/tab_stock_suppliers.dart';
import 'tabs/tab_units_barcodes.dart';
import 'widgets/product_summary_card.dart';

/// Full-page 5-Tab Product Editor mounted inside a `product_editor` workspace tab.
class ProductEditorScreen extends ConsumerStatefulWidget {
  const ProductEditorScreen({
    super.key,
    required this.tabId,
    this.productId,
    this.isDuplicateDraft = false,
  });

  final String tabId;
  final String? productId;
  final bool isDuplicateDraft;

  @override
  ConsumerState<ProductEditorScreen> createState() =>
      _ProductEditorScreenState();
}

class _ProductEditorScreenState extends ConsumerState<ProductEditorScreen> {
  late ProductEditorController _controller;

  @override
  void initState() {
    super.initState();
    _initController(
      productId: widget.productId,
      isDuplicate: widget.isDuplicateDraft,
    );
  }

  void _initController({
    String? productId,
    bool isDuplicate = false,
  }) {
    final productsState = ref.read(productsProvider);
    final productsNotifier = ref.read(productsProvider.notifier);
    final warehouses = ref.read(warehousesProvider);
    final categories = ref.read(categoriesProvider);
    final units = ref.read(unitsProvider);

    final existing = productId != null
        ? productsState.products
            .cast<WatadProduct?>()
            .firstWhere((p) => p?.id == productId, orElse: () => null)
        : null;

    _controller = ProductEditorController(
      productsNotifier: productsNotifier,
      warehouses: warehouses,
      categories: categories,
      units: units,
      existingProduct: existing,
      isDuplicate: isDuplicate,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _saveProduct() {
    final ok = _controller.save();
    if (ok) {
      final saved = _controller.draft;
      ref.read(workspaceProvider.notifier).updateTabInfo(
            widget.tabId,
            title: 'تعديل: ${saved.nameAr}',
            entityId: saved.id,
            isDuplicateDraft: false,
          );
    }
  }

  void _saveAndNew() {
    final ok = _controller.save();
    if (!ok) return;
    _controller.dispose();
    setState(() {
      _initController();
    });
    ref.read(workspaceProvider.notifier).updateTabInfo(
          widget.tabId,
          title: 'صنف جديد',
          entityId: null,
          isDuplicateDraft: false,
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final categories = ref.watch(categoriesProvider);
    final workspace = ref.read(workspaceProvider.notifier);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final draft = _controller.draft;
        final tabErrors = _controller.validate();

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.keyS, control: true):
                _saveProduct,
            const SingleActivator(
              LogicalKeyboardKey.keyS,
              control: true,
              shift: true,
            ): _saveAndNew,
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Sticky Action Bar (52px)
              Container(
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(
                    bottom: BorderSide(color: colors.border, width: 1),
                  ),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Right (RTL): Title, Code badge, Dirty indicator, Mode toggle
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          draft.nameAr.trim().isEmpty
                              ? 'صنف جديد'
                              : draft.nameAr,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.blue.tintBg,
                            border: Border.all(
                              color: colors.blue.tintBorder,
                              width: 1,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            draft.itemCode.isEmpty ? '---' : draft.itemCode,
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: colors.blue.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        if (_controller.isDirty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.amber.tintBg,
                              border: Border.all(
                                color: colors.amber.tintBorder,
                                width: 1,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: colors.amber.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'تعديلات غير محفوظة',
                                  style: textTheme.labelSmall?.copyWith(
                                    fontSize: 10,
                                    color: colors.amber.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        // Mode Segmented Toggle
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: colors.panel,
                            border: Border.all(color: colors.border, width: 1),
                            borderRadius:
                                BorderRadius.circular(spacing.borderRadius),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _ModeButton(
                                label: 'الوضع الكامل',
                                selected: !_controller.isQuickMode,
                                onTap: () => _controller.setQuickMode(false),
                              ),
                              _ModeButton(
                                label: 'إدخال سريع',
                                selected: _controller.isQuickMode,
                                onTap: () => _controller.setQuickMode(true),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    // Left (RTL): Duplicate, Save & New, Save
                    LayoutBuilder(
                      builder: (context, actionConstraints) {
                        final isCompact =
                            MediaQuery.sizeOf(context).width < 920 ||
                                actionConstraints.maxWidth < 460;
                        return Wrap(
                          spacing: isCompact ? 6 : 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (!_controller.isNewMode && draft.id.isNotEmpty)
                              WatadAuditHistoryButton(
                                module: AuditModule.products,
                                entityType: 'product',
                                entityId: draft.id,
                                entityCode: draft.itemCode,
                                entityTitle: draft.nameAr,
                              ),
                            if (!_controller.isNewMode)
                              OutlinedButton.icon(
                                onPressed: () => workspace.openProductEditorTab(
                                  productId: draft.id,
                                  isDuplicate: true,
                                  titleOverride: 'استنساخ: ${draft.nameAr}',
                                ),
                                icon: const Icon(Icons.copy_outlined, size: 15),
                                label: const Text('استنساخ'),
                              ),
                            OutlinedButton(
                              onPressed: _saveAndNew,
                              child: const Text('حفظ وإضافة جديد'),
                            ),
                            FilledButton.icon(
                              onPressed: _saveProduct,
                              icon: const Icon(Icons.save_outlined, size: 16),
                              label: const Text('حفظ الصنف (Ctrl+S)'),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              if (_controller.statusMessage != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _controller.hasErrors && _controller.isDirty
                        ? colors.rose.tintBg
                        : colors.emerald.tintBg,
                    border: Border(
                      bottom: BorderSide(color: colors.border, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _controller.hasErrors && _controller.isDirty
                            ? Icons.error_outline
                            : Icons.check_circle_outline,
                        size: 15,
                        color: _controller.hasErrors && _controller.isDirty
                            ? colors.rose.primary
                            : colors.emerald.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _controller.statusMessage!,
                          style: textTheme.labelSmall?.copyWith(
                            color: _controller.hasErrors && _controller.isDirty
                                ? colors.rose.primary
                                : colors.emerald.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _controller.clearStatusMessage,
                        constraints: const BoxConstraints.tightFor(
                          width: 24,
                          height: 24,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.close, size: 14),
                      ),
                    ],
                  ),
                ),
              // Body: 72% Main Form Area + 28% Sticky Summary Card on >= 1080px
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 1080;

                    final mainFormArea = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_controller.isQuickMode)
                          Container(
                            height: 40,
                            decoration: BoxDecoration(
                              color: colors.panel,
                              border: Border(
                                bottom: BorderSide(
                                  color: colors.border,
                                  width: 1,
                                ),
                              ),
                            ),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Row(
                                children: [
                                  for (final tab in ProductEditorTab.values)
                                    _InternalTabButton(
                                      tab: tab,
                                      selected: _controller.activeTab == tab,
                                      hasError:
                                          (tabErrors[tab]?.isNotEmpty ?? false),
                                      onTap: () => _controller.setActiveTab(tab),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        Expanded(
                          child: _controller.isQuickMode
                              ? QuickAddPanel(controller: _controller)
                              : switch (_controller.activeTab) {
                                  ProductEditorTab.basics =>
                                    TabBasics(controller: _controller),
                                  ProductEditorTab.unitsBarcodes =>
                                    TabUnitsBarcodes(controller: _controller),
                                  ProductEditorTab.pricingCosts =>
                                    TabPricingCosts(controller: _controller),
                                  ProductEditorTab.stockSuppliers =>
                                    TabStockSuppliers(controller: _controller),
                                  ProductEditorTab.posControls =>
                                    TabPosControls(controller: _controller),
                                },
                        ),
                      ],
                    );

                    if (!isWide) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                            child: ProductSummaryCard(
                              controller: _controller,
                              categories: categories,
                              compact: true,
                            ),
                          ),
                          Expanded(child: mainFormArea),
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 72, child: mainFormArea),
                        Container(width: 1, color: colors.border),
                        Expanded(
                          flex: 28,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: ProductSummaryCard(
                              controller: _controller,
                              categories: categories,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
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
    final spacing = context.watadSpacing;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(spacing.borderRadius - 1),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? colors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(spacing.borderRadius - 1),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected ? colors.onAccent : colors.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
        ),
      ),
    );
  }
}

class _InternalTabButton extends StatelessWidget {
  const _InternalTabButton({
    required this.tab,
    required this.selected,
    required this.hasError,
    required this.onTap,
  });

  final ProductEditorTab tab;
  final bool selected;
  final bool hasError;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;

    return InkWell(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? colors.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tab.labelAr,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? colors.textPrimary : colors.textSecondary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
            if (hasError) ...[
              const SizedBox(width: 6),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: colors.rose.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
