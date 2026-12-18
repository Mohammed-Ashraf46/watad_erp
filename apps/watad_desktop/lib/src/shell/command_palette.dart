import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../features/workspace/navigation_registry.dart';
import '../workspace/workspace_notifier.dart';

class _PaletteEntry {
  const _PaletteEntry({
    required this.id,
    required this.titleAr,
    required this.subtitleEn,
    required this.category,
    required this.icon,
    required this.palette,
    required this.searchTokens,
    required this.onOpen,
    this.onFloat,
    this.onNewInstance,
    this.isComingSoon = false,
  });

  final String id;
  final String titleAr;
  final String subtitleEn;
  final String category;
  final IconData icon;
  final WatadSemanticPalette? palette;
  final List<String> searchTokens;
  final VoidCallback onOpen;
  final VoidCallback? onFloat;
  final VoidCallback? onNewInstance;
  final bool isComingSoon;

  bool get isScreen => onFloat != null;
}

/// Deduplicated `Ctrl+K` Command Palette:
/// - Every screen from [WatadNavigationRegistry] appears exactly ONCE.
/// - Empty query shows ONLY compact Recent / Quick Access screens (max 6).
/// - Supports `Enter` (open), `Alt+Enter` (float), `Shift+Enter` (new tab).
class CommandPaletteOverlay extends ConsumerStatefulWidget {
  const CommandPaletteOverlay({super.key});

  @override
  ConsumerState<CommandPaletteOverlay> createState() =>
      _CommandPaletteOverlayState();
}

class _CommandPaletteOverlayState extends ConsumerState<CommandPaletteOverlay> {
  final TextEditingController _queryController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _queryController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  _PaletteEntry _entryForScreen(NavScreenItem screen, WatadColors colors) {
    final workspace = ref.read(workspaceProvider.notifier);
    final isPos = screen.id == 'pos_cashier' || screen.entersZenMode;
    return _PaletteEntry(
      id: 'screen_${screen.id}',
      titleAr: screen.titleAr,
      subtitleEn: screen.titleEn,
      category: screen.domainTitleAr,
      icon: screen.icon,
      palette: screen.tone.resolve(colors),
      searchTokens: [
        screen.titleAr,
        screen.titleEn,
        screen.domainTitleAr,
        ...screen.keywords,
      ],
      onOpen: () => workspace.openNavScreen(screen),
      isComingSoon: screen.isComingSoon,
      onFloat: isPos
          ? null
          : () => workspace.openNavScreen(screen, openFloating: true),
      onNewInstance: isPos
          ? null
          : () => workspace.openNavScreen(screen, forceNewInstance: true),
    );
  }

  List<_PaletteEntry> _buildEntries(WatadColors colors, String query) {
    final workspaceState = ref.read(workspaceProvider);
    final workspace = ref.read(workspaceProvider.notifier);
    final theme = ref.read(themeControllerProvider.notifier);

    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) {
      // Clean empty state: compact Recent / Quick Access only (max 6)
      final recent = <_PaletteEntry>[];
      for (final id in workspaceState.recentScreenIds) {
        final screen = WatadNavigationRegistry.findById(id);
        if (screen != null) {
          recent.add(_entryForScreen(screen, colors));
        }
        if (recent.length >= 6) break;
      }
      return recent;
    }

