import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../features/dashboard/models/dashboard_models.dart';
import '../../features/dashboard/state/dashboard_controller.dart';
import '../../features/dashboard/widgets/dashboard_action_bar.dart';
import '../../features/dashboard/widgets/dashboard_charts_row.dart';
import '../../features/dashboard/widgets/dashboard_customize_dialog.dart';
import '../../features/dashboard/widgets/dashboard_kpi_strip.dart';
import '../../features/dashboard/widgets/dashboard_operations_row.dart';
import '../../features/dashboard/widgets/dashboard_performance_row.dart';
import '../../features/dashboard/widgets/quick_peek_drawer.dart';
import '../../features/pos/providers/pos_provider.dart';
import '../../features/products/models/product_models.dart';
import '../../features/purchasing/presentation/widgets/watad_floating_toast.dart';
import '../workspace/watad_module.dart';
import '../workspace/workspace_notifier.dart';

/// Comprehensive Operations Dashboard wired to live POS, Purchasing,
/// Inventory & Audit Trail state with responsive layout (`>= 420px`).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spacing = context.watadSpacing;
    final state = ref.watch(dashboardControllerProvider);
    final snapshot = ref.watch(liveDashboardSnapshotProvider);
    final activeShift = ref.watch(activeShiftProvider);
    final controller = ref.read(dashboardControllerProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 960;
            final sections = _buildOrderedSections(
              context: context,
              state: state,
              snapshot: snapshot,
              controller: controller,
              workspace: workspace,
              isWide: isWide,
            );

            return SingleChildScrollView(
              padding: EdgeInsets.all(spacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DashboardActionBar(
                    selectedRange: state.range,
                    onSelectRange: controller.setRange,
                    activeShiftCode: activeShift?.code,
                    activeShiftSalesText: activeShift != null
                        ? '${WatadProduct.formatNumber(activeShift.netSalesTotal)} ج.م'
                        : null,
                    onOpenCashier: workspace.enterPosFullViewport,
                    onOpenPurchase: () =>
                        workspace.openModule(WatadModuleType.purchases),
                    onOpenNewProduct: () =>
                        workspace.openModule(WatadModuleType.products),
                    onCustomizeLayout: () {
                      showDialog<void>(
                        context: context,
                        builder: (_) => const DashboardCustomizeDialog(),
                      );
                    },
                  ),
                  SizedBox(height: spacing.md),
                  for (var i = 0; i < sections.length; i++) ...[
                    sections[i],
                    if (i < sections.length - 1) SizedBox(height: spacing.md),
                  ],
                  const SizedBox(height: 44),
                ],
              ),
            );
          },
        ),
        if (state.selectedTransaction != null)
          Positioned.fill(
            child: WatadQuickPeekDrawer(
              transaction: state.selectedTransaction!,
              onClose: controller.closeQuickPeek,
              onPrintCopy: () {
                final code = state.selectedTransaction!.code;
                controller.closeQuickPeek();
                WatadFloatingToastController.showTransient(
                  context,
                  message: 'تم إرسال نسخة الفاتورة $code إلى الطابعة',
                  tone: WatadToastTone.success,
                  duration: const Duration(seconds: 2),
                );
              },
              onOpenInTab: () {
                final type = state.selectedTransaction!.type;
                controller.closeQuickPeek();
                workspace.openModule(
                  type == TransactionType.purchase
                      ? WatadModuleType.purchases
                      : WatadModuleType.accounting,
                  forceNewInstance: true,
                );
              },
            ),
          ),
      ],
    );
  }

  List<Widget> _buildOrderedSections({
    required BuildContext context,
    required DashboardState state,
    required DashboardSnapshot snapshot,
    required DashboardController controller,
    required WorkspaceNotifier workspace,
    required bool isWide,
  }) {
    final spacing = context.watadSpacing;
    final visible = state.layoutConfig.order
        .where(state.layoutConfig.isVisible)
        .toList(growable: false);

    final widgets = <Widget>[];
    var i = 0;
    while (i < visible.length) {
      final current = visible[i];
      final next = i + 1 < visible.length ? visible[i + 1] : null;

      // Pair Row 3 (liveShifts + smartAlerts -> 50% / 50%) on wide screens
      if (isWide &&
          ((current == DashboardSectionId.liveShifts &&
                  next == DashboardSectionId.smartAlerts) ||
              (current == DashboardSectionId.smartAlerts &&
                  next == DashboardSectionId.liveShifts))) {
        widgets.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildSection(
                  current,
                  state,
                  snapshot,
                  controller,
                  workspace,
                ),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: _buildSection(
                  next!,
                  state,
                  snapshot,
                  controller,
                  workspace,
                ),
              ),
            ],
          ),
        );
        i += 2;
        continue;
      }

      // Pair Row 4 (topProducts 40% + recentTransactions 60%) on wide screens
      if (isWide &&
          ((current == DashboardSectionId.topProducts &&
                  next == DashboardSectionId.recentTransactions) ||
              (current == DashboardSectionId.recentTransactions &&
                  next == DashboardSectionId.topProducts))) {
        final leftFlex = current == DashboardSectionId.topProducts ? 40 : 60;
        final rightFlex = 100 - leftFlex;
        widgets.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: leftFlex,
                child: _buildSection(
                  current,
                  state,
                  snapshot,
                  controller,
                  workspace,
                ),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                flex: rightFlex,
                child: _buildSection(
                  next!,
                  state,
                  snapshot,
                  controller,
                  workspace,
                ),
              ),
            ],
          ),
        );
        i += 2;
        continue;
      }

      widgets.add(
        _buildSection(current, state, snapshot, controller, workspace),
      );
      i += 1;
    }

    return widgets;
  }

  Widget _buildSection(
    DashboardSectionId id,
    DashboardState state,
    DashboardSnapshot snapshot,
    DashboardController controller,
    WorkspaceNotifier workspace,
  ) {
    return switch (id) {
      DashboardSectionId.kpiStrip => DashboardKpiStrip(kpis: snapshot.kpis),
      DashboardSectionId.chartsRow => DashboardChartsRow(
          snapshot: snapshot,
          chartMode: state.chartMode,
          donutMode: state.donutMode,
          onChartModeChanged: controller.setChartMode,
          onDonutModeChanged: controller.setDonutMode,
        ),
      DashboardSectionId.liveShifts => LiveShiftsCard(
          shifts: snapshot.liveShifts,
          onShiftTap: workspace.enterPosFullViewport,
        ),
      DashboardSectionId.smartAlerts => SmartAlertsCard(
          selectedTab: state.alertsTab,
          onTabChanged: controller.setAlertsTab,
          stockAlerts: snapshot.stockAlerts,
          expiryAlerts: snapshot.expiryAlerts,
          auditAlerts: snapshot.auditAlerts,
        ),
      DashboardSectionId.topProducts =>
        TopProductsCard(products: snapshot.topProducts),
      DashboardSectionId.recentTransactions => RecentTransactionsCard(
          transactions: snapshot.recentTransactions,
          selectedCode: state.selectedTransaction?.code,
          onSelectTransaction: controller.openQuickPeek,
        ),
    };
  }
}
