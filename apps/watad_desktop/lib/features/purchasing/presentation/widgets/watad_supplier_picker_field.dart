import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../partners/models/partner_models.dart';
import '../../../partners/providers/partners_provider.dart';
import '../../../products/models/product_models.dart';
import 'supplier_advanced_search_dialog.dart';

/// Unified Enterprise Supplier Picker (`F1` + Right-Click Advanced Search).
///
/// Uses a shared [TapRegion] across both the input box and the overlay dropdown
/// so clicking a supplier row ALWAYS selects on the very first click without
/// focus-loss race conditions.
class WatadSupplierPickerField extends ConsumerStatefulWidget {
  const WatadSupplierPickerField({
    super.key,
    required this.selectedSupplierId,
    this.initialDisplayText,
    this.label = 'المورد',
    this.isRequired = true,
    this.readOnly = false,
    this.focusNode,
    this.errorText,
    required this.onSupplierSelected,
    this.onCleared,
  });

  final String? selectedSupplierId;
  final String? initialDisplayText;
  final String label;
  final bool isRequired;
  final bool readOnly;
  final FocusNode? focusNode;
  final String? errorText;
  final ValueChanged<WatadPartner> onSupplierSelected;
  final VoidCallback? onCleared;

  @override
  ConsumerState<WatadSupplierPickerField> createState() =>
      _WatadSupplierPickerFieldState();
}

