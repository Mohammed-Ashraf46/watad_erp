import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../master_data/providers/warehouses_provider.dart';
import '../../partners/providers/partners_provider.dart';
import '../../products/models/product_models.dart';
import '../models/purchase_return_models.dart';
import '../providers/purchase_returns_provider.dart';
import '../utils/purchase_return_engine.dart';
import 'widgets/purchase_return_quick_peek_drawer.dart';
import 'widgets/watad_floating_toast.dart';

/// Enterprise Supplier Purchase Returns Register Screen (`مرتجعات الموردين`).
class PurchaseReturnsScreen extends ConsumerStatefulWidget {
  const PurchaseReturnsScreen({super.key});

  @override
  ConsumerState<PurchaseReturnsScreen> createState() =>
      _PurchaseReturnsScreenState();
}

class _PurchaseReturnsScreenState extends ConsumerState<PurchaseReturnsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _horizontalScrollCtrl = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  String? _peekReturnId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _horizontalScrollCtrl.dispose();
    _toast.dismiss();
    super.dispose();
  }

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  WatadSemanticPalette _statusPalette(
    WatadColors colors,
    PurchaseReturnStatus status,
  ) {
    return switch (status) {
      PurchaseReturnStatus.draft => colors.teal,
      PurchaseReturnStatus.posted => colors.emerald,
      PurchaseReturnStatus.cancelled => colors.rose,
    };
  }

  WatadSemanticPalette _settlementPalette(
    WatadColors colors,
    PurchaseReturnSettlement settlement,
  ) {
    return switch (settlement) {
      PurchaseReturnSettlement.deductFromBalance => colors.blue,
      PurchaseReturnSettlement.cashRefund => colors.emerald,
      PurchaseReturnSettlement.bankRefund => colors.indigo,
    };
  }

  String _shortSettlementLabel(PurchaseReturnSettlement settlement) {
    return switch (settlement) {
      PurchaseReturnSettlement.deductFromBalance => 'خصم من الحساب',
      PurchaseReturnSettlement.cashRefund => 'استرداد نقدي',
      PurchaseReturnSettlement.bankRefund => 'تحويل بنكي',
    };
  }

  Future<void> _showCancelDialog(PurchaseReturn ret) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = ctx.watadColors;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: colors.panel,
            title: Text('إلغاء المرتجع ${ret.code}'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'يرجى إدخال سبب إلغاء المرتجع (يُسجل في سجل التدقيق الحرج):',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 10),
                  WatadTextField(
                    controller: reasonCtrl,
                    hintText: 'مثال: تم الاستبدال مباشرة مع المندوب...',
                    maxLines: 2,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('تراجع'),
              ),
              FilledButton(
                onPressed: () {
                  if (reasonCtrl.text.trim().isEmpty) return;
                  Navigator.of(ctx).pop(true);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: colors.rose.primary,
                ),
                child: const Text('تأكيد الإلغاء'),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      ref.read(purchaseReturnsProvider.notifier).cancelReturn(
            ret.id,
            reasonCtrl.text.trim(),
          );
      _toast.show(
        context,
        message: 'تم إلغاء المرتجع ${ret.code}',
        tone: WatadToastTone.warning,
      );
    }
    reasonCtrl.dispose();
  }

  Future<void> _confirmDeleteDraft(PurchaseReturn ret) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('حذف المسودة ${ret.code}'),
          content: const Text('هل أنت متأكد من حذف مسودة المرتجع نهائياً؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: ctx.watadColors.rose.primary,
              ),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      ref.read(purchaseReturnsProvider.notifier).deleteDraft(ret.id);
      if (_peekReturnId == ret.id) {
        setState(() => _peekReturnId = null);
      }
      _toast.show(
        context,
        message: 'تم حذف المسودة ${ret.code}',
        tone: WatadToastTone.info,
      );
    }
  }

  void _copyWhatsApp(PurchaseReturn ret) {
    final txt = PurchaseReturnShareFormatter.formatForWhatsApp(
      ret,
      includePrices: true,
    );
    Clipboard.setData(ClipboardData(text: txt));
    _toast.show(
      context,
      message: 'تم نسخ ملخص المرتجع ${ret.code} للواتساب',
      tone: WatadToastTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final workspace = ref.read(workspaceProvider.notifier);
    final filter = ref.watch(purchaseReturnsFilterProvider);
    final filterNotifier = ref.read(purchaseReturnsFilterProvider.notifier);
    final allReturns = ref.watch(purchaseReturnsProvider);
    final returnsList = ref.watch(filteredPurchaseReturnsProvider);
    final kpi = ref.watch(purchaseReturnsKpiProvider);
    final warehouses = ref.watch(warehousesProvider);
    final partners = ref.watch(partnersProvider);
    final suppliers = partners.where((p) => p.isSupplier).toList();

    int countForTab(PurchaseReturnFilterTab tab) {
      return allReturns.where((ret) {
        return switch (tab) {
          PurchaseReturnFilterTab.all => true,
          PurchaseReturnFilterTab.posted =>
            ret.status == PurchaseReturnStatus.posted,
          PurchaseReturnFilterTab.draft =>
            ret.status == PurchaseReturnStatus.draft,
          PurchaseReturnFilterTab.deductFromBalance =>
            ret.status == PurchaseReturnStatus.posted &&
                ret.settlementMethod ==
                    PurchaseReturnSettlement.deductFromBalance,
          PurchaseReturnFilterTab.cashOrBankRefund =>
            ret.status == PurchaseReturnStatus.posted &&
                ret.settlementMethod !=
                    PurchaseReturnSettlement.deductFromBalance,
          PurchaseReturnFilterTab.cancelled =>
            ret.status == PurchaseReturnStatus.cancelled,
        };
      }).length;
    }

    final hasActiveFilters = filter.tab != PurchaseReturnFilterTab.all ||
        filter.searchQuery.isNotEmpty ||
        filter.warehouseId != null ||
        filter.supplierId != null ||
        filter.reason != null;

    PurchaseReturn? peekReturn;
    if (_peekReturnId != null) {
      peekReturn =
          ref.read(purchaseReturnsProvider.notifier).byId(_peekReturnId!);
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (_peekReturnId != null) {
              setState(() => _peekReturnId = null);
            }
          },
        },
        child: Scaffold(
          backgroundColor: colors.canvas,
          body: Stack(
            children: [
              Padding(
                padding: EdgeInsets.all(spacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Unified Top Header Bar
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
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
                                color: colors.amber.tintBg,
                                border: Border.all(
                                  color: colors.amber.tintBorder,
                                  width: 1,
                                ),
                                borderRadius:
                                    BorderRadius.circular(spacing.borderRadius),
                              ),
                              child: Icon(
                                Icons.assignment_return_outlined,
                                size: 18,
                                color: colors.amber.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'مرتجعات الموردين',
                              style: textTheme.titleLarge,
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.panel,
                                border:
                                    Border.all(color: colors.border, width: 1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${returnsList.length} مرتجع',
                                style: context.tabularStyle(textTheme.labelSmall),
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () {
                                ref.invalidate(filteredPurchaseReturnsProvider);
                                _toast.show(
                                  context,
                                  message: 'تم تحديث سجل مرتجعات الموردين.',
                                  tone: WatadToastTone.info,
                                );
                              },
                              icon: const Icon(Icons.refresh, size: 15),
                              label: const Text('تحديث'),
                            ),
                            FilledButton.icon(
                              onPressed: () =>
                                  workspace.openPurchaseReturnEditorTab(),
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('+ مرتجع مورد جديد'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 2. Responsive 4-Card KPI Strip
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final maxW = constraints.maxWidth;
                        final cols = maxW >= 1050 ? 4 : 2;
                        final cardW = (maxW - (10 * (cols - 1))) / cols;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _KpiCard(
                              width: cardW,
                              label: 'إجمالي المرتجعات',
                              value: '${kpi.totalCount}',
                              sub: '${returnsList.length} معروض حالياً',
                              icon: Icons.receipt_outlined,
                              palette: colors.indigo,
                              selected:
                                  filter.tab == PurchaseReturnFilterTab.all,
                              onTap: () => filterNotifier
                                  .setTab(PurchaseReturnFilterTab.all),
                            ),
                            _KpiCard(
                              width: cardW,
                              label: 'قيمة المعتمد',
                              value:
                                  '${WatadProduct.formatNumber(kpi.postedValue)} ج.م',
                              sub: 'مخصوم من المخزون',
                              icon: Icons.verified_outlined,
                              palette: colors.emerald,
                              selected:
                                  filter.tab == PurchaseReturnFilterTab.posted,
                              onTap: () => filterNotifier
                                  .setTab(PurchaseReturnFilterTab.posted),
                            ),
                            _KpiCard(
                              width: cardW,
                              label: 'خصم من رصيد الموردين',
                              value:
                                  '${WatadProduct.formatNumber(kpi.creditNotesValue)} ج.م',
                              sub: 'إشعارات دائنة معتمدة',
                              icon: Icons.account_balance_wallet_outlined,
                              palette: colors.blue,
                              selected: filter.tab ==
                                  PurchaseReturnFilterTab.deductFromBalance,
                              onTap: () => filterNotifier.setTab(
                                PurchaseReturnFilterTab.deductFromBalance,
                              ),
                            ),
                            _KpiCard(
                              width: cardW,
                              label: 'مسودات قيد المراجعة',
                              value: '${kpi.draftCount}',
                              sub: 'تنتظر الاعتماد',
                              icon: Icons.edit_note_outlined,
                              palette: colors.teal,
                              selected:
                                  filter.tab == PurchaseReturnFilterTab.draft,
                              onTap: () => filterNotifier
                                  .setTab(PurchaseReturnFilterTab.draft),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    // 3. Status Segmented Pills (matching PurchaseOrdersScreen)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final tab in PurchaseReturnFilterTab.values) ...[
                            _StatusTabPill(
                              label: '${tab.labelAr} (${countForTab(tab)})',
                              selected: filter.tab == tab,
                              onTap: () => filterNotifier.setTab(tab),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 4. Filter Row (ZERO floating labelText!)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 310,
                          child: WatadTextField(
                            controller: _searchCtrl,
                            hintText:
                                'بحث برقم المرتجع، الفاتورة، المورد، أو الصنف...',
                            prefixIcon: Icon(
                              Icons.search_outlined,
                              size: 16,
                              color: colors.textMuted,
                            ),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      filterNotifier.setSearchQuery('');
                                    },
                                    icon: const Icon(Icons.close, size: 14),
                                  )
                                : null,
                            onChanged: filterNotifier.setSearchQuery,
                          ),
                        ),
                        _FilterBox<String?>(
                          value: warehouses
                                  .any((w) => w.id == filter.warehouseId)
                              ? filter.warehouseId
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
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: filterNotifier.setWarehouse,
                        ),
                        _FilterBox<String?>(
                          value: suppliers
                                  .any((s) => s.id == filter.supplierId)
                              ? filter.supplierId
                              : null,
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
                          onChanged: filterNotifier.setSupplier,
                        ),
                        _FilterBox<PurchaseReturnReason?>(
                          value: filter.reason,
                          items: [
                            const DropdownMenuItem<PurchaseReturnReason?>(
                              value: null,
                              child: Text('كل الأسباب'),
                            ),
                            for (final r in PurchaseReturnReason.values)
                              DropdownMenuItem<PurchaseReturnReason?>(
                                value: r,
                                child: Text(r.labelAr),
                              ),
                          ],
                          onChanged: filterNotifier.setReason,
                        ),
                        _FilterBox<PurchaseReturnSortOption>(
                          value: filter.sortBy,
                          items: [
                            for (final s in PurchaseReturnSortOption.values)
                              DropdownMenuItem(
                                value: s,
                                child: Text(s.labelAr),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) filterNotifier.setSort(v);
                          },
                        ),
                        if (hasActiveFilters)
                          TextButton.icon(
                            onPressed: () {
                              _searchCtrl.clear();
                              filterNotifier.resetFilters();
                            },
                            icon: const Icon(
                              Icons.filter_alt_off_outlined,
                              size: 15,
                            ),
                            label: const Text('مسح الفلاتر'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 5. Table Container
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          border: Border.all(color: colors.border, width: 1),
                          borderRadius:
                              BorderRadius.circular(spacing.borderRadius),
                        ),
                        child: returnsList.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.assignment_return_outlined,
                                      size: 42,
                                      color: colors.textMuted,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'لا توجد مرتجعات موردين مطابقة للبحث الحالي',
                                      style: textTheme.titleSmall?.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  const minTableW = 1160.0;
                                  final tableW = constraints.maxWidth > minTableW
                                      ? constraints.maxWidth
                                      : minTableW;

                                  return Scrollbar(
                                    controller: _horizontalScrollCtrl,
                                    thumbVisibility: true,
                                    child: SingleChildScrollView(
                                      controller: _horizontalScrollCtrl,
                                      scrollDirection: Axis.horizontal,
                                      child: SizedBox(
                                        width: tableW,
                                        height: constraints.maxHeight,
                                        child: Column(
                                          children: [
                                            // Table Header
                                            Container(
                                              height: 40,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 14,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colors.tableHeader,
                                                border: Border(
                                                  bottom: BorderSide(
                                                    color: colors.borderStrong,
                                                  ),
                                                ),
                                              ),
                                              child: const Row(
                                                children: [
                                                  _HeaderCell(
                                                    'كود المرتجع',
                                                    116,
                                                  ),
                                                  _HeaderCell('التاريخ', 92),
                                                  _HeaderCell(
                                                    'المورد',
                                                    210,
                                                    flex: 2,
                                                  ),
                                                  _HeaderCell('المخزن', 135),
                                                  _HeaderCell(
                                                    'الفاتورة المرجعية',
                                                    120,
                                                  ),
                                                  _HeaderCell('السبب', 110),
                                                  _HeaderCell('التسوية', 120),
                                                  _HeaderCell('الحالة', 95),
                                                  _HeaderCell(
                                                    'القطع',
                                                    65,
                                                    align: TextAlign.end,
                                                  ),
                                                  _HeaderCell(
                                                    'صافي القيمة',
                                                    112,
                                                    align: TextAlign.end,
                                                  ),
                                                  _HeaderCell(
                                                    'إجراءات',
                                                    96,
                                                    align: TextAlign.center,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            // Rows
                                            Expanded(
                                              child: RepaintBoundary(
                                                child: ListView.separated(
                                                  itemCount: returnsList.length,
                                                  separatorBuilder: (_, _) =>
                                                      Divider(
                                                    height: 1,
                                                    color: colors.border,
                                                  ),
                                                  itemBuilder: (context, idx) {
                                                    final ret =
                                                        returnsList[idx];
                                                    final isSelected =
                                                        _peekReturnId == ret.id;
                                                    final statusPal =
                                                        _statusPalette(
                                                      colors,
                                                      ret.status,
                                                    );
                                                    final settlePal =
                                                        _settlementPalette(
                                                      colors,
                                                      ret.settlementMethod,
                                                    );
                                                    final totalPieces =
                                                        ret.lines.fold(
                                                      0.0,
                                                      (s, l) =>
                                                          s + l.totalBasePieces,
                                                    );
                                                    return InkWell(
                                                      onTap: () => setState(
                                                        () => _peekReturnId =
                                                            ret.id,
                                                      ),
                                                      onDoubleTap: () => workspace
                                                          .openPurchaseReturnEditorTab(
                                                        returnId: ret.id,
                                                        titleOverride:
                                                            'مرتجع ${ret.code}',
                                                      ),
                                                      splashFactory:
                                                          NoSplash.splashFactory,
                                                      child: Container(
                                                        height: 50,
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 14,
                                                        ),
                                                        color: isSelected
                                                            ? colors.blue.tintBg
                                                            : (idx.isOdd
                                                                ? colors
                                                                    .tableRowAlt
                                                                : colors
                                                                    .surface),
                                                        child: Row(
                                                          children: [
                                                            SizedBox(
                                                              width: 116,
                                                              child: Text(
                                                                ret.code,
                                                                style: textTheme
                                                                    .bodySmall
                                                                    ?.copyWith(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  color: colors
                                                                      .indigo
                                                                      .primary,
                                                                  fontFeatures: const [
                                                                    FontFeature
                                                                        .tabularFigures(),
                                                                  ],
                                                                ),
                                                              ),
                                                            ),
                                                            SizedBox(
                                                              width: 92,
                                                              child: Text(
                                                                _fmtDate(
                                                                  ret.returnDate,
                                                                ),
                                                                style: textTheme
                                                                    .bodySmall
                                                                    ?.copyWith(
                                                                  color: colors
                                                                      .textSecondary,
                                                                  fontFeatures: const [
                                                                    FontFeature
                                                                        .tabularFigures(),
                                                                  ],
                                                                ),
                                                              ),
                                                            ),
                                                            Expanded(
                                                              flex: 2,
                                                              child: Text(
                                                                ret
                                                                    .supplierNameSnapshot,
                                                                style: textTheme
                                                                    .bodySmall
                                                                    ?.copyWith(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: colors
                                                                      .textPrimary,
                                                                ),
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                            ),
                                                            SizedBox(
                                                              width: 135,
                                                              child: Text(
                                                                ret
                                                                    .warehouseNameSnapshot,
                                                                style: textTheme
                                                                    .bodySmall
                                                                    ?.copyWith(
                                                                  color: colors
                                                                      .textSecondary,
                                                                ),
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                            ),
                                                            SizedBox(
                                                              width: 120,
                                                              child: Text(
                                                                ret.linkedInvoiceCode ??
                                                                    'مرتجع حر',
                                                                style: textTheme
                                                                    .bodySmall
                                                                    ?.copyWith(
                                                                  color: ret.linkedInvoiceCode !=
                                                                          null
                                                                      ? colors
                                                                          .blue
                                                                          .primary
                                                                      : colors
                                                                          .textMuted,
                                                                  fontWeight: ret
                                                                              .linkedInvoiceCode !=
                                                                          null
                                                                      ? FontWeight
                                                                          .w700
                                                                      : FontWeight
                                                                          .w500,
                                                                  fontFeatures: const [
                                                                    FontFeature
                                                                        .tabularFigures(),
                                                                  ],
                                                                ),
                                                              ),
                                                            ),
                                                            SizedBox(
                                                              width: 110,
                                                              child: Text(
                                                                ret
                                                                    .defaultReason
                                                                    .labelAr,
                                                                style: textTheme
                                                                    .bodySmall
                                                                    ?.copyWith(
                                                                  color: colors
                                                                      .textSecondary,
                                                                ),
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                            ),
                                                            SizedBox(
                                                              width: 120,
                                                              child: Align(
                                                                alignment:
                                                                    AlignmentDirectional
                                                                        .centerStart,
                                                                child:
                                                                    _MiniPill(
                                                                  label:
                                                                      _shortSettlementLabel(
                                                                    ret
                                                                        .settlementMethod,
                                                                  ),
                                                                  palette:
                                                                      settlePal,
                                                                ),
                                                              ),
                                                            ),
                                                            SizedBox(
                                                              width: 95,
                                                              child: Align(
                                                                alignment:
                                                                    AlignmentDirectional
                                                                        .centerStart,
                                                                child:
                                                                    _MiniPill(
                                                                  label: ret
                                                                      .status
                                                                      .labelAr,
                                                                  palette:
                                                                      statusPal,
                                                                ),
                                                              ),
                                                            ),
                                                            SizedBox(
                                                              width: 65,
                                                              child: Text(
                                                                WatadProduct
                                                                    .formatNumber(
                                                                  totalPieces,
                                                                  decimals: 0,
                                                                ),
                                                                textAlign:
                                                                    TextAlign
                                                                        .end,
                                                                style: textTheme
                                                                    .bodySmall
                                                                    ?.copyWith(
                                                                  fontFeatures: const [
                                                                    FontFeature
                                                                        .tabularFigures(),
                                                                  ],
                                                                ),
                                                              ),
                                                            ),
                                                            SizedBox(
                                                              width: 112,
                                                              child: Text(
                                                                '${WatadProduct.formatNumber(ret.netTotal)} ج.م',
                                                                textAlign:
                                                                    TextAlign
                                                                        .end,
                                                                style: textTheme
                                                                    .bodySmall
                                                                    ?.copyWith(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  color: colors
                                                                      .textPrimary,
                                                                  fontFeatures: const [
                                                                    FontFeature
                                                                        .tabularFigures(),
                                                                  ],
                                                                ),
                                                              ),
                                                            ),
                                                            SizedBox(
                                                              width: 96,
                                                              child: Row(
                                                                mainAxisAlignment:
                                                                    MainAxisAlignment
                                                                        .center,
                                                                children: [
                                                                  if (ret.status ==
                                                                      PurchaseReturnStatus
                                                                          .draft)
                                                                    IconButton(
                                                                      onPressed: () =>
                                                                          workspace.openPurchaseReturnEditorTab(
                                                                        returnId:
                                                                            ret.id,
                                                                        titleOverride:
                                                                            'تعديل ${ret.code}',
                                                                      ),
                                                                      tooltip:
                                                                          'تعديل',
                                                                      constraints:
                                                                          const BoxConstraints.tightFor(
                                                                        width:
                                                                            28,
                                                                        height:
                                                                            28,
                                                                      ),
                                                                      padding:
                                                                          EdgeInsets
                                                                              .zero,
                                                                      icon: const Icon(
                                                                        Icons
                                                                            .edit_outlined,
                                                                        size:
                                                                            15,
                                                                      ),
                                                                    )
                                                                  else
                                                                    IconButton(
                                                                      onPressed:
                                                                          () =>
                                                                              _copyWhatsApp(
                                                                        ret,
                                                                      ),
                                                                      tooltip:
                                                                          'نسخ للواتساب',
                                                                      constraints:
                                                                          const BoxConstraints.tightFor(
                                                                        width:
                                                                            28,
                                                                        height:
                                                                            28,
                                                                      ),
                                                                      padding:
                                                                          EdgeInsets
                                                                              .zero,
                                                                      icon: const Icon(
                                                                        Icons
                                                                            .share_outlined,
                                                                        size:
                                                                            15,
                                                                      ),
                                                                    ),
                                                                  PopupMenuButton<
                                                                      String>(
                                                                    tooltip:
                                                                        'المزيد',
                                                                    color: colors
                                                                        .panel,
                                                                    surfaceTintColor:
                                                                        Colors
                                                                            .transparent,
                                                                    elevation:
                                                                        2,
                                                                    onSelected:
                                                                        (act) {
                                                                      switch (
                                                                          act) {
                                                                        case 'peek':
                                                                          setState(
                                                                            () => _peekReturnId =
                                                                                ret.id,
                                                                          );
                                                                        case 'edit':
                                                                          workspace.openPurchaseReturnEditorTab(
                                                                            returnId:
                                                                                ret.id,
                                                                            titleOverride:
                                                                                'مرتجع ${ret.code}',
                                                                          );
                                                                        case 'audit':
                                                                          showWatadAuditTimelineDrawer(
                                                                            context,
                                                                            module:
                                                                                AuditModule.purchasing,
                                                                            entityType:
                                                                                'purchase_return',
                                                                            entityId:
                                                                                ret.id,
                                                                            entityCode:
                                                                                ret.code,
                                                                            entityTitle:
                                                                                'مرتجع ${ret.code}',
                                                                          );
                                                                        case 'whatsapp':
                                                                          _copyWhatsApp(
                                                                            ret,
                                                                          );
                                                                        case 'cancel':
                                                                          _showCancelDialog(
                                                                            ret,
                                                                          );
                                                                        case 'delete':
                                                                          _confirmDeleteDraft(
                                                                            ret,
                                                                          );
                                                                      }
                                                                    },
                                                                    itemBuilder:
                                                                        (_) => [
                                                                      const PopupMenuItem(
                                                                        value:
                                                                            'peek',
                                                                        child: Text(
                                                                          'معاينة سريعة',
                                                                        ),
                                                                      ),
                                                                      const PopupMenuItem(
                                                                        value:
                                                                            'edit',
                                                                        child: Text(
                                                                          'فتح المستند',
                                                                        ),
                                                                      ),
                                                                      const PopupMenuItem(
                                                                        value:
                                                                            'audit',
                                                                        child: Text(
                                                                          'عرض السجل',
                                                                        ),
                                                                      ),
                                                                      const PopupMenuItem(
                                                                        value:
                                                                            'whatsapp',
                                                                        child: Text(
                                                                          'نسخ للواتساب',
                                                                        ),
                                                                      ),
                                                                      if (ret.status !=
                                                                          PurchaseReturnStatus
                                                                              .cancelled)
                                                                        const PopupMenuItem(
                                                                          value:
                                                                              'cancel',
                                                                          child:
                                                                              Text(
                                                                            'إلغاء المرتجع',
                                                                          ),
                                                                        ),
                                                                      if (ret.status ==
                                                                          PurchaseReturnStatus
                                                                              .draft)
                                                                        const PopupMenuItem(
                                                                          value:
                                                                              'delete',
                                                                          child:
                                                                              Text(
                                                                            'حذف المسودة',
                                                                          ),
                                                                        ),
                                                                    ],
                                                                    child:
                                                                        const SizedBox(
                                                                      width: 32,
                                                                      height:
                                                                          32,
                                                                      child:
                                                                          Icon(
                                                                        Icons
                                                                            .more_vert_rounded,
                                                                        size:
                                                                            17,
                                                                      ),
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
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),

              if (peekReturn != null)
                Positioned.fill(
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _peekReturnId = null),
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.18),
                          ),
                        ),
                      ),
                      PurchaseReturnQuickPeekDrawer(
                        purchaseReturn: peekReturn,
                        onClose: () => setState(() => _peekReturnId = null),
                        onEdit: () {
                          final r = peekReturn!;
                          setState(() => _peekReturnId = null);
                          workspace.openPurchaseReturnEditorTab(
                            returnId: r.id,
                            titleOverride: 'مرتجع ${r.code}',
                          );
                        },
                        onCancelReturn: () => _showCancelDialog(peekReturn!),
                        onDeleteDraft:
                            peekReturn.status == PurchaseReturnStatus.draft
                                ? () => _confirmDeleteDraft(peekReturn!)
                                : null,
                        onOpenSourceInvoice: (invId) {
                          setState(() => _peekReturnId = null);
                          workspace.openPurchaseInvoiceEditorTab(
                            invoiceId: invId,
                            titleOverride:
                                'فاتورة ${peekReturn!.linkedInvoiceCode ?? ""}',
                          );
                        },
                        onCopyWhatsApp: () {
                          _toast.show(
                            context,
                            message: 'تم نسخ ملخص المرتجع للحافظة',
                            tone: WatadToastTone.success,
                          );
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.width,
    required this.label,
    required this.value,
    required this.sub,
    required this.icon,
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final WatadSemanticPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? palette.tintBg : colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? palette.primary : colors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.tintBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: palette.tintBorder),
                ),
                child: Icon(icon, size: 17, color: palette.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      sub,
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: colors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusTabPill extends StatelessWidget {
  const _StatusTabPill({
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
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? colors.indigo.tintBg : colors.surface,
          border: Border.all(
            color: selected ? colors.indigo.primary : colors.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: textTheme.labelMedium?.copyWith(
            color: selected ? colors.indigo.primary : colors.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _FilterBox<T> extends StatelessWidget {
  const _FilterBox({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      height: spacing.controlHeight + 4,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          dropdownColor: colors.panel,
          elevation: 0,
          icon: Icon(
            Icons.keyboard_arrow_down,
            size: 16,
            color: colors.textSecondary,
          ),
          style: textTheme.bodySmall?.copyWith(color: colors.textPrimary),
        ),
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(
    this.label,
    this.width, {
    this.flex,
    this.align = TextAlign.start,
  });

  final String label;
  final double width;
  final int? flex;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: context.watadColors.textSecondary,
        );
    final child = Text(
      label,
      textAlign: align,
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    if (flex != null) {
      return Expanded(flex: flex!, child: child);
    }
    return SizedBox(width: width, child: child);
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.label, required this.palette});

  final String label;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
