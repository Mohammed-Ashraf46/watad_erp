import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/partners/models/partner_models.dart';
import '../../features/workspace/navigation_registry.dart';
import 'watad_module.dart';
import 'workspace_models.dart';

/// Manages open workspace tabs, MDI floating windows, dual top navigation
/// (`dropdownMenu` / `ribbon`), stable [GlobalKey] reparenting, and POS Zen Mode.
class WorkspaceNotifier extends Notifier<WorkspaceState> {
  final Map<String, GlobalKey> _contentKeys = <String, GlobalKey>{};

  static const double _defaultWindowWidth = 820;
  static const double _defaultWindowHeight = 540;
  static const double _minWindowWidth = 420;
  static const double _minWindowHeight = 300;
  static const double _cascadeStep = 28;

  @override
  WorkspaceState build() {
    const initialId = 'tab_dashboard_1';
    return WorkspaceState(
      tabs: const [
        WorkspaceTabItem(
          id: initialId,
          moduleType: WatadModuleType.dashboard,
          title: 'لوحة التحكم',
          instanceKey: ValueKey(initialId),
          screenId: 'dashboard',
          domainTitle: 'الرئيسية',
          tone: NavSemanticTone.emerald,
          isPinned: true,
          zIndex: 0,
        ),
      ],
      activeTabId: initialId,
      nextZIndex: 1,
      instanceCounter: 2,
    );
  }

  /// Returns a stable [GlobalKey] for [tabId] so Flutter reparents the widget
  /// [Element] and [State] seamlessly between docked tabs and floating MDI
  /// windows without losing user input or scroll position.
  GlobalKey keyForTab(String tabId) {
    return _contentKeys.putIfAbsent(
      tabId,
      () => GlobalKey(debugLabel: 'watad_tab_content_$tabId'),
    );
  }

  void setViewportSize(Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (state.viewportSize == size) return;
    state = state.copyWith(viewportSize: size);
  }

  bool _isPosScreen(NavScreenItem screen) =>
      screen.entersZenMode ||
      screen.id == 'pos_cashier' ||
      screen.id == 'pos_zen';

  /// Enters dedicated 100% full-viewport chrome-free POS mode, hiding the ERP
  /// shell without unmounting open ERP tabs.
  void enterPosFullViewport() {
    final updatedRecent = <String>[
      'pos_cashier',
      ...state.recentScreenIds.where((id) => id != 'pos_cashier'),
    ].take(6).toList(growable: false);
    state = state.copyWith(
      isZenMode: true,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      isRibbonExpanded: state.isRibbonPinned ? state.isRibbonExpanded : false,
      recentScreenIds: updatedRecent,
    );
  }

  /// Exits dedicated POS mode back to the main ERP shell while preserving the
  /// open POS shift and active cart in memory.
  void exitPosFullViewport() {
    if (!state.isZenMode) return;
    state = state.copyWith(
      isZenMode: false,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
    );
  }

