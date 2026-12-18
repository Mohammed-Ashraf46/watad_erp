import 'package:flutter/material.dart';
import '../../features/partners/models/partner_models.dart';
import '../../features/workspace/navigation_registry.dart';
import 'watad_module.dart';

/// Top-level desktop navigation layout mode.
enum WatadNavigationStyle {
  dropdownMenu('قوائم منسدلة', 'Dropdown Menu'),
  ribbon('شريط الأدوات (Ribbon)', 'Collapsible Ribbon');

  const WatadNavigationStyle(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;

  WatadNavigationStyle get toggled => this == dropdownMenu ? ribbon : dropdownMenu;
}

/// Represents an open view/tab or floating MDI window in the Watad Desktop workspace.
@immutable
class WorkspaceTabItem {
  const WorkspaceTabItem({
    required this.id,
    required this.moduleType,
    required this.title,
    required this.instanceKey,
    this.screenId,
    this.entityId,
    this.sourceEntityId,
    this.sourceGrnId,
    this.isDuplicateDraft = false,
    this.initialPartnerRole,
    this.domainTitle,
    this.tone,
    this.isPinned = false,
    this.isFloating = false,
    this.floatingRect,
    this.zIndex = 0,
    this.isMinimized = false,
    this.isMaximized = false,
    this.preMaximizeRect,
  });

  final String id;
  final WatadModuleType moduleType;
  final String title;
  final ValueKey<String> instanceKey;
  final String? screenId;
  final String? entityId;
  final String? sourceEntityId;
  final String? sourceGrnId;
  final bool isDuplicateDraft;
  final PartnerRole? initialPartnerRole;
  final String? domainTitle;
  final NavSemanticTone? tone;
  final bool isPinned;
  final bool isFloating;
  final Rect? floatingRect;
  final int zIndex;
  final bool isMinimized;
  final bool isMaximized;
  final Rect? preMaximizeRect;

  WorkspaceTabItem copyWith({
    String? id,
    WatadModuleType? moduleType,
    String? title,
    ValueKey<String>? instanceKey,
    String? screenId,
    String? entityId,
    String? sourceEntityId,
    String? sourceGrnId,
    bool? isDuplicateDraft,
    PartnerRole? initialPartnerRole,
    String? domainTitle,
    NavSemanticTone? tone,
    bool? isPinned,
    bool? isFloating,
    Rect? floatingRect,
    bool clearFloatingRect = false,
    int? zIndex,
    bool? isMinimized,
    bool? isMaximized,
    Rect? preMaximizeRect,
    bool clearPreMaximizeRect = false,
  }) {
    return WorkspaceTabItem(
      id: id ?? this.id,
      moduleType: moduleType ?? this.moduleType,
      title: title ?? this.title,
      instanceKey: instanceKey ?? this.instanceKey,
      screenId: screenId ?? this.screenId,
      entityId: entityId ?? this.entityId,
      sourceEntityId: sourceEntityId ?? this.sourceEntityId,
      sourceGrnId: sourceGrnId ?? this.sourceGrnId,
      isDuplicateDraft: isDuplicateDraft ?? this.isDuplicateDraft,
      initialPartnerRole: initialPartnerRole ?? this.initialPartnerRole,
      domainTitle: domainTitle ?? this.domainTitle,
      tone: tone ?? this.tone,
      isPinned: isPinned ?? this.isPinned,
      isFloating: isFloating ?? this.isFloating,
      floatingRect:
          clearFloatingRect ? null : (floatingRect ?? this.floatingRect),
      zIndex: zIndex ?? this.zIndex,
      isMinimized: isMinimized ?? this.isMinimized,
      isMaximized: isMaximized ?? this.isMaximized,
      preMaximizeRect: clearPreMaximizeRect
          ? null
          : (preMaximizeRect ?? this.preMaximizeRect),
    );
  }
}

/// Immutable state for the desktop workspace shell, navigation, and MDI manager.
@immutable
class WorkspaceState {
  const WorkspaceState({
    required this.tabs,
    required this.activeTabId,
    this.navigationStyle = WatadNavigationStyle.dropdownMenu,
    this.showBottomDock = false,
    this.isDockPinned = false,
    this.activeDropdownDomainId,
    this.activeRibbonDomainId = 'sales',
    this.isRibbonExpanded = false,
    this.isRibbonPinned = false,
    this.isCommandPaletteOpen = false,
    this.isZenMode = false,
    this.nextZIndex = 1,
    this.instanceCounter = 1,
    this.viewportSize = const Size(1280, 760),
    this.recentScreenIds = const [
      'dashboard',
      'pos_cashier',
      'products_card',
      'sales_invoices',
      'purchase_invoices',
      'settings',
    ],
  });