    final all = <_PaletteEntry>[
      // Every screen appears ONCE
      for (final screen in WatadNavigationRegistry.allScreens)
        _entryForScreen(screen, colors),
      // Compact Workspace / Theme / Density commands
      _PaletteEntry(
        id: 'cmd_new_po',
        titleAr: 'أمر شراء جديد',
        subtitleEn: 'New Purchase Order',
        category: 'المشتريات والموردين',
        icon: Icons.add_shopping_cart_outlined,
        palette: colors.indigo,
        searchTokens: ['new po', 'purchase order', 'أمر شراء جديد', 'طلبية جديدة'],
        onOpen: () => workspace.openPurchaseOrderEditorTab(),
      ),
      _PaletteEntry(
        id: 'cmd_new_pi',
        titleAr: 'فاتورة شراء جديدة',
        subtitleEn: 'New Purchase Invoice',
        category: 'المشتريات والموردين',
        icon: Icons.receipt_long_outlined,
        palette: colors.indigo,
        searchTokens: [
          'new pi',
          'purchase invoice',
          'فاتورة شراء جديدة',
          'استلام بضاعة',
        ],
        onOpen: () => workspace.openPurchaseInvoiceEditorTab(),
      ),
      _PaletteEntry(
        id: 'cmd_new_pr',
        titleAr: 'مرتجع مورد جديد',
        subtitleEn: 'New Supplier Purchase Return',
        category: 'المشتريات والموردين',
        icon: Icons.assignment_return_outlined,
        palette: colors.amber,
        searchTokens: [
          'new return',
          'purchase return',
          'supplier return',
          'مرتجع مورد جديد',
          'مرتجعات الموردين',
        ],
        onOpen: () => workspace.openPurchaseReturnEditorTab(),
      ),
      _PaletteEntry(
        id: 'cmd_new_grn',
        titleAr: 'سند توريد جديد',
        subtitleEn: 'New Goods Receipt Note (GRN)',
        category: 'المخزون والأصناف',
        icon: Icons.inventory_2_outlined,
        palette: colors.teal,
        searchTokens: [
          'new grn',
          'goods receipt',
          'سند توريد جديد',
          'استلام مخزني',
        ],
        onOpen: () => workspace.openGoodsReceiptEditorTab(),
      ),
      _PaletteEntry(
        id: 'cmd_nav_style',
        titleAr: 'تبديل نمط القائمة (قوائم / شريط)',
        subtitleEn: 'Toggle Navigation Style',
        category: 'مساحة العمل',
        icon: Icons.menu_open_outlined,
        palette: colors.blue,
        searchTokens: ['navigation', 'ribbon', 'dropdown', 'قوائم', 'شريط'],
        onOpen: () {
          workspace.toggleNavigationStyle();
          workspace.closeCommandPalette();
        },
      ),
      _PaletteEntry(
        id: 'cmd_dock_all',
        titleAr: 'إعادة جميع النوافذ العائمة للتبويبات',
        subtitleEn: 'Dock All Floating Windows',
        category: 'مساحة العمل',
        icon: Icons.layers_clear_outlined,
        palette: colors.indigo,
        searchTokens: ['dock', 'windows', 'إعادة', 'النوافذ'],
        onOpen: workspace.dockAllWindows,
      ),
      for (final mode in WatadThemeMode.values)
        _PaletteEntry(
          id: 'cmd_theme_${mode.name}',
          titleAr: 'المظهر: ${mode.labelAr}',
          subtitleEn: 'Theme: ${mode.labelEn}',
          category: 'المظهر',
          icon: Icons.palette_outlined,
          palette: colors.teal,
          searchTokens: ['theme', 'dark', 'light', 'مظهر', mode.labelAr, mode.labelEn],
          onOpen: () {
            theme.setThemeMode(mode);
            workspace.closeCommandPalette();
          },
        ),
      for (final density in WatadDensity.values)
        _PaletteEntry(
          id: 'cmd_density_${density.name}',
          titleAr: 'الكثافة: ${density.labelAr}',
          subtitleEn: 'Density: ${density.labelEn}',
          category: 'الكثافة',
          icon: Icons.view_compact_outlined,
          palette: colors.amber,
          searchTokens: ['density', 'compact', 'touch', 'كثافة', density.labelAr, density.labelEn],
          onOpen: () {
            theme.setDensity(density);
            workspace.closeCommandPalette();
          },
        ),
    ];

    bool fuzzyMatch(String text, String pattern) {
      if (text.contains(pattern)) return true;
      var pIdx = 0;
      for (var i = 0; i < text.length && pIdx < pattern.length; i++) {
        if (text.codeUnitAt(i) == pattern.codeUnitAt(pIdx)) {
          pIdx++;
        }
      }
      return pIdx == pattern.length;
    }

