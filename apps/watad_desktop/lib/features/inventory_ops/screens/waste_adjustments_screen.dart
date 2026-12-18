import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../reports/models/watad_report_date_range.dart';
import '../../reports/presentation/widgets/watad_compact_date_range_fields.dart';
import '../../reports/presentation/widgets/watad_report_chrome.dart';
import '../models/inventory_ops_models.dart';
import '../providers/inventory_ops_providers.dart';
import '../presentation/widgets/waste_adjustment_quick_peek_drawer.dart';

/// Full-bleed Register Screen for Waste & Damage Stock Adjustments (`WST...`).
class WasteAdjustmentsScreen extends ConsumerStatefulWidget {
  const WasteAdjustmentsScreen({super.key});

  @override
  ConsumerState<WasteAdjustmentsScreen> createState() =>
      _WasteAdjustmentsScreenState();
}

class _WasteAdjustmentsScreenState
    extends ConsumerState<WasteAdjustmentsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  DateTime? _startDate;
  DateTime? _endDate;
  String? _warehouseId;
  WasteReason? _reasonFilter;
  WasteAdjustmentStatus? _statusFilter;
  String? _peekId;

  @override
  void dispose() {
    _toast.dismiss();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _fmtQty(double v) => v % 1 == 0
      ? WatadProduct.formatNumber(v, decimals: 0)
      : WatadProduct.formatNumber(v, decimals: 2);

  bool get _hasActiveFilters =>
      _searchCtrl.text.trim().isNotEmpty ||
      _startDate != null ||
      _endDate != null ||
      _warehouseId != null ||
      _reasonFilter != null ||
      _statusFilter != null;

  void _resetFilters() {
    setState(() {
      _searchCtrl.clear();
      _startDate = null;
      _endDate = null;
      _warehouseId = null;
      _reasonFilter = null;
      _statusFilter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final adjustments = ref.watch(wasteAdjustmentsProvider);
    final warehouses = ref.watch(warehousesProvider);
    final notifier = ref.read(wasteAdjustmentsProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = adjustments.where((w) {
      if (!WatadReportDateRangeHelper.matchesDateRange(
        w.adjustmentDate,
        startDate: _startDate,
        endDate: _endDate,
      )) {
        return false;
      }
      if (_warehouseId != null && w.warehouseId != _warehouseId) {
        return false;
      }
      if (_reasonFilter != null &&
          w.defaultReason != _reasonFilter &&
          !w.lines.any((l) => l.reason == _reasonFilter)) {
        return false;
      }
      if (_statusFilter != null && w.status != _statusFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final hit = w.code.toLowerCase().contains(q) ||
            w.warehouseName.toLowerCase().contains(q) ||
            w.defaultReason.arabicLabel.toLowerCase().contains(q) ||
            (w.notes ?? '').toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList(growable: false);

    final postedDocs = adjustments
        .where((w) => w.status == WasteAdjustmentStatus.posted)
        .toList();
    final totalWastedQty = postedDocs.fold<double>(0.0, (s, w) => s + w.totalQty);
    final totalCostLoss =
        postedDocs.fold<double>(0.0, (s, w) => s + w.totalCostLoss);

    WasteAdjustment? peekDoc;
    if (_peekId != null) {
      for (final w in adjustments) {
        if (w.id == _peekId) {
          peekDoc = w;
          break;
        }
      }
    }

    return Stack(
      children: [
        SizedBox.expand(
          child: Material(
            color: colors.canvas,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Header Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(bottom: BorderSide(color: colors.border)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: colors.rose.tintBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.rose.tintBorder),
                        ),
                        child: Icon(
                          Icons.delete_sweep_outlined,
                          size: 17,
                          color: colors.rose.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'تسويات الهالك والتالف',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () =>
                            workspace.openWasteAdjustmentEditorTab(),
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.rose.primary,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('تسوية هالك جديدة'),
                      ),
                    ],
                  ),
                ),

                // 2. Responsive 4-Card KPI Strip
                WatadReportKpiStrip(
                  items: [
                    WatadReportKpiItem(
                      label: 'إجمالي التسويات',
                      value: '${adjustments.length}',
                      palette: colors.blue,
                      icon: Icons.assignment_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'تسويات معتمدة',
                      value: '${postedDocs.length}',
                      palette: colors.emerald,
                      icon: Icons.check_circle_outline,
                    ),
                    WatadReportKpiItem(
                      label: 'إجمالي الوحدات المهدورة',
                      value: _fmtQty(totalWastedQty),
                      palette: colors.amber,
                      icon: Icons.inventory_2_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'إجمالي خسارة التكلفة',
                      value: '${WatadProduct.formatNumber(totalCostLoss)} ج.م',
                      palette: colors.rose,
                      icon: Icons.trending_down_outlined,
                    ),
                  ],
                ),

                // 3. Compact 36px-Aligned Filter Bar
                WatadReportFilterBar(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      SizedBox(
                        width: 210,
                        child: WatadTextField(
                          label: 'بحث',
                          controller: _searchCtrl,
                          hintText: 'كود WST، المخزن، السبب...',
                          prefixIcon: const Icon(Icons.search, size: 15),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.close, size: 14),
                                )
                              : null,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      WatadCompactDateRangeFields(
                        startLabel: 'من تاريخ',
                        endLabel: 'إلى تاريخ',
                        startDate: _startDate,
                        endDate: _endDate,
                        fieldWidth: 142,
                        toastController: _toast,
                        onChanged: (s, e) => setState(() {
                          _startDate = s;
                          _endDate = e;
                        }),
                      ),
                      SizedBox(
                        width: 158,
                        child: WatadDropdownField<String?>(
                          label: 'المخزن',
                          value: warehouses.any((w) => w.id == _warehouseId)
                              ? _warehouseId
                              : null,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('كل المخازن'),
                            ),
                            for (final w in warehouses)
                              DropdownMenuItem<String?>(
                                value: w.id,
                                child: Text(
                                  w.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() => _warehouseId = v),
                        ),
                      ),
                      SizedBox(
                        width: 168,
                        child: WatadDropdownField<WasteReason?>(
                          label: 'السبب',
                          value: _reasonFilter,
                          items: [
                            const DropdownMenuItem<WasteReason?>(
                              value: null,
                              child: Text('كل الأسباب'),
                            ),
                            for (final r in WasteReason.values)
                              DropdownMenuItem<WasteReason?>(
                                value: r,
                                child: Text(
                                  r.arabicLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() => _reasonFilter = v),
                        ),
                      ),
                      SizedBox(
                        width: 142,
                        child: WatadDropdownField<WasteAdjustmentStatus?>(
                          label: 'الحالة',
                          value: _statusFilter,
                          items: [
                            const DropdownMenuItem<WasteAdjustmentStatus?>(
                              value: null,
                              child: Text('كل الحالات'),
                            ),
                            for (final s in WasteAdjustmentStatus.values)
                              DropdownMenuItem<WasteAdjustmentStatus?>(
                                value: s,
                                child: Text(s.labelAr),
                              ),
                          ],
                          onChanged: (v) => setState(() => _statusFilter = v),
                        ),
                      ),
                      if (_hasActiveFilters)
                        SizedBox(
                          height: 36,
                          child: OutlinedButton.icon(
                            onPressed: _resetFilters,
                            icon: const Icon(Icons.refresh, size: 15),
                            label: const Text('إعادة ضبط'),
                          ),
                        ),
                    ],
                  ),
                ),

                // 4. Expanded Data Table inside RepaintBoundary
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.border),
                      ),
                      child: filtered.isEmpty
                          ? Center(
                              child: Text(
                                'لا توجد تسويات هالك مطابقة للفلاتر الحالية.',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            )
                          : LayoutBuilder(
                              builder: (_, cons) => SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: math.max(cons.maxWidth, 920.0),
                                  height: cons.maxHeight,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                Container(
                                  height: 38,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.panel,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: colors.borderStrong,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      _hdrCell(context, 'الكود', 120),
                                      _hdrCell(context, 'التاريخ', 96),
                                      Expanded(
                                        child: _hdrText(
                                          context,
                                          'المخزن والسبب',
                                        ),
                                      ),
                                      _hdrCell(context, 'الأصناف', 70),
                                      _hdrCell(context, 'الكمية', 76),
                                      _hdrCell(context, 'خسارة التكلفة', 126),
                                      _hdrCell(context, 'الحالة', 112),
                                      _hdrCell(context, 'إجراءات', 148),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: RepaintBoundary(
                                    child: ListView.separated(
                                      itemCount: filtered.length,
                                      separatorBuilder: (_, _) =>
                                          Divider(height: 1, color: colors.border),
                                      itemBuilder: (_, idx) {
                                        final doc = filtered[idx];
                                        final isDraft = doc.status ==
                                            WasteAdjustmentStatus.draft;
                                        return InkWell(
                                          onTap: () =>
                                              setState(() => _peekId = doc.id),
                                          splashFactory: NoSplash.splashFactory,
                                          child: Container(
                                            height: 46,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            color: _peekId == doc.id
                                                ? colors.rose.tintBg
                                                : null,
                                            child: Row(
                                              children: [
                                                SizedBox(
                                                  width: 120,
                                                  child: Text(
                                                    doc.code,
                                                    style: context.tabularStyle(
                                                      textTheme.labelMedium
                                                          ?.copyWith(
                                                        color:
                                                            colors.rose.primary,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 96,
                                                  child: Text(
                                                    _fmtDate(
                                                        doc.adjustmentDate),
                                                    style: context.tabularStyle(
                                                      textTheme.bodySmall,
                                                    ),
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.center,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        doc.warehouseName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                      Text(
                                                        doc.defaultReason
                                                            .arabicLabel,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                          fontSize: 10,
                                                          color:
                                                              colors.textMuted,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 70,
                                                  child: Text(
                                                    '${doc.totalLines}',
                                                    style: context.tabularStyle(
                                                      textTheme.bodySmall,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 76,
                                                  child: Text(
                                                    _fmtQty(doc.totalQty),
                                                    style: context.tabularStyle(
                                                      textTheme.bodySmall
                                                          ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 126,
                                                  child: Text(
                                                    '${WatadProduct.formatNumber(doc.totalCostLoss)} ج.م',
                                                    style: context.tabularStyle(
                                                      textTheme.bodySmall
                                                          ?.copyWith(
                                                        color:
                                                            colors.rose.primary,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 112,
                                                  child: Align(
                                                    alignment:
                                                        AlignmentDirectional
                                                            .centerStart,
                                                    child: _WasteStatusChip(
                                                      status: doc.status,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 148,
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.end,
                                                    children: [
                                                      _compactActionBtn(
                                                        tooltip: 'معاينة سريعة',
                                                        icon: Icons
                                                            .visibility_outlined,
                                                        onPressed: () =>
                                                            setState(
                                                          () =>
                                                              _peekId = doc.id,
                                                        ),
                                                      ),
                                                      _compactActionBtn(
                                                        tooltip: isDraft
                                                            ? 'تعديل المسودة'
                                                            : 'فتح المستند',
                                                        icon: isDraft
                                                            ? Icons
                                                                .edit_outlined
                                                            : Icons.open_in_new,
                                                        onPressed: () => workspace
                                                            .openWasteAdjustmentEditorTab(
                                                          adjustmentId: doc.id,
                                                          titleOverride:
                                                              'هالك ${doc.code}',
                                                        ),
                                                      ),
                                                      _compactActionBtn(
                                                        tooltip: 'نسخ',
                                                        icon: Icons
                                                            .copy_outlined,
                                                        onPressed: () {
                                                          final dup = notifier
                                                              .duplicateDocument(
                                                            doc.id,
                                                          );
                                                          if (dup != null) {
                                                            _toast.show(
                                                              context,
                                                              message:
                                                                  'تم نسخ مسودة ${dup.code}',
                                                              tone: WatadToastTone
                                                                  .success,
                                                            );
                                                          }
                                                        },
                                                      ),
                                                      _compactActionBtn(
                                                        tooltip: 'سجل المراجعة',
                                                        icon: Icons
                                                            .history_outlined,
                                                        onPressed: () =>
                                                            showWatadAuditTimelineDrawer(
                                                          context,
                                                          module: AuditModule
                                                              .inventory,
                                                          entityType:
                                                              'waste_adjustment',
                                                          entityId: doc.id,
                                                          entityCode: doc.code,
                                                          entityTitle:
                                                              'تسوية هالك ${doc.code}',
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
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
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        if (peekDoc != null)
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _peekId = null),
              child: Container(
                color: colors.scrim,
                alignment: AlignmentDirectional.centerEnd,
                child: GestureDetector(
                  onTap: () {},
                  child: WasteAdjustmentQuickPeekDrawer(
                    adjustment: peekDoc,
                    onClose: () => setState(() => _peekId = null),
                    onEditDraft: () {
                      final d = peekDoc!;
                      setState(() => _peekId = null);
                      workspace.openWasteAdjustmentEditorTab(
                        adjustmentId: d.id,
                        titleOverride: 'هالك ${d.code}',
                      );
                    },
                    onDuplicate: () {
                      final d = peekDoc!;
                      final dup = notifier.duplicateDocument(d.id);
                      if (dup != null) {
                        setState(() => _peekId = dup.id);
                        _toast.show(
                          context,
                          message: 'تم نسخ مسودة ${dup.code}',
                          tone: WatadToastTone.success,
                        );
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _compactActionBtn({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
      visualDensity: VisualDensity.compact,
      style: const ButtonStyle(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 16),
    );
  }

  Widget _hdrCell(BuildContext context, String label, double width) =>
      SizedBox(width: width, child: _hdrText(context, label));

  Widget _hdrText(BuildContext context, String label) => Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: context.watadColors.textSecondary,
            ),
      );
}

class _WasteStatusChip extends StatelessWidget {
  const _WasteStatusChip({required this.status});
  final WasteAdjustmentStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    if (status == WasteAdjustmentStatus.draft) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: colors.panel,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: colors.borderStrong),
        ),
        child: Text(
          status.labelAr,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                color: colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
        ),
      );
    }
    final pal =
        status == WasteAdjustmentStatus.posted ? colors.emerald : colors.rose;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: pal.tintBg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: pal.tintBorder),
      ),
      child: Text(
        status.labelAr,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: pal.primary,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}
