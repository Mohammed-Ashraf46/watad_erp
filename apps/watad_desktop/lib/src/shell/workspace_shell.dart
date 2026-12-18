import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../features/audit/presentation/audit_log_screen.dart';
import '../../features/auth/models/auth_models.dart';
import '../../features/auth/state/auth_controller.dart';
import '../../features/auth/widgets/session_lock_overlay.dart';
import '../../features/master_data/screens/brands_tags_screen.dart';
import '../../features/master_data/screens/categories_tree_screen.dart';
import '../../features/master_data/screens/units_screen.dart';
import '../../features/master_data/screens/warehouses_screen.dart';
import '../../features/partners/editor/partner_editor_screen.dart';
import '../../features/partners/models/partner_models.dart';
import '../../features/partners/screens/customers_screen.dart';
import '../../features/partners/screens/partner_groups_tree_screen.dart';
import '../../features/partners/screens/suppliers_screen.dart';
import '../../features/pos/models/pos_models.dart';
import '../../features/pos/presentation/pos_screen.dart';
import '../../features/inventory_ops/screens/alerts_center_screen.dart';
import '../../features/inventory_ops/screens/stocktake_editor_screen.dart';
import '../../features/inventory_ops/screens/stocktakes_screen.dart';
import '../../features/inventory_ops/screens/warehouse_transfer_editor_screen.dart';
import '../../features/inventory_ops/screens/warehouse_transfers_screen.dart';
import '../../features/inventory_ops/screens/waste_adjustment_editor_screen.dart';
import '../../features/inventory_ops/screens/waste_adjustments_screen.dart';
import '../../features/pos/presentation/pos_shifts_history_screen.dart';
import '../../features/pos/presentation/sales_history_screen.dart';
import '../../features/printing/screens/print_studio_screen.dart';
import '../../features/products/editor/product_editor_screen.dart';
import '../../features/promotions/screens/promotion_editor_screen.dart';
import '../../features/promotions/screens/promotions_screen.dart';
import '../../features/purchasing/presentation/goods_receipt_editor_screen.dart';
import '../../features/purchasing/presentation/goods_receipts_screen.dart';
import '../../features/purchasing/presentation/purchase_invoice_editor_screen.dart';
import '../../features/purchasing/presentation/purchase_invoices_screen.dart';
import '../../features/purchasing/presentation/purchase_return_editor_screen.dart';
import '../../features/reports/screens/inventory_stock_report_screen.dart';
import '../../features/reports/screens/item_movement_card_screen.dart';
import '../../features/reports/screens/purchasing_documents_report_screen.dart';
import '../../features/reports/screens/reports_hub_screen.dart';
import '../../features/reports/screens/sales_analytics_report_screen.dart';
import '../../features/reports/screens/stock_movement_velocity_report_screen.dart';
import '../../features/reports/screens/stocktake_variance_report_screen.dart';
import '../../features/reports/screens/supplier_performance_report_screen.dart';
import '../../features/reports/screens/transfers_waste_report_screen.dart';
import '../../features/purchasing/presentation/purchase_returns_screen.dart';
import '../../features/purchasing/presentation/purchase_order_editor_screen.dart';
import '../../features/purchasing/presentation/purchase_orders_screen.dart';
import '../../features/workspace/top_navigation_bar.dart';
import '../screens/dashboard_screen.dart';
import '../screens/module_placeholder_screen.dart';
import '../screens/products_screen.dart';
import '../screens/settings_screen.dart';
import '../workspace/watad_module.dart';
import '../workspace/workspace_models.dart';
import '../workspace/workspace_notifier.dart';
import 'bottom_dock.dart';
import 'command_palette.dart';
import 'mdi_window_frame.dart';
import 'top_tab_bar.dart';

/// Main desktop shell with dual top navigation (`dropdownMenu` / `ribbon`),
/// docked tabs (`IndexedStack`), internal MDI floating windows, deduplicated
/// `Ctrl+K` command palette, and POS Zen Mode (`F11`).
class WorkspaceShell extends ConsumerWidget {
  const WorkspaceShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final notifier = ref.read(workspaceProvider.notifier);
    final authNotifier = ref.read(authControllerProvider.notifier);

    final isPosFullViewport = ref.watch(posFullViewportModeProvider);
    final showBottomDock =
        ref.watch(workspaceProvider.select((s) => s.showBottomDock));
    final isCommandPaletteOpen =
        ref.watch(workspaceProvider.select((s) => s.isCommandPaletteOpen));
    final isLocked = ref.watch(
      authControllerProvider.select((a) => a.status == AuthStatus.locked),
    );

