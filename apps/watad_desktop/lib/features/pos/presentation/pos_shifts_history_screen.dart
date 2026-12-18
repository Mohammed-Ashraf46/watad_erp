import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../../products/models/product_models.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../models/pos_models.dart';
import '../providers/pos_provider.dart';
import 'widgets/pos_shift_z_report_drawer.dart';

/// Enterprise POS Shifts & Z-Report Register (`سجل الورديات وتقارير Z-Report`).
class PosShiftsHistoryScreen extends ConsumerStatefulWidget {
  const PosShiftsHistoryScreen({super.key});

  @override
  ConsumerState<PosShiftsHistoryScreen> createState() =>
      _PosShiftsHistoryScreenState();
}

class _PosShiftsHistoryScreenState
    extends ConsumerState<PosShiftsHistoryScreen> {
  final ScrollController _hScrollCtrl = ScrollController();
  final WatadFloatingToastController _toast = WatadFloatingToastController();
  String? _selectedShiftId;

  @override
  void dispose() {
    _hScrollCtrl.dispose();
    _toast.dismiss();
    super.dispose();
  }

  String _fmtDateTime(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    final shifts = ref.watch(posShiftsProvider);
    final activeShift = ref.watch(activeShiftProvider);
    final allTx = ref.watch(posTransactionsProvider);

    final totalNetSales =
        shifts.fold<double>(0, (s, sh) => s + sh.netSalesTotal);
    final totalVariance =
        shifts.fold<double>(0, (s, sh) => s + (sh.cashVariance ?? 0.0));

    final peekShift = _selectedShiftId != null
        ? shifts.cast<PosShift?>().firstWhere(
              (s) => s?.id == _selectedShiftId,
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
                        color: colors.teal.tintBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.teal.tintBorder),
                      ),
                      child: Icon(
                        Icons.lock_clock_outlined,
                        size: 18,
                        color: colors.teal.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              'سجل الورديات وتقارير Z-Report',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AuditTagPill(
                            label: '${shifts.length} وردية',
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
                    final cols = w >= 1000 ? 4 : (w >= 760 ? 2 : 1);
                    const gap = 10.0;
                    final cardW = (w - (gap * (cols - 1))) / cols;
                    final cards = [
                      (
                        'إجمالي الورديات',
                        '${shifts.length} وردية',
                        '${shifts.where((s) => s.status == PosShiftStatus.closed).length} مغلقة ومعتمدة',
                        colors.blue,
                        Icons.history_toggle_off_rounded,
                      ),
                      (
                        'الوردية النشطة حالياً',
                        activeShift != null ? activeShift.code : 'لا توجد نشطة',
                        activeShift != null
                            ? '${activeShift.cashierName} • ${activeShift.salesCount} فاتورة'
                            : 'اضغط «فتح الكاشير» لبدء وردية',
                        activeShift != null ? colors.emerald : colors.amber,
                        Icons.lock_open_rounded,
                      ),
                      (
                        'إجمالي صافي المبيعات',
                        '${WatadProduct.formatNumber(totalNetSales)} ج.م',
                        'إجمالي الورديات المسجلة',
                        colors.teal,
                        Icons.payments_outlined,
                      ),
                      (
                        'صافي فروق الدرج (عجز/زيادة)',
                        '${totalVariance >= 0 ? "+" : ""}${WatadProduct.formatNumber(totalVariance)} ج.م',
                        totalVariance.abs() <= 0.01
                            ? 'جميع الأدراج مطابقة ✓'
                            : (totalVariance > 0
                                ? 'إجمالي زيادة بالدرج'
                                : 'إجمالي عجز مسجل'),
                        totalVariance.abs() <= 0.01
                            ? colors.emerald
                            : (totalVariance > 0 ? colors.blue : colors.rose),
                        Icons.balance_outlined,
                      ),
                    ];
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final c in cards)
                          SizedBox(
                            width: cardW,
                            child: _ShiftKpiTile(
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

              // 3. Enterprise Shifts Table
              Expanded(
                child: LayoutBuilder(
                  builder: (_, constraints) {
                    const minW = 1280.0;
                    final tableW = constraints.maxWidth > minW
                        ? constraints.maxWidth
                        : minW;
                    return Scrollbar(
                      controller: _hScrollCtrl,
                      thumbVisibility: constraints.maxWidth < minW,
                      child: SingleChildScrollView(
                        controller: _hScrollCtrl,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: tableW,
                          child: Column(
                            children: [
                              Container(
                                height: 38,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 18),
                                decoration: BoxDecoration(
                                  color: colors.tableHeader,
                                  border: Border(
                                    bottom:
                                        BorderSide(color: colors.borderStrong),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    _th('الوردية', 90, colors),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        'الكاشير والمخزن',
                                        style: _thStyle(colors),
                                      ),
                                    ),
                                    _th('الفتح / الإغلاق', 165, colors),
                                    _th('العهدة', 95, colors,
                                        align: TextAlign.end),
                                    _th('المبيعات (نقدي / فيزا / آجل)', 195,
                                        colors,
                                        align: TextAlign.end),
                                    _th('المرتجعات', 95, colors,
                                        align: TextAlign.end),
                                    _th('المتوقع بالدرج', 110, colors,
                                        align: TextAlign.end),
                                    _th('الفعلي المعدود', 110, colors,
                                        align: TextAlign.end),
                                    _th('الفرق', 105, colors,
                                        align: TextAlign.center),
                                    _th('الحالة', 82, colors,
                                        align: TextAlign.center),
                                    _th('Z-Report', 72, colors,
                                        align: TextAlign.center),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: RepaintBoundary(
                                  child: ListView.separated(
                                    itemCount: shifts.length,
                                    separatorBuilder: (_, _) =>
                                        Divider(height: 1, color: colors.border),
                                    itemBuilder: (_, idx) {
                                      final sh = shifts[idx];
                                      final isOpen =
                                          sh.status == PosShiftStatus.open;
                                      final variance = sh.cashVariance;
                                      late final String varLabel;
                                      late final WatadSemanticPalette varPal;
                                      if (variance == null) {
                                        varLabel = 'قيد التشغيل';
                                        varPal = colors.blue;
                                      } else if (variance.abs() <= 0.01) {
                                        varLabel = 'مطابق ✓';
                                        varPal = colors.emerald;
                                      } else if (variance > 0) {
                                        varLabel =
                                            'زيادة +${WatadProduct.formatNumber(variance)}';
                                        varPal = colors.blue;
                                      } else {
                                        varLabel =
                                            'عجز ${WatadProduct.formatNumber(variance)}';
                                        varPal = colors.rose;
                                      }

                                      return InkWell(
                                        onTap: () => setState(
                                          () => _selectedShiftId = sh.id,
                                        ),
                                        child: Container(
                                          constraints: const BoxConstraints(
                                            minHeight: 62,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 6,
                                          ),
                                          color: _selectedShiftId == sh.id
                                              ? colors.accentSubtle
                                              : (idx.isOdd
                                                  ? colors.tableRowAlt
                                                  : colors.surface),
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: 90,
                                                child: Text(
                                                  sh.code,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: colors.accent,
                                                    fontFeatures: const [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                flex: 2,
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      sh.cashierName,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: textTheme.bodySmall
                                                          ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                    Text(
                                                      sh.warehouseName,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: textTheme
                                                          .labelSmall
                                                          ?.copyWith(
                                                        color: colors.textMuted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              SizedBox(
                                                width: 165,
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      _fmtDateTime(sh.openedAt),
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color:
                                                            colors.textPrimary,
                                                        fontFeatures: const [
                                                          FontFeature
                                                              .tabularFigures(),
                                                        ],
                                                      ),
                                                    ),
                                                    Text(
                                                      sh.closedAt != null
                                                          ? _fmtDateTime(
                                                              sh.closedAt!,
                                                            )
                                                          : 'مفتوحة الآن',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        color: sh.closedAt !=
                                                                null
                                                            ? colors.textMuted
                                                            : colors
                                                                .emerald.primary,
                                                        fontFeatures: const [
                                                          FontFeature
                                                              .tabularFigures(),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              SizedBox(
                                                width: 95,
                                                child: Text(
                                                  WatadProduct.formatNumber(
                                                    sh.openingFloat,
                                                  ),
                                                  textAlign: TextAlign.end,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontFeatures: [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 195,
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.end,
                                                  children: [
                                                    Text(
                                                      '${WatadProduct.formatNumber(sh.grossSalesTotal)} ج.م (${sh.salesCount})',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontFeatures: [
                                                          FontFeature
                                                              .tabularFigures(),
                                                        ],
                                                      ),
                                                    ),
                                                    Text(
                                                      'نقدي ${WatadProduct.formatNumber(sh.totalCashSales, decimals: 0)} • فيزا ${WatadProduct.formatNumber(sh.totalCardSales, decimals: 0)} • آجل ${WatadProduct.formatNumber(sh.totalCreditSales, decimals: 0)}',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        color: colors
                                                            .textSecondary,
                                                        fontFeatures: const [
                                                          FontFeature
                                                              .tabularFigures(),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              SizedBox(
                                                width: 95,
                                                child: Text(
                                                  WatadProduct.formatNumber(
                                                    sh.totalCashReturns,
                                                  ),
                                                  textAlign: TextAlign.end,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        sh.totalCashReturns > 0
                                                            ? colors.rose.primary
                                                            : colors
                                                                .textSecondary,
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
                                                  WatadProduct.formatNumber(
                                                    sh.expectedDrawerCash,
                                                  ),
                                                  textAlign: TextAlign.end,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w800,
                                                    fontFeatures: [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 110,
                                                child: Text(
                                                  sh.actualClosingCash != null
                                                      ? WatadProduct
                                                          .formatNumber(
                                                          sh.actualClosingCash!,
                                                        )
                                                      : '—',
                                                  textAlign: TextAlign.end,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w700,
                                                    fontFeatures: [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 105,
                                                child: Center(
                                                  child: AuditTagPill(
                                                    label: varLabel,
                                                    palette: varPal,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 82,
                                                child: Center(
                                                  child: AuditTagPill(
                                                    label: sh.status.labelAr,
                                                    palette: isOpen
                                                        ? colors.emerald
                                                        : colors.indigo,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 72,
                                                child: IconButton(
                                                  tooltip: 'عرض تقرير Z-Report',
                                                  onPressed: () => setState(
                                                    () =>
                                                        _selectedShiftId = sh.id,
                                                  ),
                                                  icon: Icon(
                                                    Icons.summarize_outlined,
                                                    size: 18,
                                                    color: colors.blue.primary,
                                                  ),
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

          if (peekShift != null)
            Positioned.fill(
              child: PosShiftZReportDrawer(
                shift: peekShift,
                transactions: allTx
                    .where((t) => t.shiftId == peekShift.id)
                    .toList(growable: false),
                onClose: () => setState(() => _selectedShiftId = null),
                onPrintZReport: () {
                  ref.read(auditLogProvider.notifier).record(
                        module: AuditModule.pos,
                        action: AuditAction.exported,
                        severity: AuditSeverity.info,
                        entityType: 'pos_shift',
                        entityId: peekShift.id,
                        entityCode: peekShift.code,
                        entityTitle: 'تقرير Z-Report ${peekShift.code}',
                        summaryAr:
                            'طباعة تقرير تقفيل الوردية ${peekShift.code} (صافي المبيعات ${WatadProduct.formatNumber(peekShift.netSalesTotal)} ج.م)',
                      );
                  _toast.show(
                    context,
                    message:
                        'تم إرسال تقرير Z-Report للوردية ${peekShift.code} للطابعة',
                    tone: WatadToastTone.info,
                  );
                },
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

class _ShiftKpiTile extends StatelessWidget {
  const _ShiftKpiTile({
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
