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
import '../presentation/widgets/warehouse_transfer_quick_peek_drawer.dart';

/// Full-bleed Register Screen for Inter-Warehouse Stock Transfers (`TRN...`).
class WarehouseTransfersScreen extends ConsumerStatefulWidget {
  const WarehouseTransfersScreen({super.key});

  @override
  ConsumerState<WarehouseTransfersScreen> createState() =>
      _WarehouseTransfersScreenState();
}

class _WarehouseTransfersScreenState
    extends ConsumerState<WarehouseTransfersScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  DateTime? _startDate;
  DateTime? _endDate;
  String? _sourceWhId;
  String? _destWhId;
  WarehouseTransferStatus? _statusFilter;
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
      _sourceWhId != null ||
      _destWhId != null ||
      _statusFilter != null;

  void _resetFilters() {
    setState(() {
      _searchCtrl.clear();
      _startDate = null;
      _endDate = null;
      _sourceWhId = null;
      _destWhId = null;
      _statusFilter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final transfers = ref.watch(warehouseTransfersProvider);
    final warehouses = ref.watch(warehousesProvider);
    final notifier = ref.read(warehouseTransfersProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = transfers.where((t) {
      if (!WatadReportDateRangeHelper.matchesDateRange(
        t.transferDate,
        startDate: _startDate,
        endDate: _endDate,
      )) {
        return false;
      }
      if (_sourceWhId != null && t.sourceWarehouseId != _sourceWhId) {
        return false;
      }
      if (_destWhId != null && t.destinationWarehouseId != _destWhId) {
        return false;
      }
      if (_statusFilter != null && t.status != _statusFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final hit = t.code.toLowerCase().contains(q) ||
            t.sourceWarehouseName.toLowerCase().contains(q) ||
            t.destinationWarehouseName.toLowerCase().contains(q) ||
            (t.referenceNumber ?? '').toLowerCase().contains(q) ||
            (t.notes ?? '').toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList(growable: false);

    final postedCount =
        transfers.where((t) => t.status == WarehouseTransferStatus.posted).length;
    final draftCount =
        transfers.where((t) => t.status == WarehouseTransferStatus.draft).length;
    final totalPostedCost = transfers
        .where((t) => t.status == WarehouseTransferStatus.posted)
        .fold<double>(0.0, (s, t) => s + t.totalCostValue);

    WarehouseTransfer? peekDoc;
    if (_peekId != null) {
      for (final t in transfers) {
        if (t.id == _peekId) {
          peekDoc = t;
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
                          color: colors.indigo.tintBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: colors.indigo.tintBorder),
                        ),
                        child: Icon(
                          Icons.swap_horiz_rounded,
                          size: 17,
                          color: colors.indigo.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'التحويل بين المخازن',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () =>
                            workspace.openWarehouseTransferEditorTab(),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('أمر تحويل جديد'),
                      ),
                    ],
                  ),
                ),

                // 2. Responsive 4-Card KPI Strip
                WatadReportKpiStrip(
                  items: [
                    WatadReportKpiItem(
                      label: 'إجمالي التحويلات',
                      value: '${transfers.length}',
                      palette: colors.blue,
                      icon: Icons.swap_horiz_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'معتمدة ومرحلة',
                      value: '$postedCount',
                      palette: colors.emerald,
                      icon: Icons.check_circle_outline,
                    ),
                    WatadReportKpiItem(
                      label: 'مسودات قيد المراجعة',
                      value: '$draftCount',
                      palette: colors.amber,
                      icon: Icons.edit_note_outlined,
                    ),
                    WatadReportKpiItem(
                      label: 'قيمة المنقول بالتكلفة',
                      value:
                          '${WatadProduct.formatNumber(totalPostedCost)} ج.م',
                      palette: colors.indigo,
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ],
                ),

                // 3. Unified 36px-Aligned Filter Bar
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
                          hintText: 'كود TRN، المرجع، المخزن...',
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
                          label: 'من مخزن',
                          value: warehouses.any((w) => w.id == _sourceWhId)
                              ? _sourceWhId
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
                          onChanged: (v) => setState(() => _sourceWhId = v),
                        ),
                      ),
                      SizedBox(
                        width: 158,
                        child: WatadDropdownField<String?>(
                          label: 'إلى مخزن',
                          value: warehouses.any((w) => w.id == _destWhId)
                              ? _destWhId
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
                          onChanged: (v) => setState(() => _destWhId = v),
                        ),
                      ),
                      SizedBox(
                        width: 142,
                        child: WatadDropdownField<WarehouseTransferStatus?>(
                          label: 'الحالة',
                          value: _statusFilter,
                          items: [
                            const DropdownMenuItem<WarehouseTransferStatus?>(
                              value: null,
                              child: Text('كل الحالات'),
                            ),
                            for (final s in WarehouseTransferStatus.values)
                              DropdownMenuItem<WarehouseTransferStatus?>(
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
                                'لا توجد مستندات تحويل مطابقة للفلاتر الحالية.',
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
                                          'المسار (من ← إلى)',
                                        ),
                                      ),
                                      _hdrCell(context, 'الأصناف', 70),
                                      _hdrCell(context, 'الكمية', 76),
                                      _hdrCell(context, 'القيمة بالتكلفة', 122),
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
                                            WarehouseTransferStatus.draft;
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
                                                ? colors.blue.tintBg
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
                                                            colors.indigo.primary,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 96,
                                                  child: Text(
                                                    _fmtDate(doc.transferDate),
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
                                                        '${doc.sourceWarehouseName} ← ${doc.destinationWarehouseName}',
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
                                                      if (doc.referenceNumber !=
                                                              null &&
                                                          doc.referenceNumber!
                                                              .isNotEmpty)
                                                        Text(
                                                          'مرجع: ${doc.referenceNumber}',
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
                                                  width: 122,
                                                  child: Text(
                                                    '${WatadProduct.formatNumber(doc.totalCostValue)} ج.م',
                                                    style: context.tabularStyle(
                                                      textTheme.bodySmall
                                                          ?.copyWith(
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
                                                    child: _StatusChip(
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
                                                            .openWarehouseTransferEditorTab(
                                                          transferId: doc.id,
                                                          titleOverride:
                                                              'تحويل ${doc.code}',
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
                                                              'warehouse_transfer',
                                                          entityId: doc.id,
                                                          entityCode: doc.code,
                                                          entityTitle:
                                                              'تحويل مخزني ${doc.code}',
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
                  child: WarehouseTransferQuickPeekDrawer(
                    transfer: peekDoc,
                    onClose: () => setState(() => _peekId = null),
                    onEditDraft: () {
                      final d = peekDoc!;
                      setState(() => _peekId = null);
                      workspace.openWarehouseTransferEditorTab(
                        transferId: d.id,
                        titleOverride: 'تحويل ${d.code}',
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final WarehouseTransferStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    if (status == WarehouseTransferStatus.draft) {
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
    final pal = status == WarehouseTransferStatus.posted
        ? colors.emerald
        : colors.rose;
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
