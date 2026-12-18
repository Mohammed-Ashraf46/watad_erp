import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../partners/models/partner_models.dart';
import '../../../partners/providers/partner_groups_provider.dart';
import '../../../partners/providers/partners_provider.dart';
import '../../../products/models/product_models.dart';

enum _SupplierStatusFilter {
  all('الكل'),
  hasBalance('له رصيد مستحق'),
  activeTarget('تارجت نشط');

  const _SupplierStatusFilter(this.labelAr);
  final String labelAr;
}

enum _SupplierRoleFilter {
  all('الكل'),
  supplierOnly('مورد فقط'),
  both('مورد وعميل');

  const _SupplierRoleFilter(this.labelAr);
  final String labelAr;
}

/// High-speed keyboard-driven modal (`Right-Click` or Search Icon on
/// `WatadSupplierPickerField`) for searching suppliers by Name, Pure Numeric
/// Code, Group, Role, or Balance/Target status.
class SupplierAdvancedSearchDialog extends ConsumerStatefulWidget {
  const SupplierAdvancedSearchDialog({
    super.key,
    this.initialQuery = '',
  });

  final String initialQuery;

  static Future<WatadPartner?> show(
    BuildContext context, {
    String initialQuery = '',
  }) {
    return showDialog<WatadPartner>(
      context: context,
      builder: (_) => SupplierAdvancedSearchDialog(initialQuery: initialQuery),
    );
  }

  @override
  ConsumerState<SupplierAdvancedSearchDialog> createState() =>
      _SupplierAdvancedSearchDialogState();
}

