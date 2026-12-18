import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../models/goods_receipt_models.dart';
import '../providers/goods_receipts_provider.dart';
import 'widgets/goods_receipt_quick_peek_drawer.dart';
import 'widgets/watad_floating_toast.dart';

/// Enterprise Goods Receipts Register Screen (`سندات التوريد المخزني`)
/// supporting live Blind Receiving Mode and Receiving Policy controls.
class GoodsReceiptsScreen extends ConsumerStatefulWidget {
  const GoodsReceiptsScreen({super.key});

  @override
  ConsumerState<GoodsReceiptsScreen> createState() =>
      _GoodsReceiptsScreenState();
}

class _GoodsReceiptsScreenState extends ConsumerState<GoodsReceiptsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _horizontalScrollController = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  String? _peekGrnId;

  @override
  void dispose() {
    _toast.dismiss();
    _searchController.dispose();
    _horizontalScrollController.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  WatadSemanticPalette _statusPalette(
    WatadColors colors,
    GoodsReceiptStatus status,
  ) {
    return switch (status) {
      GoodsReceiptStatus.draft => colors.teal,
      GoodsReceiptStatus.posted => colors.blue,
      GoodsReceiptStatus.partiallyInvoiced => colors.amber,
      GoodsReceiptStatus.invoiced => colors.emerald,
      GoodsReceiptStatus.cancelled => colors.rose,
    };
  }

  Future<void> _showCancelDialog(GoodsReceiptNote grn) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.watadColors;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: colors.surface,
            title: Text('إلغاء سند التوريد ${grn.code}'),
            content: SizedBox(
              width: 380,
              child: WatadTextField(
                controller: reasonCtrl,
                label: 'سبب الإلغاء',
                isRequired: true,
                hintText: 'اكتب سبب إلغاء السند...',
                maxLines: 2,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('تراجع'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.rose.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('تأكيد الإلغاء'),
              ),
            ],
          ),
        );
      },
    );
    if (confirmed == true && mounted) {
      final reason = reasonCtrl.text.trim().isEmpty
          ? 'إلغاء بناءً على مراجعة أمين المخزن'
          : reasonCtrl.text.trim();
      final err =
          ref.read(goodsReceiptsProvider.notifier).cancelGrn(grn.id, reason);
      if (err != null) {
        _toast.show(context, message: err, tone: WatadToastTone.error);
      }
    }
    reasonCtrl.dispose();
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      initialDateRange: DateTimeRange(
        start: now.subtract(const Duration(days: 7)),
        end: now,
      ),
    );
    if (picked != null) {
      ref.read(goodsReceiptsFilterProvider.notifier).setCustomDateRange(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    final allGrns = ref.watch(goodsReceiptsProvider);
    final filtered = ref.watch(filteredGoodsReceiptsProvider);
    final filter = ref.watch(goodsReceiptsFilterProvider);
    final kpis = ref.watch(goodsReceiptsKpiProvider);
    final settings = ref.watch(purchasingControlSettingsProvider);
    final isBlind = settings.blindReceivingMode;
    final suppliers =
        ref.watch(partnersProvider).where((p) => p.isSupplier).toList();
    final warehouses = ref.watch(warehousesProvider);

    final grnNotifier = ref.read(goodsReceiptsProvider.notifier);
    final filterNotifier = ref.read(goodsReceiptsFilterProvider.notifier);
    final settingsNotifier =
        ref.read(purchasingControlSettingsProvider.notifier);
    final workspace = ref.read(workspaceProvider.notifier);

    final peekGrn = _peekGrnId != null
        ? allGrns.cast<GoodsReceiptNote?>().firstWhere(
              (g) => g?.id == _peekGrnId,
              orElse: () => null,
            )
        : null;

    int tabCount(GoodsReceiptFilterTab t) {
      return switch (t) {
        GoodsReceiptFilterTab.all => allGrns.length,
        GoodsReceiptFilterTab.awaitingInvoice =>
          allGrns.where((g) => g.status == GoodsReceiptStatus.posted).length,
        GoodsReceiptFilterTab.partiallyInvoiced => allGrns
            .where((g) => g.status == GoodsReceiptStatus.partiallyInvoiced)
            .length,
        GoodsReceiptFilterTab.invoiced =>
          allGrns.where((g) => g.status == GoodsReceiptStatus.invoiced).length,
        GoodsReceiptFilterTab.draft =>
          allGrns.where((g) => g.status == GoodsReceiptStatus.draft).length,
        GoodsReceiptFilterTab.autoFromInvoice => allGrns
            .where((g) => g.origin == GoodsReceiptOrigin.autoFromInvoice)
            .length,
        GoodsReceiptFilterTab.withRejections =>
          allGrns.where((g) => g.hasRejectedItems).length,
        GoodsReceiptFilterTab.cancelled =>
          allGrns.where((g) => g.status == GoodsReceiptStatus.cancelled).length,
      };
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Stack(
        children: [
          Column(
            children: [
              // 1. Top Header Bar
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: colors.teal.tintBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: colors.teal.tintBorder),
                          ),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            size: 18,
                            color: colors.teal.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'سندات التوريد المخزني (الاستلام)',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        AuditTagPill(
                          label: '${filtered.length} سند',
                          palette: colors.blue,
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Blind Receiving Mode Toggle Pill
                        InkWell(
                          onTap: settingsNotifier.toggleBlindReceivingMode,
                          splashFactory: NoSplash.splashFactory,
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            height: 34,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: isBlind
                                  ? colors.indigo.tintBg
                                  : colors.canvas,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isBlind
                                    ? colors.indigo.tintBorder
                                    : colors.borderStrong,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isBlind
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 16,
                                  color: isBlind
                                      ? colors.indigo.primary
                                      : colors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'وضع أمين المخزن (إخفاء الأسعار)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isBlind
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isBlind
                                        ? colors.indigo.primary
                                        : colors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Receiving Policy Pill
                        InkWell(
                          onTap: () {
                            final next = settings.receivingPolicy ==
                                    ReceivingPolicy.directInvoiceAllowed
                                ? ReceivingPolicy.requireGrnBeforeInvoice
                                : ReceivingPolicy.directInvoiceAllowed;
                            settingsNotifier.setReceivingPolicy(next);
                            _toast.show(
                              context,
                              message: 'تم تغيير سياسة الاستلام إلى: ${next.labelAr}',
                              tone: WatadToastTone.info,
                            );
                          },
                          splashFactory: NoSplash.splashFactory,
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            height: 34,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: settings.receivingPolicy ==
                                      ReceivingPolicy.requireGrnBeforeInvoice
                                  ? colors.amber.tintBg
                                  : colors.canvas,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: settings.receivingPolicy ==
                                        ReceivingPolicy.requireGrnBeforeInvoice
                                    ? colors.amber.tintBorder
                                    : colors.borderStrong,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.policy_outlined,
                                  size: 15,
                                  color: settings.receivingPolicy ==
                                          ReceivingPolicy.requireGrnBeforeInvoice
                                      ? colors.amber.primary
                                      : colors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  settings.receivingPolicy ==
                                          ReceivingPolicy.requireGrnBeforeInvoice
                                      ? 'سياسة الاستلام: إلزام سند توريد'
                                      : 'سياسة الاستلام: استلام سريع',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: settings.receivingPolicy ==
                                            ReceivingPolicy
                                                .requireGrnBeforeInvoice
                                        ? colors.amber.primary
                                        : colors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Primary CTA
                        SizedBox(
                          height: 34,
                          child: FilledButton.icon(
                            onPressed: () =>
                                workspace.openGoodsReceiptEditorTab(),
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: const Text(
                              '+ سند توريد جديد',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.teal.primary,
                              foregroundColor: Colors.white,
                              splashFactory: NoSplash.splashFactory,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // 2. 4-Card Responsive KPI Strip (Blind-Mode Aware)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final maxW = constraints.maxWidth;
                    final cols = maxW >= 1050 ? 4 : 2;
                    final cardW = (maxW - (8 * (cols - 1))) / cols;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SizedBox(
                          width: cardW,
                          child: _GrnKpiCard(
                            label: 'بانتظار فاتورة الشراء',
                            value: '${kpis.awaitingInvoiceCount}',
                            subtitle: isBlind
                                ? 'الأسعار مخفية (وضع أمين المخزن)'
                                : '${WatadProduct.formatNumber(kpis.awaitingInvoiceProvisionalValue)} ج.م',
                            icon: Icons.hourglass_top_rounded,
                            palette: colors.blue,
                            isActive: filter.tab ==
                                GoodsReceiptFilterTab.awaitingInvoice,
                            onTap: () => filterNotifier.setTab(
                              filter.tab ==
                                      GoodsReceiptFilterTab.awaitingInvoice
                                  ? GoodsReceiptFilterTab.all
                                  : GoodsReceiptFilterTab.awaitingInvoice,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: _GrnKpiCard(
                            label: 'مفوتر جزئياً / مكتمل',
                            value: '${kpis.invoicedOrPartialCount}',
                            subtitle:
                                'متوسط الفوترة: ${(kpis.avgInvoicingProgress * 100).toStringAsFixed(0)}%',
                            icon: Icons.check_circle_outline,
                            palette: colors.emerald,
                            isActive:
                                filter.tab == GoodsReceiptFilterTab.invoiced,
                            onTap: () => filterNotifier.setTab(
                              filter.tab == GoodsReceiptFilterTab.invoiced
                                  ? GoodsReceiptFilterTab.all
                                  : GoodsReceiptFilterTab.invoiced,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: _GrnKpiCard(
                            label: 'سندات بها مرتجع/تالف بالباب',
                            value: '${kpis.rejectedItemsGrnCount}',
                            subtitle: 'تم رفضه أثناء فحص الاستلام',
                            icon: Icons.report_problem_outlined,
                            palette: colors.rose,
                            isActive: filter.tab ==
                                GoodsReceiptFilterTab.withRejections,
                            onTap: () => filterNotifier.setTab(
                              filter.tab ==
                                      GoodsReceiptFilterTab.withRejections
                                  ? GoodsReceiptFilterTab.all
                                  : GoodsReceiptFilterTab.withRejections,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: cardW,
                          child: _GrnKpiCard(
                            label: 'مسودات قيد العدّ',
                            value: '${kpis.draftsCount}',
                            subtitle: 'بانتظار اعتماد أمين المخزن',
                            icon: Icons.edit_note_rounded,
                            palette: colors.teal,
                            isActive: filter.tab == GoodsReceiptFilterTab.draft,
                            onTap: () => filterNotifier.setTab(
                              filter.tab == GoodsReceiptFilterTab.draft
                                  ? GoodsReceiptFilterTab.all
                                  : GoodsReceiptFilterTab.draft,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // 3. Filter & Command Strip
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 18),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final tab in GoodsReceiptFilterTab.values) ...[
                            _GrnFilterTabPill(
                              label: '${tab.labelAr} (${tabCount(tab)})',
                              selected: filter.tab == tab,
                              onTap: () => filterNotifier.setTab(tab),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 310,
                          child: WatadTextField(
                            controller: _searchController,
                            hintText:
                                'بحث برقم السند (مثل 1 أو GRN...)، بوليصة المندوب، المورد، أو باركود...',
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 16,
                              color: colors.textMuted,
                            ),
                            suffixIcon: filter.searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 15,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      filterNotifier.setSearchQuery('');
                                    },
                                  )
                                : null,
                            onChanged: filterNotifier.setSearchQuery,
                          ),
                        ),
                        _GrnDropdown<GoodsReceiptDatePreset>(
                          width: 130,
                          value: filter.datePreset,
                          items: [
                            for (final p in GoodsReceiptDatePreset.values)
                              DropdownMenuItem(
                                value: p,
                                child: Text(p.labelAr),
                              ),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            if (v == GoodsReceiptDatePreset.custom) {
                              _pickCustomRange();
                            } else {
                              filterNotifier.setDatePreset(v);
                            }
                          },
                        ),
                        _GrnDropdown<String?>(
                          width: 170,
                          value: filter.supplierIdFilter,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('كل الموردين'),
                            ),
                            for (final s in suppliers)
                              DropdownMenuItem<String?>(
                                value: s.id,
                                child: Text(
                                  s.nameAr,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: filterNotifier.setSupplierFilter,
                        ),
                        _GrnDropdown<String?>(
                          width: 150,
                          value: filter.warehouseIdFilter,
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
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: filterNotifier.setWarehouseFilter,
                        ),
                        _GrnDropdown<GoodsReceiptSortOption>(
                          width: 145,
                          value: filter.sortOption,
                          items: [
                            for (final s in GoodsReceiptSortOption.values)
                              DropdownMenuItem(
                                value: s,
                                child: Text(s.labelAr),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) filterNotifier.setSortOption(v);
                          },
                        ),
                        if (filter.hasActiveFilters)
                          TextButton.icon(
                            onPressed: () {
                              _searchController.clear();
                              filterNotifier.resetAll();
                            },
                            icon: const Icon(
                              Icons.filter_alt_off_outlined,
                              size: 15,
                            ),
                            label: const Text(
                              'مسح الفلاتر',
                              style: TextStyle(fontSize: 12),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: colors.rose.primary,
                              splashFactory: NoSplash.splashFactory,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // 4. Enterprise Data Table
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.border),
                  ),
                  child: RepaintBoundary(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final minTableWidth = isBlind ? 1020.0 : 1160.0;
                        final tableWidth = constraints.maxWidth > minTableWidth
                            ? constraints.maxWidth
                            : minTableWidth;

                        return Scrollbar(
                          controller: _horizontalScrollController,
                          thumbVisibility:
                              constraints.maxWidth < minTableWidth,
                          child: SingleChildScrollView(
                            controller: _horizontalScrollController,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: tableWidth,
                              child: Column(
                                children: [
                                  Container(
                                    height: 38,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colors.tableHeader,
                                      borderRadius:
                                          const BorderRadius.vertical(
                                        top: Radius.circular(7),
                                      ),
                                      border: Border(
                                        bottom:
                                            BorderSide(color: colors.border),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const _GrnThCell('رقم السند', width: 136),
                                        const _GrnThCell(
                                          'بوليصة المندوب',
                                          width: 112,
                                        ),
                                        const _GrnThCell('التاريخ', width: 96),
                                        const _GrnThCell(
                                          'المورد والمخزن',
                                          flex: 3,
                                        ),
                                        const _GrnThCell(
                                          'المستلم والمرفوض',
                                          flex: 2,
                                        ),
                                        const _GrnThCell(
                                          'الربط والفوترة',
                                          flex: 2,
                                        ),
                                        if (!isBlind)
                                          const _GrnThCell(
                                            'القيمة التقديرية (GRNI)',
                                            width: 138,
                                          ),
                                        const _GrnThCell('الحالة', width: 132),
                                        const _GrnThCell(
                                          'إجراءات',
                                          width: 104,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: filtered.isEmpty
                                        ? Center(
                                            child: Text(
                                              'لا توجد سندات توريد مطابقة للبحث الحالي',
                                              style: textTheme.bodyMedium
                                                  ?.copyWith(
                                                color: colors.textSecondary,
                                              ),
                                            ),
                                          )
                                        : ListView.builder(
                                            itemCount: filtered.length,
                                            itemBuilder: (context, index) {
                                              final grn = filtered[index];
                                              return _GrnTableRow(
                                                grn: grn,
                                                isBlind: isBlind,
                                                isSelected:
                                                    _peekGrnId == grn.id,
                                                formattedDate:
                                                    _fmtDate(grn.receiptDate),
                                                statusPalette: _statusPalette(
                                                  colors,
                                                  grn.status,
                                                ),
                                                onTap: () => setState(
                                                  () => _peekGrnId = grn.id,
                                                ),
                                                onEdit: () => workspace
                                                    .openGoodsReceiptEditorTab(
                                                  grnId: grn.id,
                                                  titleOverride:
                                                      'تعديل ${grn.code}',
                                                ),
                                                onConvertToInvoice: () =>
                                                    workspace
                                                        .openPurchaseInvoiceEditorTab(
                                                  sourceGrnId: grn.id,
                                                  titleOverride:
                                                      'فاتورة من ${grn.code}',
                                                ),
                                                onOpenAudit: () =>
                                                    showWatadAuditTimelineDrawer(
                                                  context,
                                                  module: AuditModule.inventory,
                                                  entityType: 'goods_receipt',
                                                  entityId: grn.id,
                                                  entityCode: grn.code,
                                                  entityTitle:
                                                      'سند توريد ${grn.code} - ${grn.supplierNameSnapshot}',
                                                ),
                                                onCancel: () =>
                                                    _showCancelDialog(grn),
                                                onDeleteDraft: () {
                                                  grnNotifier
                                                      .deleteDraft(grn.id);
                                                  if (_peekGrnId == grn.id) {
                                                    setState(
                                                      () => _peekGrnId = null,
                                                    );
                                                  }
                                                },
                                              );
                                            },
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
            ],
          ),

          // 5. Slide-Over Quick Peek Drawer
          if (peekGrn != null)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _peekGrnId = null),
                child: Container(
                  color: colors.scrim,
                  alignment: AlignmentDirectional.centerEnd,
                  child: GestureDetector(
                    onTap: () {},
                    child: GoodsReceiptQuickPeekDrawer(
                      grn: peekGrn,
                      blindReceivingMode: isBlind,
                      onClose: () => setState(() => _peekGrnId = null),
                      onEdit: () => workspace.openGoodsReceiptEditorTab(
                        grnId: peekGrn.id,
                        titleOverride: 'تعديل ${peekGrn.code}',
                      ),
                      onConvertToInvoice: () =>
                          workspace.openPurchaseInvoiceEditorTab(
                        sourceGrnId: peekGrn.id,
                        titleOverride: 'فاتورة من ${peekGrn.code}',
                      ),
                      onCancelGrn: () => _showCancelDialog(peekGrn),
                      onOpenPurchaseOrder: (poId) =>
                          workspace.openPurchaseOrderEditorTab(orderId: poId),
                      onOpenPurchaseInvoice: (piId) => workspace
                          .openPurchaseInvoiceEditorTab(invoiceId: piId),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GrnKpiCard extends StatelessWidget {
  const _GrnKpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.palette,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final WatadSemanticPalette palette;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color:
              isActive ? palette.tintBg.withValues(alpha: 0.5) : colors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? palette.tintBorder : colors.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: palette.tintBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: palette.tintBorder),
              ),
              child: Icon(icon, size: 16, color: palette.primary),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: colors.textSecondary),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GrnFilterTabPill extends StatelessWidget {
  const _GrnFilterTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? colors.teal.tintBg : colors.canvas,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? colors.teal.tintBorder : colors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.teal.primary : colors.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _GrnDropdown<T> extends StatelessWidget {
  const _GrnDropdown({
    required this.width,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final double width;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return Container(
      width: width,
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.canvas,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.borderStrong),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          dropdownColor: colors.panel,
          style: TextStyle(fontSize: 12, color: colors.textPrimary),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _GrnThCell extends StatelessWidget {
  const _GrnThCell(this.text, {this.width, this.flex});

  final String text;
  final double? width;
  final int? flex;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final child = Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        ),
      ),
    );
    if (flex != null) return Expanded(flex: flex!, child: child);
    return SizedBox(width: width, child: child);
  }
}

class _GrnTableRow extends StatelessWidget {
  const _GrnTableRow({
    required this.grn,
    required this.isBlind,
    required this.isSelected,
    required this.formattedDate,
    required this.statusPalette,
    required this.onTap,
    required this.onEdit,
    required this.onConvertToInvoice,
    required this.onOpenAudit,
    required this.onCancel,
    required this.onDeleteDraft,
  });

  final GoodsReceiptNote grn;
  final bool isBlind;
  final bool isSelected;
  final String formattedDate;
  final WatadSemanticPalette statusPalette;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onConvertToInvoice;
  final VoidCallback onOpenAudit;
  final VoidCallback onCancel;
  final VoidCallback onDeleteDraft;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.teal.tintBg.withValues(alpha: 0.4)
              : colors.surface,
          border: Border(bottom: BorderSide(color: colors.border)),
        ),
        child: Row(
          children: [
            // 1. Code + Origin
            SizedBox(
              width: 136,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      grn.code,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.indigo.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    AuditTagPill(
                      label: grn.origin == GoodsReceiptOrigin.manualGrn
                          ? 'سند يدوي'
                          : 'توريد تلقائي',
                      palette: grn.origin == GoodsReceiptOrigin.manualGrn
                          ? colors.teal
                          : colors.blue,
                      fontSize: 10,
                    ),
                  ],
                ),
              ),
            ),

            // 2. Delivery Note
            SizedBox(
              width: 112,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Text(
                  grn.deliveryNoteNumber ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: grn.deliveryNoteNumber != null
                        ? colors.textPrimary
                        : colors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),

            // 3. Date
            SizedBox(
              width: 96,
              child: Text(
                formattedDate,
                style: TextStyle(
                  fontSize: 12,
                  color: colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),

            // 4. Supplier & Warehouse
            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      grn.supplierNameSnapshot,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      grn.warehouseNameSnapshot,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: colors.textMuted),
                    ),
                  ],
                ),
              ),
            ),

            // 5. Accepted & Rejected
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${grn.linesCount} صنف • ${grn.totalReceivedUnits.toStringAsFixed(0)} وحدة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      children: [
                        if (grn.totalBonusUnits > 0)
                          AuditTagPill(
                            label: '+${grn.totalBonusUnits.toStringAsFixed(0)} بونص',
                            palette: colors.teal,
                            fontSize: 10,
                          ),
                        if (grn.hasRejectedItems)
                          AuditTagPill(
                            label:
                                '${grn.totalRejectedUnits.toStringAsFixed(0)} مرفوض',
                            palette: colors.rose,
                            fontSize: 10,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 6. Links & Invoicing Progress
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      children: [
                        if (grn.linkedPurchaseOrderCodes.isNotEmpty)
                          AuditTagPill(
                            label: grn.linkedPurchaseOrderCodes.first,
                            palette: colors.blue,
                            fontSize: 10,
                          ),
                        if (grn.linkedInvoiceCodes.isNotEmpty)
                          AuditTagPill(
                            label: grn.linkedInvoiceCodes.first,
                            palette: colors.indigo,
                            fontSize: 10,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: grn.invoicingProgress,
                        minHeight: 4,
                        backgroundColor: colors.canvas,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          grn.invoicingProgress >= 0.99
                              ? colors.emerald.primary
                              : colors.amber.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 7. Provisional GRNI Valuation (HIDDEN IN BLIND MODE)
            if (!isBlind)
              SizedBox(
                width: 138,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Text(
                    '${WatadProduct.formatNumber(grn.provisionalNetTotal)} ج.م',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),

            // 8. Status
            SizedBox(
              width: 132,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AuditTagPill(
                  label: grn.status.labelAr,
                  palette: statusPalette,
                ),
              ),
            ),

            // 9. Actions
            SizedBox(
              width: 104,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (grn.status == GoodsReceiptStatus.draft)
                    IconButton(
                      onPressed: onEdit,
                      tooltip: 'تعديل المسودة',
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    )
                  else if (grn.hasPendingInvoiceQty)
                    IconButton(
                      onPressed: onConvertToInvoice,
                      tooltip: 'تحويل لفاتورة شراء',
                      icon: Icon(
                        Icons.receipt_long_outlined,
                        size: 16,
                        color: colors.emerald.primary,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    ),
                  PopupMenuButton<String>(
                    tooltip: 'المزيد',
                    icon: const Icon(Icons.more_vert_rounded, size: 17),
                    padding: EdgeInsets.zero,
                    onSelected: (v) {
                      switch (v) {
                        case 'peek':
                          onTap();
                        case 'audit':
                          onOpenAudit();
                        case 'cancel':
                          onCancel();
                        case 'delete':
                          onDeleteDraft();
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'peek',
                        child: Text('معاينة سريعة'),
                      ),
                      const PopupMenuItem(
                        value: 'audit',
                        child: Text('عرض السجل'),
                      ),
                      if (grn.status == GoodsReceiptStatus.posted)
                        const PopupMenuItem(
                          value: 'cancel',
                          child: Text('إلغاء السند'),
                        ),
                      if (grn.status == GoodsReceiptStatus.draft)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('حذف المسودة'),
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
  }
}