  final List<WorkspaceTabItem> tabs;
  final String? activeTabId;
  final WatadNavigationStyle navigationStyle;
  final bool showBottomDock;
  final bool isDockPinned;
  final String? activeDropdownDomainId;
  final String? activeRibbonDomainId;
  final bool isRibbonExpanded;
  final bool isRibbonPinned;
  final bool isCommandPaletteOpen;
  final bool isZenMode;
  final int nextZIndex;
  final int instanceCounter;
  final Size viewportSize;
  final List<String> recentScreenIds;

  List<WorkspaceTabItem> get dockedTabs =>
      tabs.where((t) => !t.isFloating).toList(growable: false);

  List<WorkspaceTabItem> get floatingTabs {
    final list = tabs
        .where((t) => t.isFloating && !t.isMinimized)
        .toList(growable: false);
    list.sort((a, b) => a.zIndex.compareTo(b.zIndex));
    return list;
  }

  List<WorkspaceTabItem> get minimizedTabs => tabs
      .where((t) => t.isFloating && t.isMinimized)
      .toList(growable: false);

  bool get hasFloatingWindows => tabs.any((t) => t.isFloating);

  WorkspaceTabItem? get activeTab {
    if (activeTabId == null) return null;
    for (final tab in tabs) {
      if (tab.id == activeTabId) return tab;
    }
    return tabs.isNotEmpty ? tabs.first : null;
  }

  int get activeDockedIndex {
    final docked = dockedTabs;
    if (docked.isEmpty) return -1;
    if (activeTabId == null) return 0;
    final idx = docked.indexWhere((t) => t.id == activeTabId);
    return idx >= 0 ? idx : 0;
  }

  String? get topFloatingTabId {
    final floating = floatingTabs;
    return floating.isNotEmpty ? floating.last.id : null;
  }

  WorkspaceState copyWith({
    List<WorkspaceTabItem>? tabs,
    String? activeTabId,
    bool clearActiveTab = false,
    WatadNavigationStyle? navigationStyle,
    bool? showBottomDock,
    bool? isDockPinned,
    String? activeDropdownDomainId,
    bool clearDropdownDomain = false,
    String? activeRibbonDomainId,
    bool? isRibbonExpanded,
    bool? isRibbonPinned,
    bool? isCommandPaletteOpen,
    bool? isZenMode,
    int? nextZIndex,
    int? instanceCounter,
    Size? viewportSize,
    List<String>? recentScreenIds,
  }) {
    return WorkspaceState(
      tabs: tabs ?? this.tabs,
      activeTabId: clearActiveTab ? null : (activeTabId ?? this.activeTabId),
      navigationStyle: navigationStyle ?? this.navigationStyle,
      showBottomDock: showBottomDock ?? this.showBottomDock,
      isDockPinned: isDockPinned ?? this.isDockPinned,
      activeDropdownDomainId: clearDropdownDomain
          ? null
          : (activeDropdownDomainId ?? this.activeDropdownDomainId),
      activeRibbonDomainId: activeRibbonDomainId ?? this.activeRibbonDomainId,
      isRibbonExpanded: isRibbonExpanded ?? this.isRibbonExpanded,
      isRibbonPinned: isRibbonPinned ?? this.isRibbonPinned,
      isCommandPaletteOpen: isCommandPaletteOpen ?? this.isCommandPaletteOpen,
      isZenMode: isZenMode ?? this.isZenMode,
      nextZIndex: nextZIndex ?? this.nextZIndex,
      instanceCounter: instanceCounter ?? this.instanceCounter,
      viewportSize: viewportSize ?? this.viewportSize,
      recentScreenIds: recentScreenIds ?? this.recentScreenIds,
    );
  }
}
