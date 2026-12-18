import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../workspace/workspace_models.dart';
import '../workspace/workspace_notifier.dart';

/// Clean docked tab strip (no `+` button; supports drag-to-float, right-click
/// context menu, and close button).
class TopTabBar extends ConsumerWidget {
  const TopTabBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final dockedTabs = ref.watch(workspaceProvider.select((s) => s.dockedTabs));
    final activeTabId =
        ref.watch(workspaceProvider.select((s) => s.activeTabId));
    final notifier = ref.read(workspaceProvider.notifier);

    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(
          bottom: BorderSide(color: colors.border, width: 1),
        ),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        itemCount: dockedTabs.length,
        itemBuilder: (context, index) {
          final tab = dockedTabs[index];
          final isActive = tab.id == activeTabId;
          return _TabItem(
            tab: tab,
            isActive: isActive,
            colors: colors,
            onSelect: () => notifier.activateTab(tab.id),
            onFloat: () => notifier.floatTab(tab.id),
            onClose: tab.isPinned ? null : () => notifier.closeTab(tab.id),
            onNewInstance: () => notifier.openModule(
              tab.moduleType,
              forceNewInstance: true,
            ),
            onCloseOthers: () => notifier.closeOtherTabs(tab.id),
          );
        },
      ),
    );
  }
}

class _TabItem extends StatefulWidget {
  const _TabItem({
    required this.tab,
    required this.isActive,
    required this.colors,
    required this.onSelect,
    required this.onFloat,
    required this.onNewInstance,
    required this.onCloseOthers,
    this.onClose,
  });

  final WorkspaceTabItem tab;
  final bool isActive;
  final WatadColors colors;
  final VoidCallback onSelect;
  final VoidCallback onFloat;
  final VoidCallback onNewInstance;
  final VoidCallback onCloseOthers;
  final VoidCallback? onClose;

  @override
  State<_TabItem> createState() => _TabItemState();
}

class _TabItemState extends State<_TabItem> {
  bool _hovered = false;
  double _dragDistance = 0;

  Future<void> _showContextMenu(BuildContext context, Offset globalPos) async {
    final colors = widget.colors;
    final selected = await showMenu<String>(
      context: context,
      color: colors.panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.borderStrong, width: 1),
        borderRadius: BorderRadius.circular(6),
      ),
      position: RelativeRect.fromLTRB(
        globalPos.dx,
        globalPos.dy,
        globalPos.dx + 1,
        globalPos.dy + 1,
      ),
      items: [
        const PopupMenuItem(
          value: 'new_instance',
          height: 32,
          child: Text('فتح نسخة جديدة'),
        ),
        const PopupMenuItem(
          value: 'float',
          height: 32,
          child: Text('فصل كنافذة عائمة'),
        ),
        if (widget.onClose != null)
          const PopupMenuItem(
            value: 'close',
            height: 32,
            child: Text('إغلاق التبويب'),
          ),
        const PopupMenuItem(
          value: 'close_others',
          height: 32,
          child: Text('إغلاق التبويبات الأخرى'),
        ),
      ],
    );

    if (!mounted) return;
    switch (selected) {
      case 'new_instance':
        widget.onNewInstance();
      case 'float':
        widget.onFloat();
      case 'close':
        widget.onClose?.call();
      case 'close_others':
        widget.onCloseOthers();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final bg = widget.isActive
        ? c.surface
        : (_hovered ? c.surfaceHover : Colors.transparent);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: Container(
        constraints: const BoxConstraints(minWidth: 110, maxWidth: 230),
        margin: const EdgeInsets.only(top: 4, left: 2, right: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          border: widget.isActive
              ? Border.all(color: c.border, width: 1)
              : null,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
          child: Column(
            children: [
              Container(
                height: 2,
                color: widget.isActive ? c.accent : Colors.transparent,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Tab select / drag-to-float area isolated from Float & Close buttons
                      Flexible(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: widget.onSelect,
                          onSecondaryTapDown: (details) =>
                              _showContextMenu(context, details.globalPosition),
                          onVerticalDragStart: (_) => _dragDistance = 0,
                          onVerticalDragUpdate: (details) {
                            _dragDistance += details.delta.dy.abs();
                            if (_dragDistance > 28) {
                              _dragDistance = 0;
                              widget.onFloat();
                            }
                          },
                          child: SizedBox(
                            height: double.infinity,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  widget.tab.moduleType.icon,
                                  size: 14,
                                  color: widget.isActive
                                      ? c.accent
                                      : c.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    widget.tab.title,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: widget.isActive
                                              ? c.textPrimary
                                              : c.textSecondary,
                                          fontWeight: widget.isActive
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_hovered || widget.isActive)
                            Tooltip(
                              message: 'فصل كنافذة عائمة',
                              child: InkWell(
                                onTap: widget.onFloat,
                                borderRadius: BorderRadius.circular(3),
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: Icon(
                                    Icons.open_in_new_outlined,
                                    size: 12,
                                    color: c.textMuted,
                                  ),
                                ),
                              ),
                            ),
                          if (widget.onClose != null) ...[
                            if (_hovered || widget.isActive)
                              const SizedBox(width: 2),
                            InkWell(
                              onTap: widget.onClose,
                              borderRadius: BorderRadius.circular(3),
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: Icon(
                                  Icons.close,
                                  size: 12,
                                  color: _hovered || widget.isActive
                                      ? c.textSecondary
                                      : c.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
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
