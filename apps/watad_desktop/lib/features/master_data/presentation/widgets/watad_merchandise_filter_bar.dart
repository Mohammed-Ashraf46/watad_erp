import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../providers/categories_provider.dart';

/// Immutable 3-level merchandise filter selection (`القطاع -> القسم -> المجموعة`).
@immutable
class MerchandiseFilterSelection {
  const MerchandiseFilterSelection({
    this.sectorId,
    this.departmentId,
    this.groupId,
  });

  final String? sectorId;
  final String? departmentId;
  final String? groupId;

  bool get isEmpty =>
      sectorId == null && departmentId == null && groupId == null;

  MerchandiseFilterSelection clear() => const MerchandiseFilterSelection();
}

/// Reusable 3-level cascading filter bar (`القطاع`, `القسم`, `المجموعة`)
/// with automatic upward auto-fill and subtree roll-up support.
class WatadMerchandiseFilterBar extends ConsumerWidget {
  const WatadMerchandiseFilterBar({
    super.key,
    required this.selection,
    required this.onChanged,
    this.compact = false,
    this.showLabels = false,
    this.itemWidthOverride,
  });

  final MerchandiseFilterSelection selection;
  final ValueChanged<MerchandiseFilterSelection> onChanged;
  final bool compact;
  final bool showLabels;
  final double? itemWidthOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resolver = ref.watch(merchandiseHierarchyProvider);
    final sectors = resolver.sectors();
    final departments = resolver.departmentsFor(selection.sectorId);
    final groups = resolver.groupsFor(
      sectorId: selection.sectorId,
      departmentId: selection.departmentId,
    );

    final validSector = sectors.any((s) => s.id == selection.sectorId)
        ? selection.sectorId
        : null;
    final validDept = departments.any((d) => d.id == selection.departmentId)
        ? selection.departmentId
        : null;
    final validGroup = groups.any((g) => g.id == selection.groupId)
        ? selection.groupId
        : null;

    final itemWidth = itemWidthOverride ?? (showLabels ? 150.0 : (compact ? 155.0 : 175.0));
    final boxHeight = showLabels ? 36.0 : (compact ? 34.0 : 36.0);

    Widget wrapWithLabel(String label, Widget drop) {
      if (!showLabels) return drop;
      return SizedBox(
        width: itemWidth,
        child: WatadLabeledField(
          label: label,
          child: drop,
        ),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment:
          showLabels ? WrapCrossAlignment.end : WrapCrossAlignment.center,
      children: [
        wrapWithLabel(
          'القطاع',
          _FilterDrop<String?>(
            width: itemWidth,
            height: boxHeight,
            value: validSector,
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(showLabels ? 'الكل' : 'القطاع: الكل'),
              ),
              for (final s in sectors)
                DropdownMenuItem<String?>(
                  value: s.id,
                  child: Text(
                    '${s.code} ${s.nameAr}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (val) {
              onChanged(
                MerchandiseFilterSelection(
                  sectorId: val,
                  departmentId: null,
                  groupId: null,
                ),
              );
            },
          ),
        ),
        wrapWithLabel(
          'القسم',
          _FilterDrop<String?>(
            width: itemWidth,
            height: boxHeight,
            value: validDept,
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(showLabels ? 'الكل' : 'القسم: الكل'),
              ),
              for (final d in departments)
                DropdownMenuItem<String?>(
                  value: d.id,
                  child: Text(
                    '${d.code} ${d.nameAr}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (val) {
              if (val == null) {
                onChanged(
                  MerchandiseFilterSelection(
                    sectorId: validSector,
                    departmentId: null,
                    groupId: null,
                  ),
                );
                return;
              }
              final path = resolver.resolvePath(val);
              onChanged(
                MerchandiseFilterSelection(
                  sectorId: path.sector?.id ?? validSector,
                  departmentId: val,
                  groupId: null,
                ),
              );
            },
          ),
        ),
        wrapWithLabel(
          'المجموعة',
          _FilterDrop<String?>(
            width: itemWidth,
            height: boxHeight,
            value: validGroup,
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(showLabels ? 'الكل' : 'المجموعة: الكل'),
              ),
              for (final g in groups)
                DropdownMenuItem<String?>(
                  value: g.id,
                  child: Text(
                    '${g.code} ${g.nameAr}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (val) {
              if (val == null) {
                onChanged(
                  MerchandiseFilterSelection(
                    sectorId: validSector,
                    departmentId: validDept,
                    groupId: null,
                  ),
                );
                return;
              }
              final path = resolver.resolvePath(val);
              onChanged(
                MerchandiseFilterSelection(
                  sectorId: path.sector?.id ?? validSector,
                  departmentId: path.department?.id ?? validDept,
                  groupId: val,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FilterDrop<T> extends StatelessWidget {
  const _FilterDrop({
    required this.width,
    required this.height,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final double width;
  final double height;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          dropdownColor: colors.panel,
          elevation: 0,
          icon: Icon(
            Icons.keyboard_arrow_down,
            size: 16,
            color: colors.textSecondary,
          ),
          style: context.tabularStyle(
            textTheme.labelSmall?.copyWith(color: colors.textPrimary),
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
