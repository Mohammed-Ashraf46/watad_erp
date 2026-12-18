import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../models/pos_models.dart';
import '../providers/pos_provider.dart';
import 'widgets/open_shift_dialog.dart';
import 'widgets/pos_receipt_quick_peek_drawer.dart';
import 'widgets/pos_thermal_receipt_dialog.dart';

enum _SalesDateRange {
  all('الكل'),
  today('اليوم'),
  last7Days('آخر 7 أيام');

  const _SalesDateRange(this.labelAr);
  final String labelAr;
}

/// Enterprise Sales Invoices & Returns Register (`سجل فواتير المبيعات والمرتجعات`).
class SalesHistoryScreen extends ConsumerStatefulWidget {
  const SalesHistoryScreen({
    super.key,
    this.initialModeFilter,
  });

  final PosMode? initialModeFilter;

  @override
  ConsumerState<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends ConsumerState<SalesHistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _hScrollCtrl = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();

  PosMode? _modeFilter;
  PosPaymentMethod? _paymentFilter;
  String? _shiftFilterId;
  _SalesDateRange _dateRange = _SalesDateRange.all;
  String? _peekTxId;

  @override
  void initState() {
    super.initState();
    _modeFilter = widget.initialModeFilter;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _hScrollCtrl.dispose();
    _toast.dismiss();
    super.dispose();
  }

  String _fmtDateTime(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  bool get _hasActiveFilters =>
      _modeFilter != null ||
      _paymentFilter != null ||
      _shiftFilterId != null ||
      _dateRange != _SalesDateRange.all ||
      _searchCtrl.text.trim().isNotEmpty;

  void _resetFilters() {
    setState(() {
      _modeFilter = null;
      _paymentFilter = null;
      _shiftFilterId = null;
      _dateRange = _SalesDateRange.all;
      _searchCtrl.clear();
    });
  }

  List<PosTransaction> _applyFilters(List<PosTransaction> all) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final digits = q.replaceAll(RegExp(r'\D'), '');
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    return all.where((tx) {
      if (_modeFilter != null && tx.mode != _modeFilter) return false;
      if (_paymentFilter != null && tx.paymentMethod != _paymentFilter) {
        return false;
      }
      if (_shiftFilterId != null && tx.shiftId != _shiftFilterId) return false;
      if (_dateRange == _SalesDateRange.today &&
          tx.timestamp.isBefore(todayStart)) {
        return false;
      }
      if (_dateRange == _SalesDateRange.last7Days &&
          tx.timestamp.isBefore(todayStart.subtract(const Duration(days: 6)))) {
        return false;
      }
      if (q.isNotEmpty) {
        final hit = tx.code.toLowerCase().contains(q) ||
            (digits.isNotEmpty && tx.sequenceNumber.toString() == digits) ||
            tx.customerName.toLowerCase().contains(q) ||
            tx.cashierName.toLowerCase().contains(q) ||
            tx.lines.any((l) => l.productName.toLowerCase().contains(q));
        if (!hit) return false;
      }
      return true;
    }).toList(growable: false);
  }