class _WatadSupplierPickerFieldState
    extends ConsumerState<WatadSupplierPickerField> {
  final TextEditingController _ctrl = TextEditingController();
  late final FocusNode _focusNode;
  late final bool _ownsFocusNode;
  final LayerLink _layerLink = LayerLink();
  final Object _tapRegionGroupId = Object();

  OverlayEntry? _overlayEntry;
  int _highlightIdx = 0;

  @override
  void initState() {
    super.initState();
    _ownsFocusNode = widget.focusNode == null;
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChanged);
    _syncDisplayFromSelection();
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus && !widget.readOnly && mounted) {
      _openOverlay();
    }
  }

  @override
  void didUpdateWidget(covariant WatadSupplierPickerField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedSupplierId != widget.selectedSupplierId ||
        oldWidget.initialDisplayText != widget.initialDisplayText) {
      _syncDisplayFromSelection();
    }
    if (widget.readOnly && _overlayEntry != null) {
      _closeOverlay();
    }
  }

  void _syncDisplayFromSelection() {
    if (widget.selectedSupplierId == null ||
        widget.selectedSupplierId!.isEmpty) {
      if (widget.initialDisplayText != null &&
          widget.initialDisplayText!.isNotEmpty) {
        _ctrl.text = widget.initialDisplayText!;
      } else {
        _ctrl.clear();
      }
      return;
    }
    final partners = ref.read(partnersProvider);
    for (final p in partners) {
      if (p.id == widget.selectedSupplierId) {
        _ctrl.text = p.nameAr;
        return;
      }
    }
    if (widget.initialDisplayText != null) {
      _ctrl.text = widget.initialDisplayText!;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _closeOverlay();
    _ctrl.dispose();
    if (_ownsFocusNode) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  List<WatadPartner> _matchingSuppliers(List<WatadPartner> partners) {
    final q = _ctrl.text.trim().toLowerCase();
    // If the text matches the currently selected supplier exactly, show all
    // active suppliers so clicking the field still lets the user switch.
    String? currentName;
    if (widget.selectedSupplierId != null) {
      for (final p in partners) {
        if (p.id == widget.selectedSupplierId) {
          currentName = p.nameAr.trim().toLowerCase();
          break;
        }
      }
    }
    final filterQuery =
        (currentName != null && q == currentName) ? '' : q;

    return partners
        .where((p) {
          if (!p.isActive || !p.isSupplier) return false;
          if (filterQuery.isEmpty) return true;
          return p.nameAr.toLowerCase().contains(filterQuery) ||
              p.code.toLowerCase().contains(filterQuery);
        })
        .take(10)
        .toList();
  }

  void _selectSupplier(WatadPartner sup) {
    _closeOverlay();
    _ctrl.text = sup.nameAr;
    _highlightIdx = 0;
    widget.onSupplierSelected(sup);
  }

  void _openOverlay() {
    if (widget.readOnly || !mounted) return;
    if (_overlayEntry != null) {
      _overlayEntry!.markNeedsBuild();
      return;
    }
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    _overlayEntry = OverlayEntry(
      builder: (overlayCtx) {
        final colors = context.watadColors;
        final textTheme = Theme.of(context).textTheme;
        final partners = ref.read(partnersProvider);
        final matches = _matchingSuppliers(partners);
        final safeIdx =
            matches.isEmpty ? 0 : _highlightIdx.clamp(0, matches.length - 1);

        final renderBox = context.findRenderObject() as RenderBox?;
        final width = renderBox != null && renderBox.hasSize
            ? renderBox.size.width
            : 320.0;

        return Positioned(
          width: width,
          child: CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 4),
            child: TapRegion(
              groupId: _tapRegionGroupId,
              child: Material(
                color: colors.panel,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: colors.borderStrong, width: 1),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: matches.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            'لا يوجد مورد مطابق',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          shrinkWrap: true,
                          itemCount: matches.length,
                          separatorBuilder: (_, _) =>
                              Divider(height: 1, color: colors.border),
                          itemBuilder: (_, idx) {
                            final sup = matches[idx];
                            final isHighlighted = idx == safeIdx;
                            final isSelected =
                                sup.id == widget.selectedSupplierId;

                            return Listener(
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (_) => _selectSupplier(sup),
                              child: InkWell(
                                onTap: () => _selectSupplier(sup),
                                splashFactory: NoSplash.splashFactory,
                                child: Container(
                                  color: isHighlighted || isSelected
                                      ? colors.indigo.tintBg
                                      : Colors.transparent,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.surface,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          border:
                                              Border.all(color: colors.border),
                                        ),
                                        child: Text(
                                          sup.code,
                                          style:
                                              textTheme.labelSmall?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: colors.textPrimary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          sup.nameAr,
                                          style: textTheme.bodySmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: colors.textPrimary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${WatadProduct.formatNumber(sup.payableBalance)} ج.م',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colors.textSecondary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(_overlayEntry!);
  }

  void _closeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  Future<void> _openAdvancedSearch() async {
    if (widget.readOnly) return;
    _closeOverlay();
    final picked = await SupplierAdvancedSearchDialog.show(context);
    if (picked != null && mounted) {
      _selectSupplier(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final borderColor = hasError ? colors.rose.primary : colors.border;
    final focusedColor = hasError ? colors.rose.primary : colors.accent;

    return TapRegion(
      groupId: _tapRegionGroupId,
      onTapOutside: (_) => _closeOverlay(),
      child: CompositedTransformTarget(
        link: _layerLink,
        child: WatadLabeledField(
          label: widget.label,
          isRequired: widget.isRequired,
          errorText: widget.errorText,
          child: Listener(
            onPointerDown: (event) {
              if (event.buttons == kSecondaryMouseButton && !widget.readOnly) {
                _openAdvancedSearch();
              }
            },
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () {
                  if (widget.readOnly) return;
                  final matches =
                      _matchingSuppliers(ref.read(partnersProvider));
                  if (matches.isEmpty) return;
                  if (_overlayEntry == null) {
                    _openOverlay();
                  } else {
                    _highlightIdx = (_highlightIdx + 1) % matches.length;
                    _overlayEntry?.markNeedsBuild();
                  }
                },
                const SingleActivator(LogicalKeyboardKey.arrowUp): () {
                  if (widget.readOnly || _overlayEntry == null) return;
                  final matches =
                      _matchingSuppliers(ref.read(partnersProvider));
                  if (matches.isEmpty) return;
                  _highlightIdx =
                      (_highlightIdx - 1 + matches.length) % matches.length;
                  _overlayEntry?.markNeedsBuild();
                },
                const SingleActivator(LogicalKeyboardKey.escape): _closeOverlay,
              },
              child: SizedBox(
                height: spacing.controlHeight + 4,
                child: TextField(
                  controller: _ctrl,
                  focusNode: _focusNode,
                  readOnly: widget.readOnly,
                  contextMenuBuilder: (_, _) => const SizedBox.shrink(),
                  onTap: () {
                    if (!widget.readOnly) {
                      _openOverlay();
                    }
                  },
                  onChanged: (_) {
                    _highlightIdx = 0;
                    _openOverlay();
                  },
                  onSubmitted: (_) {
                    if (widget.readOnly) return;
                    final matches =
                        _matchingSuppliers(ref.read(partnersProvider));
                    if (matches.isNotEmpty) {
                      final idx = _highlightIdx.clamp(0, matches.length - 1);
                      _selectSupplier(matches[idx]);
                    }
                  },
                  textAlignVertical: TextAlignVertical.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: widget.readOnly
                        ? colors.textSecondary
                        : colors.textPrimary,
                    height: 1.35,
                  ),
                  decoration: InputDecoration(
                    hintText: 'اسم المورد أو الكود...',
                    filled: true,
                    fillColor: widget.readOnly ? colors.panel : colors.surface,
                    isDense: false,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    hintStyle: textTheme.bodySmall?.copyWith(
                      color: colors.textMuted,
                      height: 1.35,
                    ),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!widget.readOnly && _ctrl.text.isNotEmpty)
                          IconButton(
                            onPressed: () {
                              _ctrl.clear();
                              _highlightIdx = 0;
                              widget.onCleared?.call();
                              _focusNode.requestFocus();
                              _openOverlay();
                            },
                            tooltip: 'مسح المورد',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 26,
                              minHeight: 26,
                            ),
                            icon: Icon(
                              Icons.close,
                              size: 14,
                              color: colors.textMuted,
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.panel,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: colors.border),
                          ),
                          child: Text(
                            'F1',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colors.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        IconButton(
                          onPressed:
                              widget.readOnly ? null : _openAdvancedSearch,
                          tooltip: 'كليك يمين للبحث المتقدم عن الموردين',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          icon: Icon(
                            Icons.manage_search_rounded,
                            size: 17,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(spacing.borderRadius),
                      borderSide: BorderSide(color: borderColor, width: 1),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(spacing.borderRadius),
                      borderSide: BorderSide(color: borderColor, width: 1),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(spacing.borderRadius),
                      borderSide: BorderSide(color: focusedColor, width: 1.5),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