    return all.where((entry) {
      final combined =
          '${entry.titleAr} ${entry.subtitleEn} ${entry.category} ${entry.searchTokens.join(' ')}'
              .toLowerCase();
      return fuzzyMatch(combined, trimmed);
    }).toList();
  }

  KeyEventResult _handleKeyEvent(
    FocusNode node,
    KeyEvent event,
    WatadColors colors,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final entries = _buildEntries(colors, _queryController.text);
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape) {
      ref.read(workspaceProvider.notifier).closeCommandPalette();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowDown) {
      if (entries.isNotEmpty) {
        setState(() {
          _selectedIndex = (_selectedIndex + 1) % entries.length;
        });
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowUp) {
      if (entries.isNotEmpty) {
        setState(() {
          _selectedIndex =
              (_selectedIndex - 1 + entries.length) % entries.length;
        });
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.enter) {
      if (entries.isNotEmpty) {
        final safeIdx = _selectedIndex.clamp(0, entries.length - 1);
        final item = entries[safeIdx];
        final isAlt = HardwareKeyboard.instance.isAltPressed;
        final isShift = HardwareKeyboard.instance.isShiftPressed;
        if (isAlt && item.onFloat != null) {
          item.onFloat!();
        } else if (isShift && item.onNewInstance != null) {
          item.onNewInstance!();
        } else {
          item.onOpen();
        }
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final query = _queryController.text;
    final entries = _buildEntries(colors, query);
    final safeSelected =
        entries.isEmpty ? 0 : _selectedIndex.clamp(0, entries.length - 1);

    return GestureDetector(
      onTap: () => ref.read(workspaceProvider.notifier).closeCommandPalette(),
      child: Container(
        color: colors.scrim,
        alignment: Alignment.topCenter,
        padding: const EdgeInsets.only(top: 72, left: 16, right: 16),
        child: GestureDetector(
          onTap: () {},
          child: Focus(
            onKeyEvent: (node, event) => _handleKeyEvent(node, event, colors),
            child: Container(
              width: 600,
              constraints: const BoxConstraints(maxHeight: 440),
              decoration: BoxDecoration(
                color: colors.panel,
                border: Border.all(color: colors.borderStrong, width: 1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Search Input
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: colors.border, width: 1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search, size: 18, color: colors.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _queryController,
                            focusNode: _searchFocusNode,
                            onChanged: (_) =>
                                setState(() => _selectedIndex = 0),
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: colors.textPrimary),
                            decoration: InputDecoration(
                              hintText: 'ابحث عن شاشة أو أمر... (Ctrl+K)',
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintStyle: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: colors.textMuted),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            border: Border.all(color: colors.border, width: 1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'ESC',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: colors.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (query.trim().isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                      child: Text(
                        'الأخيرة / الوصول السريع',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colors.textMuted,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  // Results
                  Flexible(
                    child: entries.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'لا توجد نتائج مطابقة',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colors.textMuted),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: entries.length,
                            itemBuilder: (context, index) {
                              final item = entries[index];
                              final isSelected = index == safeSelected;
                              return _PaletteResultRow(
                                entry: item,
                                isSelected: isSelected,
                                onHover: () {
                                  if (_selectedIndex != index) {
                                    setState(() => _selectedIndex = index);
                                  }
                                },
                              );
                            },
                          ),
                  ),
                  // Shortcut helper footer
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border(
                        top: BorderSide(color: colors.border, width: 1),
                      ),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(7),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Enter فتح • Alt+Enter نافذة عائمة • Shift+Enter نسخة جديدة • Esc إغلاق',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                Theme.of(context).textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      color: colors.textMuted,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaletteResultRow extends StatefulWidget {
  const _PaletteResultRow({
    required this.entry,
    required this.isSelected,
    required this.onHover,
  });

  final _PaletteEntry entry;
  final bool isSelected;
  final VoidCallback onHover;

  @override
  State<_PaletteResultRow> createState() => _PaletteResultRowState();
}

class _PaletteResultRowState extends State<_PaletteResultRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final showActions =
        widget.entry.isScreen && (_hovered || widget.isSelected);
    final palette = widget.entry.palette;

    return MouseRegion(
      onEnter: (_) {
        setState(() => _hovered = true);
        widget.onHover();
      },
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: widget.entry.onOpen,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          color: widget.isSelected ? colors.accentSubtle : Colors.transparent,
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: palette?.tintBg ?? colors.surface,
                  border: Border.all(
                    color: palette?.tintBorder ?? colors.border,
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(
                  widget.entry.icon,
                  size: 13,
                  color: palette?.primary ?? colors.textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.entry.titleAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: widget.isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                ),
              ),
              if (widget.entry.isComingSoon) ...[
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
                const SizedBox(width: 6),
              ],
              if (showActions) ...[
                Tooltip(
                  message: 'فتح كنافذة عائمة (Alt+Enter)',
                  child: InkWell(
                    onTap: widget.entry.onFloat,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.open_in_new_outlined,
                        size: 14,
                        color: colors.accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Tooltip(
                  message: 'فتح نسخة جديدة (Shift+Enter)',
                  child: InkWell(
                    onTap: widget.entry.onNewInstance,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.add_box_outlined,
                        size: 14,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ] else ...[
                Text(
                  widget.entry.subtitleEn,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: colors.textMuted),
                ),
                const SizedBox(width: 10),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.border, width: 1),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  widget.entry.category,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: colors.textSecondary,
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