class _SupplierAdvancedSearchDialogState
    extends ConsumerState<SupplierAdvancedSearchDialog> {
  late final TextEditingController _searchCtrl;
  final FocusNode _searchFocus = FocusNode();

  String? _selectedGroupId;
  _SupplierRoleFilter _roleFilter = _SupplierRoleFilter.all;
  _SupplierStatusFilter _statusFilter = _SupplierStatusFilter.all;
  int _highlightIndex = 0;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.initialQuery);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _searchCtrl.text.trim().isNotEmpty ||
      _selectedGroupId != null ||
      _roleFilter != _SupplierRoleFilter.all ||
      _statusFilter != _SupplierStatusFilter.all;

  void _resetFilters() {
    setState(() {
      _searchCtrl.clear();
      _selectedGroupId = null;
      _roleFilter = _SupplierRoleFilter.all;
      _statusFilter = _SupplierStatusFilter.all;
      _highlightIndex = 0;
    });
    _searchFocus.requestFocus();
  }

  List<WatadPartner> _filterSuppliers(List<WatadPartner> allPartners) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return allPartners.where((p) {
      if (!p.isActive || !p.isSupplier) return false;
      if (_selectedGroupId != null && p.supplierGroupId != _selectedGroupId) {
        return false;
      }
      switch (_roleFilter) {
        case _SupplierRoleFilter.all:
          break;
        case _SupplierRoleFilter.supplierOnly:
          if (p.role != PartnerRole.supplier) return false;
        case _SupplierRoleFilter.both:
          if (p.role != PartnerRole.both) return false;
      }
      switch (_statusFilter) {
        case _SupplierStatusFilter.all:
          break;
        case _SupplierStatusFilter.hasBalance:
          if (p.payableBalance <= 0.01) return false;
        case _SupplierStatusFilter.activeTarget:
          if (p.rebateAgreement.monthlyTarget <= 0) return false;
      }
      if (q.isEmpty) return true;
      return p.nameAr.toLowerCase().contains(q) ||
          p.code.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final partners = ref.watch(partnersProvider);
    final allGroups = ref.watch(partnerGroupsProvider);
    final supplierGroups = allGroups
        .where((g) => g.kind == PartnerGroupKind.supplierGroup && g.isActive)
        .toList();
    final groupNameById = {for (final g in supplierGroups) g.id: g.nameAr};

    final results = _filterSuppliers(partners);
    final safeHighlight =
        results.isEmpty ? 0 : _highlightIndex.clamp(0, results.length - 1);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () {
            if (results.isEmpty) return;
            setState(
              () => _highlightIndex = (safeHighlight + 1) % results.length,
            );
          },
          const SingleActivator(LogicalKeyboardKey.arrowUp): () {
            if (results.isEmpty) return;
            setState(
              () => _highlightIndex =
                  (safeHighlight - 1 + results.length) % results.length,
            );
          },
          const SingleActivator(LogicalKeyboardKey.enter): () {
            if (results.isEmpty) return;
            Navigator.of(context).pop(results[safeHighlight]);
          },
        },
        child: Dialog(
          backgroundColor: colors.panel,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: colors.borderStrong, width: 1),
          ),
          child: SizedBox(
            width: 820,
            height: 580,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(10),
                    ),
                    border: Border(
                      bottom: BorderSide(color: colors.border, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: colors.indigo.tintBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.indigo.tintBorder),
                        ),
                        child: Icon(
                          Icons.local_shipping_outlined,
                          size: 17,
                          color: colors.indigo.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'بحث متقدم عن الموردين',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colors.textPrimary,
                              ),
                            ),
                            Text(
                              'الاختصارات: ↑↓ للتنقل • Enter للاختيار • Esc للإغلاق',
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colors.indigo.tintBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.indigo.tintBorder),
                        ),
                        child: Text(
                          '${results.length} مورد',
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.indigo.primary,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'إغلاق (Esc)',
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),

                // Search & Filters (strictly watad_core fields, NO floating labels)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(
                    color: colors.canvas,
                    border: Border(
                      bottom: BorderSide(color: colors.border, width: 1),
                    ),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      SizedBox(
                        width: 260,
                        child: WatadTextField(
                          label: 'البحث بالاسم أو الكود',
                          controller: _searchCtrl,
                          focusNode: _searchFocus,
                          hintText: 'بحث باسم المورد أو الكود الرقمي...',
                          prefixIcon: const Icon(Icons.search, size: 17),
                          onChanged: (_) => setState(() => _highlightIndex = 0),
                          onSubmitted: (_) {
                            if (results.isNotEmpty) {
                              Navigator.of(context).pop(results[safeHighlight]);
                            }
                          },
                        ),
                      ),
                      SizedBox(
                        width: 185,
                        child: WatadDropdownField<String?>(
                          label: 'مجموعة الموردين',
                          value: supplierGroups
                                  .any((g) => g.id == _selectedGroupId)
                              ? _selectedGroupId
                              : null,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('كل المجموعات'),
                            ),
                            ...supplierGroups.map(
                              (g) => DropdownMenuItem<String?>(
                                value: g.id,
                                child: Text(
                                  g.nameAr,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() {
                            _selectedGroupId = v;
                            _highlightIndex = 0;
                          }),
                        ),
                      ),
                      SizedBox(
                        width: 145,
                        child: WatadDropdownField<_SupplierRoleFilter>(
                          label: 'نوع الشريك',
                          value: _roleFilter,
                          items: _SupplierRoleFilter.values
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r,
                                  child: Text(r.labelAr),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _roleFilter = v;
                                _highlightIndex = 0;
                              });
                            }
                          },
                        ),
                      ),
                      SizedBox(
                        width: 145,
                        child: WatadDropdownField<_SupplierStatusFilter>(
                          label: 'الحالة / الرصيد',
                          value: _statusFilter,
                          items: _SupplierStatusFilter.values
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s.labelAr),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _statusFilter = v;
                                _highlightIndex = 0;
                              });
                            }
                          },
                        ),
                      ),
                      if (_hasActiveFilters)
                        SizedBox(
                          height: 40,
                          child: OutlinedButton.icon(
                            onPressed: _resetFilters,
                            icon: const Icon(Icons.refresh, size: 15),
                            label: const Text('إعادة ضبط'),
                          ),
                        ),
                    ],
                  ),
                ),

                // Results List (RepaintBoundary + ListView.builder)
                Expanded(
                  child: results.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 38,
                                color: colors.textMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'لا توجد نتائج مطابقة لبحث الموردين',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RepaintBoundary(
                          child: ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: results.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final p = results[index];
                              final isHighlighted = index == safeHighlight;
                              final groupName = p.supplierGroupId != null
                                  ? groupNameById[p.supplierGroupId!]
                                  : null;
                              final repName = p.primaryContact?.name ?? '—';
                              final target = p.rebateAgreement.monthlyTarget;
                              final targetPct = target > 0
                                  ? ((p.performance.monthlyPurchases / target) *
                                          100)
                                      .clamp(0.0, 999.0)
                                  : null;

                              return Material(
                                color: isHighlighted
                                    ? colors.indigo.tintBg
                                    : colors.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: BorderSide(
                                    color: isHighlighted
                                        ? colors.indigo.primary
                                        : colors.border,
                                    width: isHighlighted ? 1.5 : 1,
                                  ),
                                ),
                                child: InkWell(
                                  onTap: () => Navigator.of(context).pop(p),
                                  onDoubleTap: () =>
                                      Navigator.of(context).pop(p),
                                  splashFactory: NoSplash.splashFactory,
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    child: Row(
                                      children: [
                                        // Pure numeric code pill
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.panel,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: colors.borderStrong,
                                            ),
                                          ),
                                          child: Text(
                                            p.code,
                                            style:
                                                textTheme.labelMedium?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: colors.textPrimary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Text(
                                                    p.nameAr,
                                                    style: textTheme.bodyMedium
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: colors.textPrimary,
                                                    ),
                                                  ),
                                                  if (groupName != null)
                                                    _MetaPill(
                                                      label: groupName,
                                                      palette: colors.blue,
                                                    ),
                                                  if (p.role ==
                                                      PartnerRole.both)
                                                    _MetaPill(
                                                      label: 'مورد وعميل',
                                                      palette: colors.teal,
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                'المندوب: $repName'
                                                '${targetPct != null ? " • تحقيق التارجت الشهري: ${targetPct.toStringAsFixed(0)}%" : ""}',
                                                style: textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: colors.textSecondary,
                                                  fontFeatures: const [
                                                    FontFeature
                                                        .tabularFigures(),
                                                  ],
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '${WatadProduct.formatNumber(p.payableBalance)} ج.م',
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                                color: p.payableBalance > 0
                                                    ? colors.amber.primary
                                                    : colors.textPrimary,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              'الرصيد المستحق',
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                color: colors.textMuted,
                                              ),
                                            ),
                                          ],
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, required this.palette});

  final String label;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: palette.tintBg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: palette.tintBorder),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: palette.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
