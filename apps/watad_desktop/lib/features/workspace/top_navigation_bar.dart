import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../src/workspace/watad_module.dart';
import '../../src/workspace/workspace_models.dart';
import '../../src/workspace/workspace_notifier.dart';
import '../auth/state/auth_controller.dart';
import 'navigation_registry.dart';

/// Shared key map so anchored dropdowns align cleanly under each domain button.
final Map<String, GlobalKey> _domainButtonKeys = {
  for (final d in WatadNavigationRegistry.domains)
    d.id: GlobalKey(debugLabel: 'nav_domain_${d.id}'),
};

/// Slim `34px` top horizontal navigation bar supporting both Dropdown Menu and
/// Collapsible Ribbon modes.
class TopNavigationBar extends ConsumerWidget {
  const TopNavigationBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final navigationStyle =
        ref.watch(workspaceProvider.select((s) => s.navigationStyle));
    final activeDropdownDomainId =
        ref.watch(workspaceProvider.select((s) => s.activeDropdownDomainId));
    final activeRibbonDomainId =
        ref.watch(workspaceProvider.select((s) => s.activeRibbonDomainId));
    final isRibbonExpanded =
        ref.watch(workspaceProvider.select((s) => s.isRibbonExpanded));
    final isDashboardActive = ref.watch(
      workspaceProvider.select((s) => s.activeTab?.screenId == 'dashboard'),
    );
    final themeSettings = ref.watch(themeControllerProvider);
    final notifier = ref.read(workspaceProvider.notifier);
    final themeNotifier = ref.read(themeControllerProvider.notifier);

    final isDropdownMode =
        navigationStyle == WatadNavigationStyle.dropdownMenu;

    final brandAndDomains = <Widget>[
      // Brand mark
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: colors.accent,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Icon(
              Icons.grid_view_rounded,
              size: 13,
              color: colors.onAccent,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'وتد',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
          ),
        ],
      ),
      const SizedBox(width: 10),
    ];

    final domainStrip = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _NavQuickButton(
            label: WatadNavigationRegistry.dashboardItem.titleAr,
            icon: WatadNavigationRegistry.dashboardItem.icon,
            isActive: isDashboardActive,
            palette: colors.emerald,
            onTap: () => notifier.openNavScreen(
              WatadNavigationRegistry.dashboardItem,
            ),
          ),
          const SizedBox(width: 2),
          for (final domain in WatadNavigationRegistry.domains)
            _DomainHeaderButton(
              key: _domainButtonKeys[domain.id],
              domain: domain,
              isActive: isDropdownMode
                  ? activeDropdownDomainId == domain.id
                  : (isRibbonExpanded &&
                      activeRibbonDomainId == domain.id),
              onTap: () {
                if (isDropdownMode) {
                  final next = activeDropdownDomainId == domain.id
                      ? null
                      : domain.id;
                  notifier.setActiveDropdownDomain(next);
                } else {
                  notifier.selectRibbonDomain(domain.id);
                }
              },
              onHoverSwitch: () {
                if (isDropdownMode &&
                    activeDropdownDomainId != null &&
                    activeDropdownDomainId != domain.id) {
                  notifier.setActiveDropdownDomain(domain.id);
                }
              },
            ),
        ],
      ),
    );

    final utilityCluster = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Search Trigger Button
        InkWell(
          onTap: notifier.openCommandPalette,
          borderRadius: BorderRadius.circular(4),
          child: Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: colors.panel,
              border: Border.all(color: colors.border, width: 1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.search, size: 14, color: colors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  'بحث...',
                  maxLines: 1,
                  softWrap: false,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.border, width: 1),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    'Ctrl+K',
                    maxLines: 1,
                    softWrap: false,
                    style: context.tabularStyle(
                      Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontSize: 11,
                            color: colors.textMuted,
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        // Navigation Style Switcher Pill
        Tooltip(
          message:
              'تبديل نمط القائمة (الحالي: ${navigationStyle.labelAr})',
          child: InkWell(
            onTap: notifier.toggleNavigationStyle,
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: colors.panel,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isDropdownMode
                        ? Icons.menu_open_outlined
                        : Icons.view_agenda_outlined,
                    size: 14,
                    color: colors.accent,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isDropdownMode ? 'قوائم' : 'شريط',
                    maxLines: 1,
                    softWrap: false,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 11,
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Consumer(
          builder: (context, innerRef, _) {
            final minimized = innerRef.watch(
              workspaceProvider.select((s) => s.minimizedTabs),
            );
            final hasFloating = innerRef.watch(
              workspaceProvider.select((s) => s.hasFloatingWindows),
            );
            if (!hasFloating && minimized.isEmpty) {
              return const SizedBox.shrink();
            }
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (minimized.isNotEmpty) ...[
                  Tooltip(
                    message: 'استعادة النافذة المصغرة (${minimized.last.title})',
                    child: InkWell(
                      onTap: () => notifier.bringToFront(minimized.last.id),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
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
                            Icon(
                              Icons.open_in_browser_outlined,
                              size: 14,
                              color: colors.amber.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              minimized.length == 1
                                  ? 'استعادة: ${minimized.first.title}'
                                  : 'مصغّرة (${minimized.length})',
                              maxLines: 1,
                              softWrap: false,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 11,
                                    color: colors.amber.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                if (hasFloating) ...[
                  Tooltip(
                    message: 'إعادة جميع النوافذ للتبويبات',
                    child: _NavIconBtn(
                      icon: Icons.layers_clear_outlined,
                      onTap: notifier.dockAllWindows,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ],
            );
          },
        ),
        Tooltip(
          message: 'وضع التركيز لنقطة البيع (F11)',
          child: _NavIconBtn(
            icon: Icons.fullscreen_outlined,
            onTap: () => notifier.toggleZenMode(openPosIfNeeded: true),
          ),
        ),
        const SizedBox(width: 4),
        Tooltip(
          message: 'تبديل المظهر (${themeSettings.mode.labelAr})',
          child: _NavIconBtn(
            icon: switch (themeSettings.mode) {
              WatadThemeMode.enterpriseDark => Icons.dark_mode_outlined,
              WatadThemeMode.enterpriseLight => Icons.light_mode_outlined,
              WatadThemeMode.highContrastPos => Icons.contrast_outlined,
            },
            onTap: themeNotifier.cycleThemeMode,
          ),
        ),
        const SizedBox(width: 4),
        Tooltip(
          message: 'الإعدادات',
          child: _NavIconBtn(
            icon: Icons.settings_outlined,
            onTap: () => notifier.openModule(WatadModuleType.settings),
          ),
        ),
        const SizedBox(width: 8),
        Container(width: 1, height: 18, color: colors.border),
        const SizedBox(width: 8),
        const _UserProfileMenu(),
      ],
    );

    return Container(
      width: double.infinity,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border, width: 1)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 860) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [...brandAndDomains, domainStrip],
                    ),
                    const SizedBox(width: 12),
                    utilityCluster,
                  ],
                ),
              ),
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ...brandAndDomains,
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: domainStrip,
                ),
              ),
              const SizedBox(width: 12),
              utilityCluster,
            ],
          );
        },
      ),
    );
  }
}