    final erpMainShell = Stack(
      children: [
        Column(
          children: [
            const RepaintBoundary(child: TopNavigationBar()),
            const RepaintBoundary(
              child: CollapsibleRibbonStrip(),
            ),
            const RepaintBoundary(child: TopTabBar()),
            Expanded(
              child: Consumer(
                builder: (context, innerRef, _) {
                  final docked = innerRef.watch(
                    workspaceProvider.select((s) => s.dockedTabs),
                  );
                  final activeDockedIndex = innerRef.watch(
                    workspaceProvider.select(
                      (s) => s.activeDockedIndex,
                    ),
                  );
                  final hasFloatingWindows = innerRef.watch(
                    workspaceProvider.select(
                      (s) => s.hasFloatingWindows,
                    ),
                  );
                  final viewportSize = innerRef.watch(
                    workspaceProvider.select(
                      (s) => s.viewportSize,
                    ),
                  );

                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final size = constraints.biggest;
                      if (size != viewportSize &&
                          size.width > 0 &&
                          size.height > 0) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          notifier.setViewportSize(size);
                        });
                      }

                      return Stack(
                        children: [
                          if (docked.isEmpty && !hasFloatingWindows)
                            _EmptyWorkspace(
                              onOpenPalette: notifier.openCommandPalette,
                            )
                          else if (docked.isNotEmpty)
                            IndexedStack(
                              index: activeDockedIndex,
                              children: [
                                for (var i = 0; i < docked.length; i++)
                                  RepaintBoundary(
                                    key: ValueKey('docked_${docked[i].id}'),
                                    child: TickerMode(
                                      enabled: i == activeDockedIndex,
                                      child: KeyedSubtree(
                                        key: notifier.keyForTab(docked[i].id),
                                        child: _buildModuleScreen(docked[i]),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          Positioned.fill(
                            child: MdiWindowLayer(
                              contentBuilder: _buildModuleScreen,
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
        if (showBottomDock)
          const Positioned.fill(
            child: RepaintBoundary(child: BottomDock()),
          ),
        const Positioned.fill(
          child: RepaintBoundary(child: TopDropdownOverlay()),
        ),
        if (isCommandPaletteOpen)
          const Positioned.fill(
            child: RepaintBoundary(
              child: CommandPaletteOverlay(),
            ),
          ),
      ],
    );

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
          if (!isPosFullViewport) notifier.toggleCommandPalette();
        },
        const SingleActivator(LogicalKeyboardKey.tab, control: true): () {
          if (!isPosFullViewport) notifier.cycleNextTab();
        },
        const SingleActivator(LogicalKeyboardKey.keyW, control: true): () {
          if (!isPosFullViewport) notifier.closeActiveTab();
        },
        const SingleActivator(LogicalKeyboardKey.keyL, control: true):
            authNotifier.lockSession,
        const SingleActivator(LogicalKeyboardKey.f11): () {
          if (isPosFullViewport) {
            notifier.exitPosFullViewport();
          } else {
            notifier.enterPosFullViewport();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: colors.canvas,
          body: SizedBox.expand(
            child: Stack(
              children: [
                Offstage(
                  offstage: isPosFullViewport,
                  child: TickerMode(
                    enabled: !isPosFullViewport,
                    child: erpMainShell,
                  ),
                ),
                if (isPosFullViewport)
                  const Positioned.fill(
                    child: RepaintBoundary(child: PosScreen()),
                  ),
                if (isLocked)
                  const Positioned.fill(
                    child: SessionLockOverlay(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModuleScreen(WorkspaceTabItem tab) {
    if (tab.screenId == 'dashboard') {
      return const DashboardScreen();
    }
    if (tab.screenId == 'warehouses') {
      return const WarehousesScreen();
    }
    if (tab.screenId == 'categories') {
      return const CategoriesTreeScreen();
    }
    if (tab.screenId == 'units') {
      return const UnitsScreen();
    }
    if (tab.screenId == 'brandsTags') {
      return const BrandsTagsScreen();
    }
    if (tab.screenId == 'suppliers') {
      return const SuppliersScreen();
    }
    if (tab.screenId == 'supplierGroups') {
      return const PartnerGroupsTreeScreen(
        kind: PartnerGroupKind.supplierGroup,
      );
    }
    if (tab.screenId == 'customers') {
      return const CustomersScreen();
    }
    if (tab.screenId == 'customerGroups') {
      return const PartnerGroupsTreeScreen(
        kind: PartnerGroupKind.customerGroup,
      );
    }
    if (tab.screenId == 'partner_editor') {
      return PartnerEditorScreen(
        tabId: tab.id,
        partnerId: tab.entityId,
        initialRole: tab.initialPartnerRole ?? PartnerRole.supplier,
      );
    }
    if (tab.screenId == 'goods_receipts') {
      return const GoodsReceiptsScreen();
    }
    if (tab.screenId == 'warehouse_transfers') {
      return const WarehouseTransfersScreen();
    }
    if (tab.screenId == 'warehouse_transfer_editor') {
      return WarehouseTransferEditorScreen(
        tabId: tab.id,
        transferId: tab.entityId,
      );
    }
    if (tab.screenId == 'waste_adjustments') {
      return const WasteAdjustmentsScreen();
    }
    if (tab.screenId == 'waste_adjustment_editor') {
      return WasteAdjustmentEditorScreen(
        tabId: tab.id,
        adjustmentId: tab.entityId,
      );
    }
    if (tab.screenId == 'stock_count') {
      return const StocktakesScreen();
    }
    if (tab.screenId == 'stocktake_editor') {
      return StocktakeEditorScreen(
        tabId: tab.id,
        sessionId: tab.entityId,
      );
    }
    if (tab.screenId == 'stock_expiry_alerts') {
      return const AlertsCenterScreen();
    }
    if (tab.screenId == 'goods_receipt_editor') {
      return GoodsReceiptEditorScreen(
        tabId: tab.id,
        grnId: tab.entityId,
        sourcePurchaseOrderId: tab.sourceEntityId,
      );
    }
    if (tab.screenId == 'purchase_invoices') {
      return const PurchaseInvoicesScreen();
    }
    if (tab.screenId == 'purchase_invoice_editor') {
      return PurchaseInvoiceEditorScreen(
        tabId: tab.id,
        invoiceId: tab.entityId,
        sourcePurchaseOrderId: tab.sourceEntityId,
        sourceGrnId: tab.sourceGrnId,
      );
    }
    if (tab.screenId == 'supplier_returns') {
      return const PurchaseReturnsScreen();
    }
    if (tab.screenId == 'purchase_return_editor') {
      return PurchaseReturnEditorScreen(
        returnId: tab.entityId,
        sourceInvoiceId: tab.sourceEntityId,
      );
    }
    if (tab.screenId == 'purchase_orders') {
      return const PurchaseOrdersScreen();
    }
    if (tab.screenId == 'purchase_order_editor') {
      return PurchaseOrderEditorScreen(
        tabId: tab.id,
        orderId: tab.entityId,
      );
    }
    if (tab.screenId == 'product_editor') {
      return ProductEditorScreen(
        tabId: tab.id,
        productId: tab.entityId,
        isDuplicateDraft: tab.isDuplicateDraft,
      );
    }
    if (tab.screenId == 'products_card' ||
        (tab.screenId == null && tab.moduleType == WatadModuleType.products)) {
      return const ProductsScreen();
    }
    if (tab.screenId == 'promotions') {
      return const PromotionsScreen();
    }
    if (tab.screenId == 'promotion_editor') {
      return PromotionEditorScreen(
        tabId: tab.id,
        campaignId: tab.entityId,
      );
    }
    if (tab.screenId == 'print_studio') {
      return const PrintStudioScreen();
    }
    if (tab.screenId == 'reports_hub') {
      return const ReportsHubScreen();
    }
    if (tab.screenId == 'inventory_stock_report') {
      return const InventoryStockReportScreen();
    }
    if (tab.screenId == 'item_movement') {
      return const ItemMovementCardScreen();
    }
    if (tab.screenId == 'purchasing_documents_report') {
      return const PurchasingDocumentsReportScreen();
    }
    if (tab.screenId == 'supplier_performance_report') {
      return const SupplierPerformanceReportScreen();
    }
    if (tab.screenId == 'sales_analytics_report') {
      return const SalesAnalyticsReportScreen();
    }
    if (tab.screenId == 'stock_movement_velocity_report') {
      return const StockMovementVelocityReportScreen();
    }
    if (tab.screenId == 'transfers_waste_report') {
      return const TransfersWasteReportScreen();
    }
    if (tab.screenId == 'stocktake_variance_report') {
      return const StocktakeVarianceReportScreen();
    }
    if (tab.screenId == 'sales_invoices') {
      return const SalesHistoryScreen();
    }
    if (tab.screenId == 'sales_returns') {
      return const SalesHistoryScreen(initialModeFilter: PosMode.returnMode);
    }
    if (tab.screenId == 'pos_shifts') {
      return const PosShiftsHistoryScreen();
    }
    if (tab.screenId == 'pos_cashier' ||
        tab.screenId == 'pos_zen' ||
        (tab.screenId == null && tab.moduleType == WatadModuleType.pos)) {
      return const PosScreen();
    }
    if (tab.screenId == 'audit_log') {
      return const AuditLogScreen();
    }
    if (tab.screenId == 'settings' ||
        (tab.screenId == null && tab.moduleType == WatadModuleType.settings)) {
      return const SettingsScreen();
    }
    if (tab.screenId == null && tab.moduleType == WatadModuleType.dashboard) {
      return const DashboardScreen();
    }
    return ModulePlaceholderScreen(
      module: tab.moduleType,
      title: tab.title,
      domainTitle: tab.domainTitle,
      tone: tab.tone,
    );
  }
}

class _EmptyWorkspace extends StatelessWidget {
  const _EmptyWorkspace({required this.onOpenPalette});

  final VoidCallback onOpenPalette;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.tab_outlined, size: 36, color: colors.textMuted),
          const SizedBox(height: 12),
          Text(
            'لا توجد تبويبات مفتوحة',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onOpenPalette,
            icon: const Icon(Icons.search, size: 16),
            label: const Text('فتح لوحة الأوامر (Ctrl+K)'),
          ),
        ],
      ),
    );
  }
}