  /// Opens a screen from [WatadNavigationRegistry].
  void openNavScreen(
    NavScreenItem screen, {
    bool forceNewInstance = false,
    bool openFloating = false,
  }) {
    if (_isPosScreen(screen)) {
      enterPosFullViewport();
      return;
    }

    final updatedRecent = <String>[
      screen.id,
      ...state.recentScreenIds.where((id) => id != screen.id),
    ].take(6).toList(growable: false);

    final resolvedModule =
        screen.moduleType ?? _fallbackModuleForDomain(screen.domainId);

    if (!forceNewInstance && !openFloating) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                !t.isFloating &&
                (t.screenId == screen.id ||
                    (t.screenId == null && t.moduleType == resolvedModule)),
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
          isRibbonExpanded:
              state.isRibbonPinned ? state.isRibbonExpanded : false,
          recentScreenIds: updatedRecent,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_${screen.id}_$seq';
    final existingCount =
        state.tabs.where((t) => t.screenId == screen.id).length;
    final title = existingCount > 0
        ? '${screen.titleAr} (${existingCount + 1})'
        : screen.titleAr;

    final z = state.nextZIndex;
    final rect = openFloating ? _computeCascadingRect() : null;

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: resolvedModule,
      title: title,
      instanceKey: ValueKey(id),
      screenId: screen.id,
      domainTitle: screen.domainTitleAr,
      tone: screen.tone,
      isFloating: openFloating,
      floatingRect: rect,
      zIndex: z,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      isRibbonExpanded:
          state.isRibbonPinned ? state.isRibbonExpanded : false,
      nextZIndex: z + 1,
      instanceCounter: seq + 1,
      recentScreenIds: updatedRecent,
    );
  }

  /// Opens a full-page `productEditor` tab for creating, editing, or
  /// duplicating a product without adding a duplicate static nav item.
  void openProductEditorTab({
    String? productId,
    String? titleOverride,
    bool isDuplicate = false,
  }) {
    if (productId != null && !isDuplicate) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'product_editor' &&
                t.entityId == productId &&
                !t.isDuplicateDraft &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_product_editor_$seq';
    final title = titleOverride ??
        (productId == null
            ? 'صنف جديد'
            : (isDuplicate ? 'استنساخ صنف' : 'تعديل صنف'));

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: WatadModuleType.products,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'product_editor',
      entityId: productId,
      isDuplicateDraft: isDuplicate,
      domainTitle: 'المخزون والأصناف',
      tone: NavSemanticTone.blue,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens a full-page `goods_receipt_editor` tab for creating, editing,
  /// or converting a Purchase Order into a Goods Receipt Note (GRN).
  void openGoodsReceiptEditorTab({
    String? grnId,
    String? sourcePurchaseOrderId,
    String? titleOverride,
  }) {
    if (grnId != null) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'goods_receipt_editor' &&
                t.entityId == grnId &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_grn_editor_$seq';
    final title = titleOverride ??
        (grnId == null ? 'سند توريد جديد' : 'تعديل سند توريد');

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: WatadModuleType.inventory,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'goods_receipt_editor',
      entityId: grnId,
      sourceEntityId: sourcePurchaseOrderId,
      domainTitle: 'المخزون والأصناف',
      tone: NavSemanticTone.blue,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens (or activates) the Unified Print & Signage Studio tab.
  void openPrintStudioTab() {
    openNavScreen(WatadNavigationRegistry.printStudioItem);
  }

  /// Opens a full-page `promotion_editor` tab for creating or editing a
  /// Promotional Magazine / Campaign.
  void openPromotionEditorTab({
    String? campaignId,
    String? titleOverride,
  }) {
    if (campaignId != null) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'promotion_editor' &&
                t.entityId == campaignId &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_promo_editor_$seq';
    final title = titleOverride ??
        (campaignId == null ? 'حملة عروض جديدة' : 'تعديل حملة عروض');

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: WatadModuleType.pos,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'promotion_editor',
      entityId: campaignId,
      domainTitle: 'المبيعات والكاشير',
      tone: NavSemanticTone.emerald,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens a full-page `partnerEditor` tab for creating or editing a Business
  /// Partner (`supplier`, `customer`, or `both`).
  void openPartnerEditorTab({
    String? partnerId,
    PartnerRole initialRole = PartnerRole.supplier,
    String? titleOverride,
  }) {
    if (partnerId != null) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'partner_editor' &&
                t.entityId == partnerId &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_partner_editor_$seq';
    final title = titleOverride ??
        (partnerId == null
            ? (initialRole == PartnerRole.customer
                ? 'عميل جديد'
                : 'مورد جديد')
            : 'تعديل شريك');
    final isCustomerOnly = initialRole == PartnerRole.customer;

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType:
          isCustomerOnly ? WatadModuleType.pos : WatadModuleType.purchases,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'partner_editor',
      entityId: partnerId,
      initialPartnerRole: initialRole,
      domainTitle:
          isCustomerOnly ? 'المبيعات والكاشير' : 'المشتريات والموردين',
      tone: isCustomerOnly ? NavSemanticTone.emerald : NavSemanticTone.indigo,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens a full-page `purchase_invoice_editor` tab for creating, editing,
  /// or converting a Purchase Order or Goods Receipt into a Purchase Invoice.
  void openPurchaseInvoiceEditorTab({
    String? invoiceId,
    String? sourcePurchaseOrderId,
    String? sourceGrnId,
    String? titleOverride,
  }) {
    if (invoiceId != null) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'purchase_invoice_editor' &&
                t.entityId == invoiceId &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_pi_editor_$seq';
    final title = titleOverride ??
        (invoiceId == null ? 'فاتورة شراء جديدة' : 'تعديل فاتورة شراء');

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: WatadModuleType.purchases,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'purchase_invoice_editor',
      entityId: invoiceId,
      sourceEntityId: sourcePurchaseOrderId,
      sourceGrnId: sourceGrnId,
      domainTitle: 'المشتريات والموردين',
      tone: NavSemanticTone.indigo,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens a full-page `purchase_return_editor` tab for creating or editing
  /// a Supplier Purchase Return, or pushing a return directly from a PI.
  void openPurchaseReturnEditorTab({
    String? returnId,
    String? sourceInvoiceId,
    String? titleOverride,
  }) {
    if (returnId != null) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'purchase_return_editor' &&
                t.entityId == returnId &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_pr_editor_$seq';
    final title = titleOverride ??
        (returnId == null ? 'مرتجع مورد جديد' : 'تعديل مرتجع مورد');

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: WatadModuleType.purchases,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'purchase_return_editor',
      entityId: returnId,
      sourceEntityId: sourceInvoiceId,
      domainTitle: 'المشتريات والموردين',
      tone: NavSemanticTone.indigo,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens a full-page `purchase_order_editor` tab for creating or editing a PO.
  void openPurchaseOrderEditorTab({
    String? orderId,
    String? titleOverride,
  }) {
    if (orderId != null) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'purchase_order_editor' &&
                t.entityId == orderId &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_po_editor_$seq';
    final title =
        titleOverride ?? (orderId == null ? 'أمر شراء جديد' : 'تعديل أمر شراء');

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: WatadModuleType.purchases,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'purchase_order_editor',
      entityId: orderId,
      domainTitle: 'المشتريات والموردين',
      tone: NavSemanticTone.indigo,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens a full-page `warehouse_transfer_editor` tab.
  void openWarehouseTransferEditorTab({
    String? transferId,
    String? titleOverride,
  }) {
    if (transferId != null) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'warehouse_transfer_editor' &&
                t.entityId == transferId &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_trn_editor_$seq';
    final title = titleOverride ??
        (transferId == null ? 'أمر تحويل جديد' : 'تعديل أمر تحويل');

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: WatadModuleType.inventory,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'warehouse_transfer_editor',
      entityId: transferId,
      domainTitle: 'المخزون والأصناف',
      tone: NavSemanticTone.blue,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens a full-page `waste_adjustment_editor` tab.
  void openWasteAdjustmentEditorTab({
    String? adjustmentId,
    String? titleOverride,
  }) {
    if (adjustmentId != null) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'waste_adjustment_editor' &&
                t.entityId == adjustmentId &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_wst_editor_$seq';
    final title = titleOverride ??
        (adjustmentId == null ? 'تسوية هالك جديدة' : 'تعديل تسوية هالك');

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: WatadModuleType.inventory,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'waste_adjustment_editor',
      entityId: adjustmentId,
      domainTitle: 'المخزون والأصناف',
      tone: NavSemanticTone.rose,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens a full-page `stocktake_editor` tab for barcode physical stocktaking.
  void openStocktakeEditorTab({
    String? sessionId,
    String? titleOverride,
  }) {
    if (sessionId != null) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) =>
                t != null &&
                t.screenId == 'stocktake_editor' &&
                t.entityId == sessionId &&
                !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_stk_editor_$seq';
    final title =
        titleOverride ?? (sessionId == null ? 'جلسة جرد جديدة' : 'جرد فعلي');

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: WatadModuleType.inventory,
      title: title,
      instanceKey: ValueKey(id),
      screenId: 'stocktake_editor',
      entityId: sessionId,
      domainTitle: 'المخزون والأصناف',
      tone: NavSemanticTone.blue,
      zIndex: state.nextZIndex,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: state.nextZIndex + 1,
      instanceCounter: seq + 1,
    );
  }

  /// Opens [moduleType] as a docked tab or floating window.
  /// POS always launches in dedicated full-viewport chrome-free mode.
  void openModule(
    WatadModuleType moduleType, {
    bool forceNewInstance = false,
    bool openFloating = false,
  }) {
    if (moduleType == WatadModuleType.pos) {
      enterPosFullViewport();
      return;
    }

    if (!forceNewInstance && !openFloating) {
      final existing = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
            (t) => t != null && t.moduleType == moduleType && !t.isFloating,
            orElse: () => null,
          );
      if (existing != null) {
        state = state.copyWith(
          activeTabId: existing.id,
          isCommandPaletteOpen: false,
          clearDropdownDomain: true,
        );
        return;
      }
    }

    final seq = state.instanceCounter;
    final id = 'tab_${moduleType.name}_$seq';
    final existingCount =
        state.tabs.where((t) => t.moduleType == moduleType).length;
    final title = existingCount > 0
        ? '${moduleType.labelAr} (${existingCount + 1})'
        : moduleType.labelAr;

    final z = state.nextZIndex;
    final rect = openFloating ? _computeCascadingRect() : null;

    final newTab = WorkspaceTabItem(
      id: id,
      moduleType: moduleType,
      title: title,
      instanceKey: ValueKey(id),
      isFloating: openFloating,
      floatingRect: rect,
      zIndex: z,
    );

    state = state.copyWith(
      tabs: [...state.tabs, newTab],
      activeTabId: id,
      isCommandPaletteOpen: false,
      clearDropdownDomain: true,
      nextZIndex: z + 1,
      instanceCounter: seq + 1,
    );
  }

  WatadModuleType _fallbackModuleForDomain(String domainId) {
    return switch (domainId) {
      'sales' => WatadModuleType.pos,
      'inventory' => WatadModuleType.inventory,
      'purchases' => WatadModuleType.purchases,
      'accounting' || 'reports' => WatadModuleType.accounting,
      'admin' => WatadModuleType.settings,
      _ => WatadModuleType.dashboard,
    };
  }

  // --- Navigation Style & Ribbon / Dropdown State ---

  void setNavigationStyle(WatadNavigationStyle style) {
    if (state.navigationStyle == style) return;
    state = state.copyWith(
      navigationStyle: style,
      clearDropdownDomain: true,
      isRibbonExpanded: style == WatadNavigationStyle.ribbon
          ? state.isRibbonPinned
          : false,
    );
  }

  void toggleNavigationStyle() {
    setNavigationStyle(state.navigationStyle.toggled);
  }

  void setShowBottomDock(bool show) {
    if (state.showBottomDock == show) return;
    state = state.copyWith(showBottomDock: show);
  }

  void toggleShowBottomDock() {
    state = state.copyWith(showBottomDock: !state.showBottomDock);
  }

  void setActiveDropdownDomain(String? domainId) {
    if (state.activeDropdownDomainId == domainId) return;
    state = state.copyWith(
      activeDropdownDomainId: domainId,
      clearDropdownDomain: domainId == null,
    );
  }

  void selectRibbonDomain(String domainId) {
    if (state.activeRibbonDomainId == domainId &&
        state.isRibbonExpanded &&
        !state.isRibbonPinned) {
      state = state.copyWith(isRibbonExpanded: false);
      return;
    }
    state = state.copyWith(
      activeRibbonDomainId: domainId,
      isRibbonExpanded: true,
    );
  }

  void toggleRibbonPinned() {
    final nextPinned = !state.isRibbonPinned;
    state = state.copyWith(
      isRibbonPinned: nextPinned,
      isRibbonExpanded: nextPinned ? true : state.isRibbonExpanded,
    );
  }

  void collapseRibbon() {
    if (!state.isRibbonExpanded || state.isRibbonPinned) return;
    state = state.copyWith(isRibbonExpanded: false);
  }

  // --- Tab & MDI Window Management ---

  void activateTab(String id) {
    final target = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
          (t) => t?.id == id,
          orElse: () => null,
        );
    if (target == null) return;
    if (target.isFloating) {
      bringToFront(id);
      return;
    }
    if (state.activeTabId == id) return;
    state = state.copyWith(activeTabId: id);
  }

  /// Converts a docked tab into a floating MDI window with a cascading [Rect].
  void floatTab(String id, {Offset? initialPosition}) {
    final idx = state.tabs.indexWhere((t) => t.id == id);
    if (idx == -1) return;

    final z = state.nextZIndex;
    final current = state.tabs[idx];
    final rect = initialPosition != null
        ? _clampRect(
            Rect.fromLTWH(
              initialPosition.dx,
              initialPosition.dy,
              current.floatingRect?.width ?? _defaultWindowWidth,
              current.floatingRect?.height ?? _defaultWindowHeight,
            ),
          )
        : (current.floatingRect != null
            ? _clampRect(current.floatingRect!)
            : _computeCascadingRect());

    final updated = [
      for (final tab in state.tabs)
        if (tab.id == id)
          tab.copyWith(
            isFloating: true,
            isMinimized: false,
            floatingRect: rect,
            zIndex: z,
          )
        else
          tab,
    ];

    state = state.copyWith(
      tabs: updated,
      activeTabId: id,
      nextZIndex: z + 1,
    );
  }

  /// Docks a floating MDI window back into the top tab bar and activates it.
  void dockTab(String id) {
    if (!state.tabs.any((t) => t.id == id)) return;
    final updated = [
      for (final tab in state.tabs)
        if (tab.id == id)
          tab.copyWith(
            isFloating: false,
            isMinimized: false,
            isMaximized: false,
          )
        else
          tab,
    ];
    state = state.copyWith(
      tabs: updated,
      activeTabId: id,
    );
  }

  /// Docks all floating MDI windows back into the top tab bar at once.
  void dockAllWindows() {
    if (!state.hasFloatingWindows) return;
    final updated = [
      for (final tab in state.tabs)
        tab.isFloating
            ? tab.copyWith(
                isFloating: false,
                isMinimized: false,
                isMaximized: false,
              )
            : tab,
    ];
    state = state.copyWith(
      tabs: updated,
      isCommandPaletteOpen: false,
    );
  }

  void bringToFront(String id) {
    final target = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
          (t) => t?.id == id,
          orElse: () => null,
        );
    if (target == null) return;
    // Early-return guard: avoid redundant state emissions when already top & focused.
    if (state.topFloatingTabId == id &&
        state.activeTabId == id &&
        !target.isMinimized) {
      return;
    }

    final z = state.nextZIndex;
    final updated = [
      for (final tab in state.tabs)
        if (tab.id == id)
          tab.copyWith(zIndex: z, isMinimized: false)
        else
          tab,
    ];
    state = state.copyWith(
      tabs: updated,
      activeTabId: id,
      nextZIndex: z + 1,
    );
  }

  void updateWindowRect(String id, Rect rect) {
    final clamped = _clampRect(rect);
    final updated = [
      for (final tab in state.tabs)
        if (tab.id == id)
          tab.copyWith(floatingRect: clamped, isMaximized: false)
        else
          tab,
    ];
    state = state.copyWith(tabs: updated);
  }

  void toggleMinimize(String id) {
    final target = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
          (t) => t?.id == id,
          orElse: () => null,
        );
    if (target == null) return;

    final willMinimize = !target.isMinimized;
    final z = state.nextZIndex;

    final updated = [
      for (final tab in state.tabs)
        if (tab.id == id)
          tab.copyWith(
            isMinimized: willMinimize,
            zIndex: willMinimize ? tab.zIndex : z,
          )
        else
          tab,
    ];

    state = state.copyWith(
      tabs: updated,
      activeTabId: willMinimize ? state.activeTabId : id,
      nextZIndex: willMinimize ? state.nextZIndex : z + 1,
    );
  }

  void toggleMaximize(String id) {
    final target = state.tabs.cast<WorkspaceTabItem?>().firstWhere(
          (t) => t?.id == id,
          orElse: () => null,
        );
    if (target == null) return;

    final vp = state.viewportSize;
    final fallbackRect = _clampRect(const Rect.fromLTWH(80, 60, 860, 560));

    Rect resolvePreMaximizeRect() {
      final current = target.floatingRect;
      if (current == null) return fallbackRect;
      final isFullWidth = current.width >= vp.width - 2;
      final isFullHeight = current.height >= vp.height - 2;
      if (isFullWidth && isFullHeight) {
        return fallbackRect;
      }
      return _clampRect(current);
    }

    Rect resolveRestoredRect() {
      final saved = target.preMaximizeRect;
      if (saved == null) return fallbackRect;
      final clamped = _clampRect(saved);
      final isFullWidth = clamped.width >= vp.width - 2;
      final isFullHeight = clamped.height >= vp.height - 2;
      if (isFullWidth && isFullHeight) {
        return fallbackRect;
      }
      return clamped;
    }

    final z = state.nextZIndex;
    final updated = [
      for (final tab in state.tabs)
        if (tab.id == id)
          tab.isMaximized
              ? tab.copyWith(
                  isMaximized: false,
                  floatingRect: resolveRestoredRect(),
                  clearPreMaximizeRect: true,
                  zIndex: z,
                )
              : tab.copyWith(
                  isMaximized: true,
                  preMaximizeRect: resolvePreMaximizeRect(),
                  zIndex: z,
                )
        else
          tab,
    ];

    state = state.copyWith(
      tabs: updated,
      activeTabId: id,
      nextZIndex: z + 1,
    );
  }

  void closeTab(String id) {
    final index = state.tabs.indexWhere((t) => t.id == id);
    if (index == -1) return;
    final target = state.tabs[index];
    if (target.isPinned) return;

    _contentKeys.remove(id);
    final updated = List<WorkspaceTabItem>.from(state.tabs)..removeAt(index);

    String? nextActive = state.activeTabId;
    if (state.activeTabId == id) {
      if (updated.isEmpty) {
        nextActive = null;
      } else {
        final nextIdx = index >= updated.length ? updated.length - 1 : index;
        nextActive = updated[nextIdx].id;
      }
    }

    state = state.copyWith(
      tabs: updated,
      activeTabId: nextActive,
      clearActiveTab: nextActive == null,
    );
  }

  void closeOtherTabs(String keepId) {
    final updated = <WorkspaceTabItem>[];
    for (final tab in state.tabs) {
      if (tab.id == keepId || tab.isPinned || tab.isFloating) {
        updated.add(tab);
      } else {
        _contentKeys.remove(tab.id);
      }
    }
    state = state.copyWith(
      tabs: updated,
      activeTabId: keepId,
    );
  }

  void closeActiveTab() {
    final activeId = state.activeTabId;
    if (activeId != null) {
      closeTab(activeId);
    }
  }

  void cycleNextTab() {
    final docked = state.dockedTabs;
    if (docked.length <= 1) return;
    final currentIdx = state.activeDockedIndex;
    final nextIdx = (currentIdx + 1) % docked.length;
    state = state.copyWith(activeTabId: docked[nextIdx].id);
  }

  void togglePinTab(String id) {
    final updated = [
      for (final tab in state.tabs)
        if (tab.id == id) tab.copyWith(isPinned: !tab.isPinned) else tab,
    ];
    state = state.copyWith(tabs: updated);
  }

  /// Updates an editor tab's title and entityId after saving a new product.
  void updateTabInfo(
    String id, {
    required String title,
    String? entityId,
    bool isDuplicateDraft = false,
  }) {
    final updated = [
      for (final tab in state.tabs)
        if (tab.id == id)
          tab.copyWith(
            title: title,
            entityId: entityId ?? tab.entityId,
            isDuplicateDraft: isDuplicateDraft,
          )
        else
          tab,
    ];
    state = state.copyWith(tabs: updated);
  }

  void toggleDockPinned() {
    state = state.copyWith(isDockPinned: !state.isDockPinned);
  }

  void openCommandPalette() {
    if (state.isCommandPaletteOpen) return;
    state = state.copyWith(
      isCommandPaletteOpen: true,
      clearDropdownDomain: true,
    );
  }

  void closeCommandPalette() {
    if (!state.isCommandPaletteOpen) return;
    state = state.copyWith(isCommandPaletteOpen: false);
  }

  void toggleCommandPalette() {
    state = state.copyWith(
      isCommandPaletteOpen: !state.isCommandPaletteOpen,
      clearDropdownDomain: true,
    );
  }

  void toggleZenMode({bool openPosIfNeeded = false}) {
    if (!state.isZenMode) {
      enterPosFullViewport();
    } else {
      exitPosFullViewport();
    }
  }

  Rect _computeCascadingRect() {
    final floatingCount = state.tabs.where((t) => t.isFloating).length;
    final offset = (floatingCount % 6) * _cascadeStep;
    final vp = state.viewportSize;
    final width = math.min(_defaultWindowWidth, math.max(320.0, vp.width - 48));
    final height =
        math.min(_defaultWindowHeight, math.max(240.0, vp.height - 48));
    final raw = Rect.fromLTWH(32 + offset, 24 + offset, width, height);
    return _clampRect(raw);
  }

  Rect _clampRect(Rect rect) {
    final vp = state.viewportSize;
    final minW = math.min(_minWindowWidth, math.max(240.0, vp.width));
    final minH = math.min(_minWindowHeight, math.max(200.0, vp.height));
    final maxW = math.max(minW, vp.width);
    final maxH = math.max(minH, vp.height);

    final width = rect.width.clamp(minW, maxW);
    final height = rect.height.clamp(minH, maxH);

    final minLeft = -(width - math.min(120.0, width));
    final maxLeft = math.max(0.0, vp.width - math.min(120.0, width));
    final maxTop = math.max(0.0, vp.height - 36.0);

    final left = rect.left.clamp(minLeft, maxLeft);
    final top = rect.top.clamp(0.0, maxTop);

    return Rect.fromLTWH(left, top, width, height);
  }
}

final workspaceProvider =
    NotifierProvider<WorkspaceNotifier, WorkspaceState>(WorkspaceNotifier.new);

/// Controls whether the dedicated 100% full-viewport POS shell is active.
final posFullViewportModeProvider = Provider<bool>(
  (ref) => ref.watch(workspaceProvider.select((s) => s.isZenMode)),
);