class _NavQuickButton extends StatelessWidget {
  const _NavQuickButton({
    required this.label,
    required this.icon,
    required this.isActive,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isActive;
  final WatadSemanticPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: isActive ? palette.tintBg : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isActive ? palette.tintBorder : Colors.transparent,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isActive ? palette.primary : colors.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: isActive ? palette.primary : colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DomainHeaderButton extends StatefulWidget {
  const _DomainHeaderButton({
    super.key,
    required this.domain,
    required this.isActive,
    required this.onTap,
    required this.onHoverSwitch,
  });

  final NavDomain domain;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onHoverSwitch;

  @override
  State<_DomainHeaderButton> createState() => _DomainHeaderButtonState();
}

class _DomainHeaderButtonState extends State<_DomainHeaderButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final palette = widget.domain.tone.resolve(colors);

    return MouseRegion(
      onEnter: (_) {
        setState(() => _hovered = true);
        widget.onHoverSwitch();
      },
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          height: 26,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: widget.isActive
                ? palette.tintBg
                : (_hovered ? colors.surfaceHover : Colors.transparent),
            border: Border.all(
              color: widget.isActive ? palette.tintBorder : Colors.transparent,
              width: 1,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.domain.icon,
                size: 13,
                color: widget.isActive ? palette.primary : colors.textSecondary,
              ),
              const SizedBox(width: 5),
              Text(
                widget.domain.shortTitleAr,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: widget.isActive
                          ? palette.primary
                          : colors.textPrimary,
                      fontWeight:
                          widget.isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavIconBtn extends StatelessWidget {
  const _NavIconBtn({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: colors.panel,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: colors.border, width: 1),
        ),
        child: Icon(icon, size: 15, color: colors.textSecondary),
      ),
    );
  }
}

/// Anchored solid matte dropdown panel for Mode A (`dropdownMenu`).
class TopDropdownOverlay extends ConsumerWidget {
  const TopDropdownOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final navigationStyle =
        ref.watch(workspaceProvider.select((s) => s.navigationStyle));
    final domainId =
        ref.watch(workspaceProvider.select((s) => s.activeDropdownDomainId));
    if (navigationStyle != WatadNavigationStyle.dropdownMenu ||
        domainId == null) {
      return const SizedBox.shrink();
    }

    final domain = WatadNavigationRegistry.findDomainById(domainId);
    if (domain == null) return const SizedBox.shrink();

    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final notifier = ref.read(workspaceProvider.notifier);
    final palette = domain.tone.resolve(colors);

    return LayoutBuilder(
      builder: (context, constraints) {
        const panelWidth = 310.0;
        double leftPos = (constraints.maxWidth - panelWidth) / 2;

        final key = _domainButtonKeys[domainId];
        final renderObj = key?.currentContext?.findRenderObject();
        if (renderObj is RenderBox && renderObj.hasSize) {
          final topLeft = renderObj.localToGlobal(Offset.zero);
          final rightEdge = topLeft.dx + renderObj.size.width;
          // Align end-to-end in RTL and clamp within viewport
          leftPos = (rightEdge - panelWidth).clamp(
            8.0,
            math.max(8.0, constraints.maxWidth - panelWidth - 8.0),
          );
        }

        return Focus(
          autofocus: true,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape) {
              notifier.setActiveDropdownDomain(null);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => notifier.setActiveDropdownDomain(null),
                ),
              ),
              Positioned(
                top: 40,
                left: leftPos,
                width: panelWidth,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    constraints: BoxConstraints(
                      maxHeight: math.max(200, constraints.maxHeight - 56),
                    ),
                    decoration: BoxDecoration(
                      color: colors.panel,
                      border: Border.all(color: colors.borderStrong, width: 1),
                      borderRadius: BorderRadius.circular(spacing.borderRadius),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var g = 0; g < domain.groups.length; g++) ...[
                            if (g > 0)
                              Divider(
                                height: 10,
                                thickness: 1,
                                color: colors.border,
                              ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              child: Text(
                                domain.groups[g].titleAr,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      fontSize: 10,
                                      color: palette.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            for (final item in domain.groups[g].items)
                              _DropdownScreenRow(
                                item: item,
                                palette: palette,
                                onOpenTab: () => notifier.openNavScreen(item),
                                onOpenFloating: () => notifier.openNavScreen(
                                  item,
                                  openFloating: true,
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DropdownScreenRow extends StatefulWidget {
  const _DropdownScreenRow({
    required this.item,
    required this.palette,
    required this.onOpenTab,
    required this.onOpenFloating,
  });

  final NavScreenItem item;
  final WatadSemanticPalette palette;
  final VoidCallback onOpenTab;
  final VoidCallback onOpenFloating;

  @override
  State<_DropdownScreenRow> createState() => _DropdownScreenRowState();
}

class _DropdownScreenRowState extends State<_DropdownScreenRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: widget.onOpenTab,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          color: _hovered ? colors.surfaceHover : Colors.transparent,
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: widget.palette.tintBg,
                  border: Border.all(
                    color: widget.palette.tintBorder,
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(
                  widget.item.icon,
                  size: 13,
                  color: widget.palette.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.item.titleAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ),
              if (widget.item.isComingSoon) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.canvas,
                    border: Border.all(color: colors.borderStrong, width: 1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'قريباً',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontSize: 9.5,
                          color: colors.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
              if (_hovered)
                Tooltip(
                  message: 'فتح كنافذة عائمة',
                  child: InkWell(
                    onTap: widget.onOpenFloating,
                    borderRadius: BorderRadius.circular(3),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.open_in_new_outlined,
                        size: 13,
                        color: widget.palette.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Collapsible Enterprise Ribbon strip (`82px` height) for Mode B (`ribbon`).
class CollapsibleRibbonStrip extends ConsumerWidget {
  const CollapsibleRibbonStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final navigationStyle =
        ref.watch(workspaceProvider.select((s) => s.navigationStyle));
    final isRibbonExpanded =
        ref.watch(workspaceProvider.select((s) => s.isRibbonExpanded));
    final activeRibbonDomainId =
        ref.watch(workspaceProvider.select((s) => s.activeRibbonDomainId));
    final workspace = ref.read(workspaceProvider);
    if (navigationStyle != WatadNavigationStyle.ribbon || !isRibbonExpanded) {
      return const SizedBox.shrink();
    }

    final domain = WatadNavigationRegistry.findDomainById(
          activeRibbonDomainId ?? 'sales',
        ) ??
        WatadNavigationRegistry.domains.first;

    final colors = context.watadColors;
    final notifier = ref.read(workspaceProvider.notifier);
    final palette = domain.tone.resolve(colors);

    return Container(
      height: 82,
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(bottom: BorderSide(color: colors.border, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var g = 0; g < domain.groups.length; g++) ...[
                    if (g > 0)
                      Container(
                        width: 1,
                        margin: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        color: colors.border,
                      ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final item in domain.groups[g].items)
                              _RibbonTile(
                                item: item,
                                palette: palette,
                                onTap: () {
                                  final isAlt = HardwareKeyboard
                                      .instance.isAltPressed;
                                  notifier.openNavScreen(
                                    item,
                                    openFloating: isAlt,
                                  );
                                },
                                onSecondaryTap: () => notifier.openNavScreen(
                                  item,
                                  openFloating: true,
                                ),
                              ),
                          ],
                        ),
                        Text(
                          domain.groups[g].titleAr,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    fontSize: 10,
                                    color: colors.textMuted,
                                  ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Pin / Unpin toggle at end of ribbon
          Container(
            width: 34,
            decoration: BoxDecoration(
              border: BorderDirectional(
                start: BorderSide(color: colors.border, width: 1),
              ),
            ),
            child: Center(
              child: Tooltip(
                message: workspace.isRibbonPinned
                    ? 'إلغاء تثبيت الشريط (يطوى تلقائياً)'
                    : 'تثبيت الشريط مفتوحاً',
                child: InkWell(
                  onTap: notifier.toggleRibbonPinned,
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: workspace.isRibbonPinned
                          ? colors.accentSubtle
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Icon(
                      workspace.isRibbonPinned
                          ? Icons.push_pin
                          : Icons.push_pin_outlined,
                      size: 14,
                      color: workspace.isRibbonPinned
                          ? colors.accent
                          : colors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RibbonTile extends StatefulWidget {
  const _RibbonTile({
    required this.item,
    required this.palette,
    required this.onTap,
    required this.onSecondaryTap,
  });

  final NavScreenItem item;
  final WatadSemanticPalette palette;
  final VoidCallback onTap;
  final VoidCallback onSecondaryTap;

  @override
  State<_RibbonTile> createState() => _RibbonTileState();
}

class _RibbonTileState extends State<_RibbonTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;

    return Tooltip(
      message: '${widget.item.titleAr} (كليك يمين للفتح كنافذة عائمة)',
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onTap,
          onSecondaryTap: widget.onSecondaryTap,
          child: Container(
            width: 82,
            height: 54,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            decoration: BoxDecoration(
              color: _hovered ? colors.surfaceHover : Colors.transparent,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: _hovered ? colors.border : Colors.transparent,
                width: 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: widget.palette.tintBg,
                    border: Border.all(
                      color: widget.palette.tintBorder,
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(
                    widget.item.icon,
                    size: 14,
                    color: widget.palette.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.item.titleAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: colors.textPrimary,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UserProfileMenu extends ConsumerWidget {
  const _UserProfileMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);
    final authNotifier = ref.read(authControllerProvider.notifier);
    final user = auth.currentUser;
    if (user == null) return const SizedBox.shrink();

    final palette = user.role.palette(colors);

    return PopupMenuButton<String>(
      tooltip: 'حساب المستخدم (${user.fullName})',
      color: colors.panel,
      elevation: 0,
      offset: const Offset(0, 30),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.borderStrong, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      onSelected: (value) {
        if (value == 'lock') {
          authNotifier.lockSession();
        } else if (value == 'logout') {
          authNotifier.logout();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.fullName,
                style: textTheme.titleSmall?.copyWith(color: colors.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                '${user.employeeCode} • ${user.branchName} • ${user.terminalCode}',
                style: context.tabularStyle(
                  textTheme.labelSmall?.copyWith(color: colors.textMuted),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: palette.tintBg,
                  border: Border.all(color: palette.tintBorder, width: 1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  user.role.labelAr,
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: palette.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 8),
        PopupMenuItem<String>(
          value: 'lock',
          height: 34,
          child: Row(
            children: [
              Icon(Icons.lock_outline, size: 15, color: colors.textSecondary),
              const SizedBox(width: 8),
              Text(
                'قفل الشاشة (Ctrl+L)',
                style: textTheme.bodySmall?.copyWith(color: colors.textPrimary),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'logout',
          height: 34,
          child: Row(
            children: [
              Icon(Icons.logout_outlined, size: 15, color: colors.rose.primary),
              const SizedBox(width: 8),
              Text(
                'تسجيل الخروج',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.rose.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: colors.panel,
          border: Border.all(color: colors.border, width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.tintBg,
                border: Border.all(color: palette.tintBorder, width: 1),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                user.initials,
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 9,
                  color: palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              user.fullName,
              style: textTheme.labelSmall?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: palette.tintBg,
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                user.role.labelAr,
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 9,
                  color: palette.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
