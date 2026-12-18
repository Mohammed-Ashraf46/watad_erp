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
import '../models/stocktake_models.dart';
import '../presentation/widgets/stocktake_quick_peek_drawer.dart';
import '../providers/stocktakes_provider.dart';

/// Full-bleed Register Screen for Physical Barcode Stocktaking Sessions (`STK...`).
class StocktakesScreen extends ConsumerStatefulWidget {
  const StocktakesScreen({super.key});

  @override
  ConsumerState<StocktakesScreen> createState() => _StocktakesScreenState();
}

class _StocktakesScreenState extends ConsumerState<StocktakesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  DateTime? _startDate;
  DateTime? _endDate;
  String? _warehouseId;
  StocktakeScopeType? _scopeFilter;
  StocktakeStatus? _statusFilter;
  String? _peekId;

  @override
  void dispose() {
    _toast.dismiss();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool get _hasActiveFilters =>
      _searchCtrl.text.trim().isNotEmpty ||
      _startDate != null ||
      _endDate != null ||
      _warehouseId != null ||
      _scopeFilter != null ||
      _statusFilter != null;

  void _resetFilters() {
    setState(() {
      _searchCtrl.clear();
      _startDate = null;
      _endDate = null;
      _warehouseId = null;
      _scopeFilter = null;
      _statusFilter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final sessions = ref.watch(stocktakesProvider);
    final warehouses = ref.watch(warehousesProvider);
    final notifier = ref.read(stocktakesProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = sessions.where((s) {
      if (!WatadReportDateRangeHelper.matchesDateRange(
        s.sessionDate,
        startDate: _startDate,
        endDate: _endDate,
      )) {
        return false;
      }
      if (_warehouseId != null && s.warehouseId != _warehouseId) return false;
      if (_scopeFilter != null && s.scopeType != _scopeFilter) return false;
      if (_statusFilter != null && s.status != _statusFilter) return false;
      if (q.isNotEmpty) {
        final hit = s.code.toLowerCase().contains(q) ||
            s.warehouseName.toLowerCase().contains(q) ||
            s.scopeLabel.toLowerCase().contains(q) ||
            (s.notes ?? '').toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList(growable: false);

    final activeCount = sessions
        .where(
          (s) =>
              s.status == StocktakeStatus.draft ||
              s.status == StocktakeStatus.counting,
        )
        .length;
    final postedSessions =
        sessions.where((s) => s.status == StocktakeStatus.posted).toList();
    final netVarianceValue = postedSessions.fold<double>(
      0.0,
      (sum, s) => sum + s.netVarianceCostValue,
    );

    StocktakeSession? peekDoc;
    if (_peekId != null) {
      for (final s in sessions) {
        if (s.id == _peekId) {
          peekDoc = s;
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
                          color: colors.blue.tintBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.blue.tintBorder),
                        ),
                        child: Icon(
                          Icons.fact_check_outlined,
                          size: 17,
                          color: colors.blue.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'الجرد الفعلي بالباركود',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => workspace.openStocktakeEditorTab(),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('جلسة جرد جديدة'),
                      ),
                    ],
                  ),
                ),

                // 2. Responsive 4-Card KPI Strip
                WatadReportKpiStrip(
                  items: [
                    WatadReportKpiItem(
                      label: 'إجمالي جلسات الجرد',
                      value: '${sessions.length}',
                      palette: colors.blue,
                      icon: Icons.fact_check_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'جلسات جارية',
                      value: '$activeCount',
                      palette: colors.amber,
                      icon: Icons.qr_code_scanner,
                    ),
                    WatadReportKpiItem(
                      label: 'جلسات معتمدة',
                      value: '${postedSessions.length}',
                      palette: colors.emerald,
                      icon: Icons.check_circle_outline,
                    ),
                    WatadReportKpiItem(
                      label: 'صافي قيمة الفروقات',
                      value:
                          '${WatadProduct.formatNumber(netVarianceValue)} ج.م',
                      palette:
                          netVarianceValue < 0 ? colors.rose : colors.indigo,
                      icon: Icons.balance_outlined,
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
                          hintText: 'كود STK، المخزن، النطاق...',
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
                        width: 175,
                        child: WatadDropdownField<StocktakeScopeType?>(
                          label: 'نطاق الجرد',
                          value: _scopeFilter,
                          items: [
                            const DropdownMenuItem<StocktakeScopeType?>(
                              value: null,
                              child: Text('كل النطاقات'),
                            ),
                            for (final sc in StocktakeScopeType.values)
                              DropdownMenuItem<StocktakeScopeType?>(
                                value: sc,
                                child: Text(
                                  sc.labelAr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() => _scopeFilter = v),
                        ),
                      ),
                      SizedBox(
                        width: 142,
                        child: WatadDropdownField<StocktakeStatus?>(
                          label: 'الحالة',
                          value: _statusFilter,
                          items: [
                            const DropdownMenuItem<StocktakeStatus?>(
                              value: null,
                              child: Text('كل الحالات'),
                            ),
                            for (final st in StocktakeStatus.values)
                              DropdownMenuItem<StocktakeStatus?>(
                                value: st,
                                child: Text(st.labelAr),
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
                                'لا توجد جلسات جرد مطابقة للفلاتر الحالية.',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            )
                          : LayoutBuilder(
                              builder: (_, cons) => SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: math.max(cons.maxWidth, 980.0),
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
                                                'المخزن والنطاق',
                                              ),
                                            ),
                                            _hdrCell(context, 'المعدود', 86),
                                            _hdrCell(context, 'فروقات', 110),
                                            _hdrCell(
                                              context,
                                              'صافي التكلفة',
                                              122,
                                            ),
                                            _hdrCell(context, 'الحالة', 112),
                                            _hdrCell(context, 'إجراءات', 148),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: RepaintBoundary(
                                          child: ListView.separated(
                                            itemCount: filtered.length,
                                            separatorBuilder: (_, _) => Divider(
                                              height: 1,
                                              color: colors.border,
                                            ),
                                            itemBuilder: (_, idx) {
                                              final doc = filtered[idx];
                                              final isPosted = doc.status ==
                                                  StocktakeStatus.posted;
                                              final isEditable = doc.status ==
                                                      StocktakeStatus.draft ||
                                                  doc.status ==
                                                      StocktakeStatus.counting;
                                              final hideVar =
                                                  doc.blindCountMode &&
                                                      !isPosted;
                                              return InkWell(
                                                onTap: () => setState(
                                                  () => _peekId = doc.id,
                                                ),
                                                splashFactory:
                                                    NoSplash.splashFactory,
                                                child: Container(
                                                  height: 48,
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 12,
                                                  ),
                                                  color: _peekId == doc.id
                                                      ? colors.blue.tintBg
                                                      : null,
                                                  child: Row(
                                                    children: [
                                                      SizedBox(
                                                        width: 120,
                                                        child: Text(
                                                          doc.code,
                                                          style: context
                                                              .tabularStyle(
                                                            textTheme
                                                                .labelMedium
                                                                ?.copyWith(
                                                              color: colors
                                                                  .blue.primary,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        width: 96,
                                                        child: Text(
                                                          _fmtDate(
                                                            doc.sessionDate,
                                                          ),
                                                          style: context
                                                              .tabularStyle(
                                                            textTheme.bodySmall,
                                                          ),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: Column(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(
                                                              doc.warehouseName,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: textTheme
                                                                  .bodySmall
                                                                  ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                            ),
                                                            Text(
                                                              '${doc.scopeLabel}${doc.blindCountMode ? " • جرد أعمى" : ""}',
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: textTheme
                                                                  .labelSmall
                                                                  ?.copyWith(
                                                                fontSize: 10,
                                                                color: colors
                                                                    .textMuted,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        width: 86,
                                                        child: Text(
                                                          '${doc.countedLines} / ${doc.totalLines}',
                                                          style: context
                                                              .tabularStyle(
                                                            textTheme.bodySmall
                                                                ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        width: 110,
                                                        child: Text(
                                                          hideVar
                                                              ? 'مخفي (أعمى)'
                                                              : 'عجز ${doc.shortageLines} • زيادة ${doc.surplusLines}',
                                                          style: context
                                                              .tabularStyle(
                                                            textTheme.labelSmall
                                                                ?.copyWith(
                                                              color: hideVar
                                                                  ? colors
                                                                      .teal
                                                                      .primary
                                                                  : colors
                                                                      .textSecondary,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        width: 122,
                                                        child: Text(
                                                          hideVar
                                                              ? '—'
                                                              : '${WatadProduct.formatNumber(doc.netVarianceCostValue)} ج.م',
                                                          style: context
                                                              .tabularStyle(
                                                            textTheme.bodySmall
                                                                ?.copyWith(
                                                              color: hideVar
                                                                  ? colors
                                                                      .textMuted
                                                                  : (doc.netVarianceCostValue <
                                                                          0
                                                                      ? colors
                                                                          .rose
                                                                          .primary
                                                                      : colors
                                                                          .emerald
                                                                          .primary),
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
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
                                                          child:
                                                              _StocktakeStatusChip(
                                                            status: doc.status,
                                                          ),
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        width: 148,
                                                        child: Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .end,
                                                          children: [
                                                            _compactBtn(
                                                              tooltip:
                                                                  'معاينة سريعة',
                                                              icon: Icons
                                                                  .visibility_outlined,
                                                              onPressed: () =>
                                                                  setState(
                                                                () => _peekId =
                                                                    doc.id,
                                                              ),
                                                            ),
                                                            _compactBtn(
                                                              tooltip: isEditable
                                                                  ? 'استكمال الجرد'
                                                                  : 'فتح الجلسة',
                                                              icon: isEditable
                                                                  ? Icons
                                                                      .qr_code_scanner
                                                                  : Icons
                                                                      .open_in_new,
                                                              onPressed: () =>
                                                                  workspace
                                                                      .openStocktakeEditorTab(
                                                                sessionId:
                                                                    doc.id,
                                                                titleOverride:
                                                                    'جرد ${doc.code}',
                                                              ),
                                                            ),
                                                            _compactBtn(
                                                              tooltip: 'نسخ',
                                                              icon: Icons
                                                                  .copy_outlined,
                                                              onPressed: () {
                                                                final dup =
                                                                    notifier
                                                                        .duplicateSession(
                                                                  doc.id,
                                                                );
                                                                if (dup !=
                                                                    null) {
                                                                  _toast.show(
                                                                    context,
                                                                    message:
                                                                        'تم نسخ جلسة ${dup.code}',
                                                                    tone: WatadToastTone
                                                                        .success,
                                                                  );
                                                                }
                                                              },
                                                            ),
                                                            _compactBtn(
                                                              tooltip:
                                                                  'سجل المراجعة',
                                                              icon: Icons
                                                                  .history_outlined,
                                                              onPressed: () =>
                                                                  showWatadAuditTimelineDrawer(
                                                                context,
                                                                module:
                                                                    AuditModule
                                                                        .inventory,
                                                                entityType:
                                                                    'stocktake_session',
                                                                entityId:
                                                                    doc.id,
                                                                entityCode:
                                                                    doc.code,
                                                                entityTitle:
                                                                    'جلسة جرد ${doc.code}',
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
                  child: StocktakeQuickPeekDrawer(
                    session: peekDoc,
                    onClose: () => setState(() => _peekId = null),
                    onOpenEditor: () {
                      final d = peekDoc!;
                      setState(() => _peekId = null);
                      workspace.openStocktakeEditorTab(
                        sessionId: d.id,
                        titleOverride: 'جرد ${d.code}',
                      );
                    },
                    onDuplicate: () {
                      final d = peekDoc!;
                      final dup = notifier.duplicateSession(d.id);
                      if (dup != null) {
                        setState(() => _peekId = dup.id);
                        _toast.show(
                          context,
                          message: 'تم نسخ جلسة ${dup.code}',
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

  Widget _compactBtn({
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

class _StocktakeStatusChip extends StatelessWidget {
  const _StocktakeStatusChip({required this.status});
  final StocktakeStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    if (status == StocktakeStatus.draft) {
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
    final pal = status.colorKey.resolve(colors);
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
