import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../workspace/workspace_models.dart';
import '../workspace/workspace_notifier.dart';

typedef MdiContentBuilder = Widget Function(WorkspaceTabItem tab);

enum WindowSnapSide { left, right, top }

/// Renders all active floating MDI windows sorted by `zIndex`, an isolated
/// edge-snap preview overlay, and a compact minimized-windows restore tray.
class MdiWindowLayer extends ConsumerStatefulWidget {
  const MdiWindowLayer({
    super.key,
    required this.contentBuilder,
  });

  final MdiContentBuilder contentBuilder;

  @override
  ConsumerState<MdiWindowLayer> createState() => _MdiWindowLayerState();
}

class _MdiWindowLayerState extends ConsumerState<MdiWindowLayer> {
  final ValueNotifier<WindowSnapSide?> _snapPreview =
      ValueNotifier<WindowSnapSide?>(null);

  @override
  void dispose() {
    _snapPreview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final floating = ref.watch(
      workspaceProvider.select((s) => s.floatingTabs),
    );
    final minimized = ref.watch(
      workspaceProvider.select((s) => s.minimizedTabs),
    );
    final topId = ref.watch(
      workspaceProvider.select((s) => s.topFloatingTabId),
    );
    final activeTabId = ref.watch(
      workspaceProvider.select((s) => s.activeTabId),
    );
    final viewportSize = ref.watch(
      workspaceProvider.select((s) => s.viewportSize),
    );

    if (floating.isEmpty && minimized.isEmpty) {
      return const SizedBox.shrink();
    }

    final notifier = ref.read(workspaceProvider.notifier);
    final colors = context.watadColors;

    return Stack(
      fit: StackFit.expand,
      children: [
        for (final tab in floating)
          _MdiWindowFrame(
            key: ValueKey('floating_${tab.id}'),
            tab: tab,
            isFocused: tab.id == topId && activeTabId == tab.id,
            viewportSize: viewportSize,
            contentKey: notifier.keyForTab(tab.id),
            snapPreviewNotifier: _snapPreview,
            child: widget.contentBuilder(tab),
          ),
        // Isolated edge-snap preview overlay — never rebuilds windows
        ValueListenableBuilder<WindowSnapSide?>(
          valueListenable: _snapPreview,
          builder: (context, side, _) {
            if (side == null) return const SizedBox.shrink();
            final Rect previewRect = switch (side) {
              WindowSnapSide.left => Rect.fromLTWH(
                  6,
                  6,
                  math.max(200, viewportSize.width / 2 - 10),
                  math.max(200, viewportSize.height - 12),
                ),
              WindowSnapSide.right => Rect.fromLTWH(
                  viewportSize.width / 2 + 4,
                  6,
                  math.max(200, viewportSize.width / 2 - 10),
                  math.max(200, viewportSize.height - 12),
                ),
              WindowSnapSide.top => Rect.fromLTWH(
                  6,
                  6,
                  math.max(200, viewportSize.width - 12),
                  math.max(200, viewportSize.height - 12),
                ),
            };
            return Positioned(
              left: previewRect.left,
              top: previewRect.top,
              width: previewRect.width,
              height: previewRect.height,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.10),
                      border: Border.all(color: colors.accent, width: 1.5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        if (minimized.isNotEmpty)
          Positioned(
            bottom: 12,
            left: 16,
            child: RepaintBoundary(
              child: _MinimizedWindowsTray(
                minimized: minimized,
                onRestore: notifier.bringToFront,
                onDock: notifier.dockTab,
              ),
            ),
          ),
      ],
    );
  }
}

class _MdiWindowFrame extends ConsumerStatefulWidget {
  const _MdiWindowFrame({
    super.key,
    required this.tab,
    required this.isFocused,
    required this.viewportSize,
    required this.contentKey,
    required this.snapPreviewNotifier,
    required this.child,
  });

  final WorkspaceTabItem tab;
  final bool isFocused;
  final Size viewportSize;
  final GlobalKey contentKey;
  final ValueNotifier<WindowSnapSide?> snapPreviewNotifier;
  final Widget child;

  @override
  ConsumerState<_MdiWindowFrame> createState() => _MdiWindowFrameState();
}

class _MdiWindowFrameState extends ConsumerState<_MdiWindowFrame> {
  static const double _titleBarHeight = 34;
  static const double _resizeHandleSize = 6;
  static const double _minWidth = 420;
  static const double _minHeight = 300;
  static const double _snapThreshold = 8;

  late final ValueNotifier<Rect> _rectNotifier;
  bool _isInteracting = false;

  Rect _resolveExternalRect() {
    if (widget.tab.isMaximized) {
      return Rect.fromLTWH(
        0,
        0,
        widget.viewportSize.width,
        widget.viewportSize.height,
      );
    }
    return widget.tab.floatingRect ?? const Rect.fromLTWH(32, 24, 820, 540);
  }

  @override
  void initState() {
    super.initState();
    _rectNotifier = ValueNotifier<Rect>(_resolveExternalRect());
  }

  @override
  void didUpdateWidget(covariant _MdiWindowFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    final maxChanged = widget.tab.isMaximized != oldWidget.tab.isMaximized;
    final rectChanged = widget.tab.floatingRect != oldWidget.tab.floatingRect;
    final vpChanged = widget.viewportSize != oldWidget.viewportSize;
    if (maxChanged || (!_isInteracting && (rectChanged || vpChanged))) {
      if (maxChanged) _isInteracting = false;
      final external = _resolveExternalRect();
      if (_rectNotifier.value != external) {
        _rectNotifier.value = external;
      }
    }
  }

  @override
  void dispose() {
    _rectNotifier.dispose();
    super.dispose();
  }

  Rect _clampPosition(Rect rect) {
    final vp = widget.viewportSize;
    final maxW = math.max(_minWidth, vp.width);
    final maxH = math.max(_minHeight, vp.height);
    final width = rect.width.clamp(_minWidth, maxW);
    final height = rect.height.clamp(_minHeight, maxH);
    final maxLeft = math.max(0.0, vp.width - width);
    final maxTop = math.max(0.0, vp.height - height);
    final left = rect.left.clamp(0.0, maxLeft);
    final top = rect.top.clamp(0.0, maxTop);
    return Rect.fromLTWH(left, top, width, height);
  }

  Rect _clampResize(Rect candidate) {
    final vp = widget.viewportSize;
    var left = candidate.left.clamp(0.0, vp.width - _minWidth);
    var top = candidate.top.clamp(0.0, vp.height - _minHeight);
    var right = candidate.right.clamp(left + _minWidth, vp.width);
    var bottom = candidate.bottom.clamp(top + _minHeight, vp.height);
    if (right - left < _minWidth) {
      right = math.min(vp.width, left + _minWidth);
      left = math.max(0.0, right - _minWidth);
    }
    if (bottom - top < _minHeight) {
      bottom = math.min(vp.height, top + _minHeight);
      top = math.max(0.0, bottom - _minHeight);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  void _beginInteraction() {
    _isInteracting = true;
    if (!widget.isFocused) {
      ref.read(workspaceProvider.notifier).bringToFront(widget.tab.id);
    }
  }

  void _onDragUpdate(Offset delta, Offset globalPosition) {
    if (widget.tab.isMaximized) return;
    // Physical screen coordinates: delta.dx adds directly to left, delta.dy to top.
    final next = _clampPosition(_rectNotifier.value.shift(delta));
    _rectNotifier.value = next;

    // Edge-snap detection
    final vp = widget.viewportSize;
    if (next.top <= _snapThreshold && delta.dy < 0) {
      widget.snapPreviewNotifier.value = WindowSnapSide.top;
    } else if (next.left <= _snapThreshold) {
      widget.snapPreviewNotifier.value = WindowSnapSide.left;
    } else if (next.right >= vp.width - _snapThreshold) {
      widget.snapPreviewNotifier.value = WindowSnapSide.right;
    } else {
      widget.snapPreviewNotifier.value = null;
    }
  }

  void _commitDragEnd() {
    _isInteracting = false;
    final snap = widget.snapPreviewNotifier.value;
    widget.snapPreviewNotifier.value = null;

    final notifier = ref.read(workspaceProvider.notifier);
    if (snap == WindowSnapSide.top) {
      if (!widget.tab.isMaximized) {
        notifier.toggleMaximize(widget.tab.id);
      }
      return;
    }
    if (snap == WindowSnapSide.left) {
      final vp = widget.viewportSize;
      final snapped = Rect.fromLTWH(
        0,
        0,
        math.max(_minWidth, vp.width / 2),
        math.max(_minHeight, vp.height),
      );
      _rectNotifier.value = snapped;
      notifier.updateWindowRect(widget.tab.id, snapped);
      return;
    }
    if (snap == WindowSnapSide.right) {
      final vp = widget.viewportSize;
      final halfW = math.max(_minWidth, vp.width / 2);
      final snapped = Rect.fromLTWH(
        math.max(0, vp.width - halfW),
        0,
        halfW,
        math.max(_minHeight, vp.height),
      );
      _rectNotifier.value = snapped;
      notifier.updateWindowRect(widget.tab.id, snapped);
      return;
    }

    notifier.updateWindowRect(widget.tab.id, _rectNotifier.value);
  }

  void _onResizeUpdate(Rect Function(Rect current) transform) {
    if (widget.tab.isMaximized) return;
    _rectNotifier.value = _clampResize(transform(_rectNotifier.value));
  }

  void _commitResizeEnd() {
    _isInteracting = false;
    ref
        .read(workspaceProvider.notifier)
        .updateWindowRect(widget.tab.id, _rectNotifier.value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final notifier = ref.read(workspaceProvider.notifier);
    final tab = widget.tab;
    final isFocused = widget.isFocused;

    final borderRadius = tab.isMaximized
        ? BorderRadius.zero
        : BorderRadius.circular(spacing.borderRadius);

    // Built once per frame outside ValueListenableBuilder so dragging/resizing
    // never rebuilds or repaints the inner screen widget.
    final frameChild = Listener(
      onPointerDown: (_) {
        if (!isFocused) {
          notifier.bringToFront(tab.id);
        }
      },
      child: Stack(
        children: [
          // Window Body
          Container(
            decoration: BoxDecoration(
              color: isFocused ? colors.surface : colors.canvas,
              borderRadius: borderRadius,
              border: Border.all(
                color: isFocused ? colors.accent : colors.borderStrong,
                width: isFocused ? 1.5 : 1.0,
              ),
            ),
            child: ClipRRect(
              borderRadius: tab.isMaximized
                  ? BorderRadius.zero
                  : BorderRadius.circular(spacing.borderRadius - 1),
              child: Column(
                children: [
                  _WindowTitleBar(
                    tab: tab,
                    isFocused: isFocused,
                    height: _titleBarHeight,
                    onDragStart: _beginInteraction,
                    onDragUpdate: _onDragUpdate,
                    onDragEnd: _commitDragEnd,
                    onDoubleTap: () => notifier.toggleMaximize(tab.id),
                    onDock: () => notifier.dockTab(tab.id),
                    onMinimize: () => notifier.toggleMinimize(tab.id),
                    onMaximize: () => notifier.toggleMaximize(tab.id),
                    onClose:
                        tab.isPinned ? null : () => notifier.closeTab(tab.id),
                  ),
                  Expanded(
                    child: RepaintBoundary(
                      child: KeyedSubtree(
                        key: widget.contentKey,
                        child: widget.child,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Edge & Corner Resize Handles (disabled when maximized)
          if (!tab.isMaximized) ...[
            // Top edge
            _ResizeHandle(
              top: 0,
              left: _resizeHandleSize,
              right: _resizeHandleSize,
              height: _resizeHandleSize,
              cursor: SystemMouseCursors.resizeUpDown,
              onPanStart: _beginInteraction,
              onPanUpdate: (d) => _onResizeUpdate(
                (r) => Rect.fromLTRB(r.left, r.top + d.delta.dy, r.right, r.bottom),
              ),
              onPanEnd: _commitResizeEnd,
            ),
            // Bottom edge
            _ResizeHandle(
              bottom: 0,
              left: _resizeHandleSize,
              right: _resizeHandleSize,
              height: _resizeHandleSize,
              cursor: SystemMouseCursors.resizeUpDown,
              onPanStart: _beginInteraction,
              onPanUpdate: (d) => _onResizeUpdate(
                (r) => Rect.fromLTRB(r.left, r.top, r.right, r.bottom + d.delta.dy),
              ),
              onPanEnd: _commitResizeEnd,
            ),
            // Left edge
            _ResizeHandle(
              left: 0,
              top: _resizeHandleSize,
              bottom: _resizeHandleSize,
              width: _resizeHandleSize,
              cursor: SystemMouseCursors.resizeLeftRight,
              onPanStart: _beginInteraction,
              onPanUpdate: (d) => _onResizeUpdate(
                (r) => Rect.fromLTRB(r.left + d.delta.dx, r.top, r.right, r.bottom),
              ),
              onPanEnd: _commitResizeEnd,
            ),
            // Right edge
            _ResizeHandle(
              right: 0,
              top: _resizeHandleSize,
              bottom: _resizeHandleSize,
              width: _resizeHandleSize,
              cursor: SystemMouseCursors.resizeLeftRight,
              onPanStart: _beginInteraction,
              onPanUpdate: (d) => _onResizeUpdate(
                (r) => Rect.fromLTRB(r.left, r.top, r.right + d.delta.dx, r.bottom),
              ),
              onPanEnd: _commitResizeEnd,
            ),
            // Top-Left corner
            _ResizeHandle(
              left: 0,
              top: 0,
              width: _resizeHandleSize * 2,
              height: _resizeHandleSize * 2,
              cursor: SystemMouseCursors.resizeUpLeftDownRight,
              onPanStart: _beginInteraction,
              onPanUpdate: (d) => _onResizeUpdate(
                (r) => Rect.fromLTRB(
                  r.left + d.delta.dx,
                  r.top + d.delta.dy,
                  r.right,
                  r.bottom,
                ),
              ),
              onPanEnd: _commitResizeEnd,
            ),
            // Top-Right corner
            _ResizeHandle(
              right: 0,
              top: 0,
              width: _resizeHandleSize * 2,
              height: _resizeHandleSize * 2,
              cursor: SystemMouseCursors.resizeUpRightDownLeft,
              onPanStart: _beginInteraction,
              onPanUpdate: (d) => _onResizeUpdate(
                (r) => Rect.fromLTRB(
                  r.left,
                  r.top + d.delta.dy,
                  r.right + d.delta.dx,
                  r.bottom,
                ),
              ),
              onPanEnd: _commitResizeEnd,
            ),
            // Bottom-Left corner
            _ResizeHandle(
              left: 0,
              bottom: 0,
              width: _resizeHandleSize * 2,
              height: _resizeHandleSize * 2,
              cursor: SystemMouseCursors.resizeUpRightDownLeft,
              onPanStart: _beginInteraction,
              onPanUpdate: (d) => _onResizeUpdate(
                (r) => Rect.fromLTRB(
                  r.left + d.delta.dx,
                  r.top,
                  r.right,
                  r.bottom + d.delta.dy,
                ),
              ),
              onPanEnd: _commitResizeEnd,
            ),
            // Bottom-Right corner
            _ResizeHandle(
              right: 0,
              bottom: 0,
              width: _resizeHandleSize * 2,
              height: _resizeHandleSize * 2,
              cursor: SystemMouseCursors.resizeUpLeftDownRight,
              onPanStart: _beginInteraction,
              onPanUpdate: (d) => _onResizeUpdate(
                (r) => Rect.fromLTRB(
                  r.left,
                  r.top,
                  r.right + d.delta.dx,
                  r.bottom + d.delta.dy,
                ),
              ),
              onPanEnd: _commitResizeEnd,
            ),
          ],
        ],
      ),
    );

    return ValueListenableBuilder<Rect>(
      valueListenable: _rectNotifier,
      child: frameChild,
      builder: (context, rect, child) {
        return Positioned(
          left: rect.left,
          top: rect.top,
          width: rect.width,
          height: rect.height,
          child: child!,
        );
      },
    );
  }
}

class _WindowTitleBar extends StatelessWidget {
  const _WindowTitleBar({
    required this.tab,
    required this.isFocused,
    required this.height,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDoubleTap,
    required this.onDock,
    required this.onMinimize,
    required this.onMaximize,
    this.onClose,
  });

  final WorkspaceTabItem tab;
  final bool isFocused;
  final double height;
  final VoidCallback onDragStart;
  final void Function(Offset delta, Offset globalPosition) onDragUpdate;
  final VoidCallback onDragEnd;
  final VoidCallback onDoubleTap;
  final VoidCallback onDock;
  final VoidCallback onMinimize;
  final VoidCallback onMaximize;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;

    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: isFocused ? colors.panel : colors.tableHeader,
        border: Border(
          bottom: BorderSide(color: colors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Drag + double-tap area isolated from control buttons (0ms button clicks)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) {
                if (!tab.isMaximized) onDragStart();
              },
              onPanUpdate: (details) {
                if (!tab.isMaximized) {
                  onDragUpdate(details.delta, details.globalPosition);
                }
              },
              onPanEnd: (_) {
                if (!tab.isMaximized) onDragEnd();
              },
              onPanCancel: () {
                if (!tab.isMaximized) onDragEnd();
              },
              onDoubleTap: onDoubleTap,
              child: SizedBox(
                height: height,
                child: Row(
                  children: [
                    Icon(
                      tab.moduleType.icon,
                      size: 14,
                      color: isFocused ? colors.accent : colors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tab.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: isFocused
                                  ? colors.textPrimary
                                  : colors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _TitleBarAction(
                icon: Icons.tab_outlined,
                tooltip: 'إعادة إلى شريط التبويبات',
                colors: colors,
                onTap: onDock,
              ),
              const SizedBox(width: 2),
              _TitleBarAction(
                icon: Icons.minimize_outlined,
                tooltip: 'تصغير',
                colors: colors,
                onTap: onMinimize,
              ),
              const SizedBox(width: 2),
              _TitleBarAction(
                icon: tab.isMaximized
                    ? Icons.filter_none_outlined
                    : Icons.crop_square_outlined,
                tooltip: tab.isMaximized ? 'استعادة الحجم' : 'تكبير',
                colors: colors,
                onTap: onMaximize,
              ),
              if (onClose != null) ...[
                const SizedBox(width: 2),
                _TitleBarAction(
                  icon: Icons.close,
                  tooltip: 'إغلاق',
                  colors: colors,
                  isDanger: true,
                  onTap: onClose!,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _TitleBarAction extends StatelessWidget {
  const _TitleBarAction({
    required this.icon,
    required this.tooltip,
    required this.colors,
    required this.onTap,
    this.isDanger = false,
  });

  final IconData icon;
  final String tooltip;
  final WatadColors colors;
  final VoidCallback onTap;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          width: 24,
          height: 24,
          child: Icon(
            icon,
            size: 14,
            color: colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _ResizeHandle extends StatelessWidget {
  const _ResizeHandle({
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
    required this.cursor,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
  });

  final double? left;
  final double? top;
  final double? right;
  final double? bottom;
  final double? width;
  final double? height;
  final MouseCursor cursor;
  final VoidCallback onPanStart;
  final GestureDragUpdateCallback onPanUpdate;
  final VoidCallback onPanEnd;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      width: width,
      height: height,
      child: MouseRegion(
        cursor: cursor,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: (_) => onPanStart(),
          onPanUpdate: onPanUpdate,
          onPanEnd: (_) => onPanEnd(),
          onPanCancel: onPanEnd,
        ),
      ),
    );
  }
}

class _MinimizedWindowsTray extends StatelessWidget {
  const _MinimizedWindowsTray({
    required this.minimized,
    required this.onRestore,
    required this.onDock,
  });

  final List<WorkspaceTabItem> minimized;
  final ValueChanged<String> onRestore;
  final ValueChanged<String> onDock;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.borderStrong, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final tab in minimized)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: InkWell(
                onTap: () => onRestore(tab.id),
                onSecondaryTap: () => onDock(tab.id),
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.border, width: 1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(tab.moduleType.icon, size: 13, color: colors.accent),
                      const SizedBox(width: 6),
                      Text(
                        tab.title,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.textPrimary,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
