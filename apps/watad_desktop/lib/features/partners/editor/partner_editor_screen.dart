import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../models/partner_models.dart';
import '../providers/partner_groups_provider.dart';
import '../providers/partners_provider.dart';
import 'partner_editor_draft.dart';
import 'quick_add_panel.dart';
import 'tabs/tab_customer_terms.dart';
import 'tabs/tab_partner_finance.dart';
import 'tabs/tab_partner_identity.dart';
import 'tabs/tab_partner_performance.dart';
import 'tabs/tab_supplier_terms.dart';
import 'widgets/partner_summary_card.dart';

/// Full-page Unified Business Partner Editor (`supplier`, `customer`, or `both`)
/// mounted inside a `partner_editor` workspace tab.
class PartnerEditorScreen extends ConsumerStatefulWidget {
  const PartnerEditorScreen({
    super.key,
    required this.tabId,
    this.partnerId,
    this.initialRole = PartnerRole.supplier,
  });

  final String tabId;
  final String? partnerId;
  final PartnerRole initialRole;

  @override
  ConsumerState<PartnerEditorScreen> createState() =>
      _PartnerEditorScreenState();
}

class _PartnerEditorScreenState extends ConsumerState<PartnerEditorScreen> {
  late PartnerEditorController _controller;

  @override
  void initState() {
    super.initState();
    _initController(
      partnerId: widget.partnerId,
      initialRole: widget.initialRole,
    );
  }

  void _initController({
    String? partnerId,
    required PartnerRole initialRole,
  }) {
    final partnersNotifier = ref.read(partnersProvider.notifier);
    final groups = ref.read(partnerGroupsProvider);
    final existing = partnersNotifier.byId(partnerId);

    _controller = PartnerEditorController(
      partnersNotifier: partnersNotifier,
      groups: groups,
      existingPartner: existing,
      initialRole: existing?.role ?? initialRole,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _savePartner() {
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
    final currentRole = _controller.draft.role;
    final ok = _controller.save();
    if (!ok) return;
    _controller.dispose();
    setState(() {
      _initController(initialRole: currentRole);
    });
    final newTitle = switch (currentRole) {
      PartnerRole.supplier => 'مورد جديد',
      PartnerRole.customer => 'عميل جديد',
      PartnerRole.both => 'شريك جديد',
    };
    ref.read(workspaceProvider.notifier).updateTabInfo(
          widget.tabId,
          title: newTitle,
          entityId: null,
          isDuplicateDraft: false,
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final d = _controller.draft;
        final tabErrors = _controller.validate();
        final visibleTabs = _controller.visibleTabs;

        final rolePalette = switch (d.role) {
          PartnerRole.supplier => colors.indigo,
          PartnerRole.customer => colors.blue,
          PartnerRole.both => colors.teal,
        };

        final emptyTitle = switch (d.role) {
          PartnerRole.supplier => 'مورد جديد',
          PartnerRole.customer => 'عميل جديد',
          PartnerRole.both => 'شريك جديد',
        };

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.keyS, control: true):
                _savePartner,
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
                    // Start (RTL): Title, Code, Role Pill, Dirty Dot, Mode Switcher
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          d.nameAr.trim().isEmpty ? emptyTitle : d.nameAr,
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
                            d.code.isEmpty ? '---' : d.code,
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: colors.blue.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: rolePalette.tintBg,
                            border: Border.all(
                              color: rolePalette.tintBorder,
                              width: 1,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            d.role.labelAr,
                            style: textTheme.labelSmall?.copyWith(
                              color: rolePalette.primary,
                              fontWeight: FontWeight.w700,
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

                    // End (RTL): Audit + Save & New + Save
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (d.id.isNotEmpty)
                          WatadAuditHistoryButton(
                            module: AuditModule.partners,
                            entityType: 'partner',
                            entityId: d.id,
                            entityCode: d.code,
                            entityTitle: d.nameAr,
                          ),
                        OutlinedButton(
                          onPressed: _saveAndNew,
                          child: const Text('حفظ وإضافة جديد (Ctrl+Shift+S)'),
                        ),
                        FilledButton.icon(
                          onPressed: _savePartner,
                          icon: const Icon(Icons.save_outlined, size: 16),
                          label: const Text('حفظ البيانات (Ctrl+S)'),
                        ),
                      ],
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
                    color: _controller.statusIsError
                        ? colors.rose.tintBg
                        : colors.emerald.tintBg,
                    border: Border(
                      bottom: BorderSide(
                        color: _controller.statusIsError
                            ? colors.rose.tintBorder
                            : colors.emerald.tintBorder,
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _controller.statusIsError
                            ? Icons.error_outline
                            : Icons.check_circle_outline,
                        size: 16,
                        color: _controller.statusIsError
                            ? colors.rose.primary
                            : colors.emerald.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _controller.statusMessage!,
                          style: textTheme.bodySmall?.copyWith(
                            color: _controller.statusIsError
                                ? colors.rose.primary
                                : colors.emerald.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Responsive Split Body
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 1080;

                    final mainArea = Column(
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Row(
                                children: [
                                  for (final tab in visibleTabs) ...[
                                    _InternalTabButton(
                                      label: tab.labelAr,
                                      selected: _controller.activeTab == tab,
                                      hasError: tabErrors.containsKey(tab),
                                      onTap: () =>
                                          _controller.setActiveTab(tab),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        Expanded(
                          child: Container(
                            color: colors.canvas,
                            child: _controller.isQuickMode
                                ? PartnerQuickAddPanel(controller: _controller)
                                : _buildTabContent(_controller.activeTab),
                          ),
                        ),
                      ],
                    );

                    if (isWide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 72, child: mainArea),
                          Container(width: 1, color: colors.border),
                          Expanded(
                            flex: 28,
                            child: PartnerSummaryCard(controller: _controller),
                          ),
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PartnerCompactSummaryStrip(controller: _controller),
                        Expanded(child: mainArea),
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

  Widget _buildTabContent(PartnerEditorTab tab) {
    return switch (tab) {
      PartnerEditorTab.identity => TabPartnerIdentity(controller: _controller),
      PartnerEditorTab.supplierTerms =>
        TabSupplierTerms(controller: _controller),
      PartnerEditorTab.customerTerms =>
        TabCustomerTerms(controller: _controller),
      PartnerEditorTab.finance => TabPartnerFinance(controller: _controller),
      PartnerEditorTab.performance =>
        TabPartnerPerformance(controller: _controller),
    };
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? colors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? colors.blue.primary : colors.textSecondary,
              ),
        ),
      ),
    );
  }
}

class _InternalTabButton extends StatelessWidget {
  const _InternalTabButton({
    required this.label,
    required this.selected,
    required this.hasError,
    required this.onTap,
  });

  final String label;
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
              color: selected ? colors.blue.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? colors.blue.primary : colors.textSecondary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
            if (hasError) ...[
              const SizedBox(width: 6),
              Container(
                width: 6,
                height: 6,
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
