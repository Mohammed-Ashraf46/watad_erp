import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../workspace/watad_module.dart';
import '../workspace/workspace_notifier.dart';

/// Auto-hide solid matte bottom dock for quick module launching.
///
/// Reveals cleanly (`120ms`) when hovered near the bottom edge or when pinned.
class BottomDock extends ConsumerStatefulWidget {
  const BottomDock({super.key});

  @override
  ConsumerState<BottomDock> createState() => _BottomDockState();
}

class _BottomDockState extends ConsumerState<BottomDock> {
  bool _edgeHovered = false;
  bool _dockHovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final isDockPinned =
        ref.watch(workspaceProvider.select((s) => s.isDockPinned));
    final activeModule =
        ref.watch(workspaceProvider.select((s) => s.activeTab?.moduleType));
    final notifier = ref.read(workspaceProvider.notifier);
    final isVisible = isDockPinned || _edgeHovered || _dockHovered;

    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        // Invisible bottom-edge hover trigger strip
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 14,
          child: MouseRegion(
            opaque: false,
            onEnter: (_) => setState(() => _edgeHovered = true),
            onExit: (_) => setState(() => _edgeHovered = false),
          ),
        ),
        // Auto-hide matte dock
        AnimatedPositioned(
          duration: const Duration(milliseconds: 85),
          curve: Curves.easeOut,
          bottom: isVisible ? 10 : -56,
          child: MouseRegion(
            onEnter: (_) => setState(() => _dockHovered = true),
            onExit: (_) => setState(() => _dockHovered = false),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: colors.panel,
                border: Border.all(color: colors.borderStrong, width: 1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final module in WatadModuleType.values)
                    _DockModuleButton(
                      module: module,
                      isActive: activeModule == module,
                      colors: colors,
                      onTap: () => notifier.openModule(module),
                    ),
                  Container(
                    width: 1,
                    height: 22,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    color: colors.border,
                  ),
                  Tooltip(
                    message: isDockPinned
                        ? 'إلغاء تثبيت الشريط السفلي'
                        : 'تثبيت الشريط السفلي',
                    child: InkWell(
                      onTap: notifier.toggleDockPinned,
                      borderRadius: BorderRadius.circular(5),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: isDockPinned
                              ? colors.accentSubtle
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Icon(
                          isDockPinned
                              ? Icons.push_pin
                              : Icons.push_pin_outlined,
                          size: 15,
                          color: isDockPinned
                              ? colors.accent
                              : colors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DockModuleButton extends StatefulWidget {
  const _DockModuleButton({
    required this.module,
    required this.isActive,
    required this.colors,
    required this.onTap,
  });

  final WatadModuleType module;
  final bool isActive;
  final WatadColors colors;
  final VoidCallback onTap;

  @override
  State<_DockModuleButton> createState() => _DockModuleButtonState();
}

class _DockModuleButtonState extends State<_DockModuleButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return Tooltip(
      message: '${widget.module.labelAr} (${widget.module.labelEn})',
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: widget.isActive
                  ? c.accentSubtle
                  : (_hovered ? c.surfaceHover : Colors.transparent),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: widget.isActive
                    ? c.accent.withAlpha(110)
                    : Colors.transparent,
                width: 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  widget.module.icon,
                  size: 18,
                  color: widget.isActive
                      ? c.accent
                      : (_hovered ? c.textPrimary : c.textSecondary),
                ),
                const SizedBox(height: 2),
                Container(
                  width: widget.isActive ? 10 : 0,
                  height: 2,
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(1),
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