  Future<void> _startReturnFromReceipt(PosTransaction saleTx) async {
    var activeShift = ref.read(activeShiftProvider);
    if (activeShift == null) {
      final shouldOpen = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final colors = ctx.watadColors;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              backgroundColor: colors.surface,
              title: const Text('فتح وردية لإجراء المرتجع'),
              content: Text(
                'لا توجد وردية كاشير مفتوحة حالياً لتحميل الفاتورة ${saleTx.code}. هل تريد فتح وردية الآن ثم الانتقال إلى وضع الإرجاع؟',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('إلغاء'),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  icon: const Icon(Icons.lock_open_rounded, size: 16),
                  label: const Text('فتح وردية والمتابعة'),
                ),
              ],
            ),
          );
        },
      );
      if (shouldOpen != true || !mounted) return;
      activeShift = await OpenShiftDialog.show(context);
      if (activeShift == null || !mounted) return;
    }

    final err =
        ref.read(posSessionProvider.notifier).loadSaleReceiptForReturn(saleTx);
    if (err != null) {
      _toast.show(context, message: err, tone: WatadToastTone.warning);
      return;
    }
    setState(() => _peekTxId = null);
    ref.read(workspaceProvider.notifier).enterPosFullViewport();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    final allTx = ref.watch(posTransactionsProvider);
    final shifts = ref.watch(posShiftsProvider);
    final shiftCodeById = {for (final s in shifts) s.id: s.code};
    final filtered = _applyFilters(allTx);

    final salesOnly = allTx.where((t) => t.mode == PosMode.sale).toList();
    final returnsOnly =
        allTx.where((t) => t.mode == PosMode.returnMode).toList();
    final grossSales = salesOnly.fold<double>(0, (s, t) => s + t.netTotal);
    final totalReturns = returnsOnly.fold<double>(0, (s, t) => s + t.netTotal);
    final netSales = grossSales - totalReturns;
    final avgBasket = salesOnly.isEmpty ? 0.0 : grossSales / salesOnly.length;
    final cashTotal = salesOnly.fold<double>(0, (s, t) => s + t.cashAmount);
    final cardTotal = salesOnly.fold<double>(0, (s, t) => s + t.cardAmount);

    final peekTx = _peekTxId != null
        ? allTx.cast<PosTransaction?>().firstWhere(
              (t) => t?.id == _peekTxId,
              orElse: () => null,
            )
        : null;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Stack(
        children: [
          Column(
            children: [
              // 1. Header Bar
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: colors.emerald.tintBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.emerald.tintBorder),
                      ),
                      child: Icon(
                        Icons.receipt_long_outlined,
                        size: 18,
                        color: colors.emerald.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'سجل فواتير المبيعات والمرتجعات',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AuditTagPill(
                            label: '${filtered.length} إيصال',
                            palette: colors.blue,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 34,
                      child: FilledButton.icon(
                        onPressed: () => ref
                            .read(workspaceProvider.notifier)
                            .enterPosFullViewport(),
                        icon: const Icon(Icons.point_of_sale_rounded, size: 16),
                        label: const Text(
                          'فتح الكاشير',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Responsive KPI Strip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.panel,
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: LayoutBuilder(
                  builder: (_, constraints) {
                    final w = constraints.maxWidth;
                    final cols = w >= 1100
                        ? 5
                        : (w >= 760 ? 3 : (w >= 480 ? 2 : 1));
                    const gap = 10.0;
                    final cardW = (w - (gap * (cols - 1))) / cols;
                    final cards = [
                      (
                        'صافي المبيعات',
                        '${WatadProduct.formatNumber(netSales)} ج.م',
                        'بعد خصم المرتجعات',
                        colors.emerald,
                        Icons.payments_outlined,
                      ),
                      (
                        'إجمالي فواتير البيع',
                        '${WatadProduct.formatNumber(grossSales)} ج.م',
                        '${salesOnly.length} فاتورة مكتملة',
                        colors.blue,
                        Icons.receipt_outlined,
                      ),
                      (
                        'مرتجعات المبيعات',
                        '${WatadProduct.formatNumber(totalReturns)} ج.م',
                        '${returnsOnly.length} إيصال مرتجع',
                        colors.rose,
                        Icons.assignment_return_outlined,
                      ),
                      (
                        'متوسط الفاتورة',
                        '${WatadProduct.formatNumber(avgBasket)} ج.م',
                        'لكل عملية بيع',
                        colors.indigo,
                        Icons.analytics_outlined,
                      ),
                      (
                        'النقدي / الفيزا',
                        '${WatadProduct.formatNumber(cashTotal)} ج.م',
                        'فيزا: ${WatadProduct.formatNumber(cardTotal)} ج.م',
                        colors.teal,
                        Icons.credit_card_outlined,
                      ),
                    ];
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final c in cards)
                          SizedBox(
                            width: cardW,
                            child: _KpiTile(
                              title: c.$1,
                              value: c.$2,
                              subtitle: c.$3,
                              palette: c.$4,
                              icon: c.$5,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),

              // 3. Filter & Search Strip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Mode filter chips
                    _FilterChipBtn(
                      label: 'الكل (${allTx.length})',
                      selected: _modeFilter == null,
                      palette: colors.blue,
                      onTap: () => setState(() => _modeFilter = null),
                    ),
                    _FilterChipBtn(
                      label: 'مبيعات (${salesOnly.length})',
                      selected: _modeFilter == PosMode.sale,
                      palette: colors.emerald,
                      onTap: () => setState(() => _modeFilter = PosMode.sale),
                    ),
                    _FilterChipBtn(
                      label: 'مرتجعات (${returnsOnly.length})',
                      selected: _modeFilter == PosMode.returnMode,
                      palette: colors.rose,
                      onTap: () =>
                          setState(() => _modeFilter = PosMode.returnMode),
                    ),

                    // Date filter chips
                    for (final dr in _SalesDateRange.values)
                      _FilterChipBtn(
                        label: dr.labelAr,
                        selected: _dateRange == dr,
                        palette: colors.indigo,
                        onTap: () => setState(() => _dateRange = dr),
                      ),

                    // Search box
                    SizedBox(
                      width: 260,
                      height: 34,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText:
                              'بحث بالإيصال / العميل / الكاشير / الصنف...',
                          prefixIcon: Icon(Icons.search_rounded, size: 17),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                      ),
                    ),

                    // Payment method dropdown
                    SizedBox(
                      width: 175,
                      child: WatadDropdownField<PosPaymentMethod?>(
                        label: 'طريقة السداد',
                        value: _paymentFilter,
                        onChanged: (v) => setState(() => _paymentFilter = v),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('كل طرق السداد'),
                          ),
                          for (final m in PosPaymentMethod.values)
                            DropdownMenuItem(
                              value: m,
                              child: Text(m.labelAr),
                            ),
                        ],
                      ),
                    ),

                    // Shift dropdown
                    SizedBox(
                      width: 170,
                      child: WatadDropdownField<String?>(
                        label: 'الوردية',
                        value: _shiftFilterId,
                        onChanged: (v) => setState(() => _shiftFilterId = v),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('كل الورديات'),
                          ),
                          for (final s in shifts)
                            DropdownMenuItem(
                              value: s.id,
                              child: Text('${s.code} • ${s.cashierName}'),
                            ),
                        ],
                      ),
                    ),

                    if (_hasActiveFilters)
                      TextButton.icon(
                        onPressed: _resetFilters,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('إعادة ضبط'),
                      ),
                  ],
                ),
              ),

              // 4. Data Table (RepaintBoundary isolated)
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'لا توجد فواتير مطابقة لخيارات البحث الحالية.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (_, constraints) {
                          const minTableW = 1040.0;
                          final tableW = constraints.maxWidth > minTableW
                              ? constraints.maxWidth
                              : minTableW;
                          return Scrollbar(
                            controller: _hScrollCtrl,
                            thumbVisibility: constraints.maxWidth < minTableW,
                            child: SingleChildScrollView(
                              controller: _hScrollCtrl,
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: tableW,
                                child: Column(
                                  children: [
                                    Container(
                                      height: 38,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.tableHeader,
                                        border: Border(
                                          bottom: BorderSide(
                                            color: colors.borderStrong,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          _th('رقم الإيصال', 130, colors),
                                          _th('التاريخ والوقت', 140, colors),
                                          _th('النوع', 84, colors),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              'العميل',
                                              style: _thStyle(colors),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              'الكاشير والوردية',
                                              style: _thStyle(colors),
                                            ),
                                          ),
                                          _th('الأصناف', 74, colors,
                                              align: TextAlign.center),
                                          _th('طريقة السداد', 130, colors),
                                          _th('الإجمالي الصافي', 120, colors,
                                              align: TextAlign.end),
                                          _th('إجراءات', 100, colors,
                                              align: TextAlign.center),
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
                                            final tx = filtered[idx];
                                            final isSale =
                                                tx.mode == PosMode.sale;
                                            final typePal = isSale
                                                ? colors.emerald
                                                : colors.rose;
                                            final shiftCode =
                                                shiftCodeById[tx.shiftId] ??
                                                    '—';
                                            final selected =
                                                tx.id == _peekTxId;

                                            return InkWell(
                                              onTap: () => setState(
                                                () => _peekTxId = tx.id,
                                              ),
                                              child: Container(
                                                height: 48,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 18,
                                                ),
                                                color: selected
                                                    ? colors.accentSubtle
                                                    : (idx.isOdd
                                                        ? colors.tableRowAlt
                                                        : colors.surface),
                                                child: Row(
                                                  children: [
                                                    SizedBox(
                                                      width: 130,
                                                      child: Text(
                                                        tx.code,
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: colors.accent,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 140,
                                                      child: Text(
                                                        _fmtDateTime(
                                                          tx.timestamp,
                                                        ),
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          color: colors
                                                              .textSecondary,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 84,
                                                      child: Align(
                                                        alignment:
                                                            AlignmentDirectional
                                                                .centerStart,
                                                        child: AuditTagPill(
                                                          label: isSale
                                                              ? 'بيع'
                                                              : 'مرتجع',
                                                          palette: typePal,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      flex: 2,
                                                      child: Text(
                                                        tx.customerName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      flex: 2,
                                                      child: Text(
                                                        '${tx.cashierName} • $shiftCode',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: colors
                                                              .textSecondary,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 74,
                                                      child: Text(
                                                        '${tx.lines.length}',
                                                        textAlign:
                                                            TextAlign.center,
                                                        style: const TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontFeatures: [
                                                            FontFeature
                                                                .tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 130,
                                                      child: Text(
                                                        tx.paymentMethod
                                                            .labelAr,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          color: colors
                                                              .textSecondary,
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 120,
                                                      child: Text(
                                                        '${isSale ? "" : "-"}${WatadProduct.formatNumber(tx.netTotal)} ج.م',
                                                        textAlign:
                                                            TextAlign.end,
                                                        style: TextStyle(
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: isSale
                                                              ? colors
                                                                  .textPrimary
                                                              : colors
                                                                  .rose.primary,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 100,
                                                      child: Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          IconButton(
                                                            tooltip:
                                                                'معاينة الإيصال 80mm',
                                                            onPressed: () =>
                                                                PosThermalReceiptDialog
                                                                    .show(
                                                              context,
                                                              transaction: tx,
                                                              shiftCode:
                                                                  shiftCode,
                                                            ),
                                                            icon: Icon(
                                                              Icons
                                                                  .print_outlined,
                                                              size: 16,
                                                              color: colors
                                                                  .blue.primary,
                                                            ),
                                                            visualDensity:
                                                                VisualDensity
                                                                    .compact,
                                                          ),
                                                          PopupMenuButton<
                                                              String>(
                                                            padding:
                                                                EdgeInsets.zero,
                                                            iconSize: 17,
                                                            tooltip: 'خيارات',
                                                            onSelected: (act) {
                                                              if (act ==
                                                                  'peek') {
                                                                setState(
                                                                  () => _peekTxId =
                                                                      tx.id,
                                                                );
                                                              } else if (act ==
                                                                  'preview') {
                                                                PosThermalReceiptDialog
                                                                    .show(
                                                                  context,
                                                                  transaction:
                                                                      tx,
                                                                  shiftCode:
                                                                      shiftCode,
                                                                );
                                                              } else if (act ==
                                                                  'return') {
                                                                _startReturnFromReceipt(
                                                                  tx,
                                                                );
                                                              } else if (act ==
                                                                  'audit') {
                                                                showWatadAuditTimelineDrawer(
                                                                  context,
                                                                  module:
                                                                      AuditModule
                                                                          .pos,
                                                                  entityType: isSale
                                                                      ? 'pos_sale'
                                                                      : 'pos_return',
                                                                  entityId:
                                                                      tx.id,
                                                                  entityCode:
                                                                      tx.code,
                                                                  entityTitle:
                                                                      'إيصال ${tx.code}',
                                                                );
                                                              }
                                                            },
                                                            itemBuilder: (_) =>
                                                                [
                                                              const PopupMenuItem(
                                                                value: 'peek',
                                                                child: Text(
                                                                  'معاينة سريعة',
                                                                ),
                                                              ),
                                                              const PopupMenuItem(
                                                                value:
                                                                    'preview',
                                                                child: Text(
                                                                  'معاينة الإيصال (80mm)',
                                                                ),
                                                              ),
                                                              if (tx.mode ==
                                                                      PosMode
                                                                          .sale &&
                                                                  tx.hasReturnableItems)
                                                                const PopupMenuItem(
                                                                  value:
                                                                      'return',
                                                                  child: Text(
                                                                    'عمل مرتجع من الفاتورة',
                                                                  ),
                                                                ),
                                                              const PopupMenuItem(
                                                                value: 'audit',
                                                                child: Text(
                                                                  'عرض السجل',
                                                                ),
                                                              ),
                                                            ],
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
                          );
                        },
                      ),
              ),
            ],
          ),

          // Quick Peek Drawer Overlay
          if (peekTx != null)
            Positioned.fill(
              child: PosReceiptQuickPeekDrawer(
                transaction: peekTx,
                shiftCode: shiftCodeById[peekTx.shiftId],
                onClose: () => setState(() => _peekTxId = null),
                onPreview80mm: () => PosThermalReceiptDialog.show(
                  context,
                  transaction: peekTx,
                  shiftCode: shiftCodeById[peekTx.shiftId],
                ),
                onCreateReturn:
                    peekTx.mode == PosMode.sale && peekTx.hasReturnableItems
                        ? () => _startReturnFromReceipt(peekTx)
                        : null,
              ),
            ),
        ],
      ),
    );
  }

  Widget _th(
    String text,
    double width,
    WatadColors colors, {
    TextAlign align = TextAlign.start,
  }) {
    return SizedBox(
      width: width,
      child: Text(text, textAlign: align, style: _thStyle(colors)),
    );
  }

  TextStyle _thStyle(WatadColors colors) => TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: colors.textSecondary,
      );
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.palette,
    required this.icon,
  });

  final String title;
  final String value;
  final String subtitle;
  final WatadSemanticPalette palette;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: palette.tintBg,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: palette.tintBorder),
                ),
                child: Icon(icon, size: 13, color: palette.primary),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: colors.textMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final WatadSemanticPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? palette.tintBg : colors.panel,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? palette.primary : colors.borderStrong,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? palette.primary : colors.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
