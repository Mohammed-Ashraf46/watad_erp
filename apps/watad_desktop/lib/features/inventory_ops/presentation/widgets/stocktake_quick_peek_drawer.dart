import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/models/audit_models.dart';
import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../audit/presentation/widgets/watad_audit_timeline_drawer.dart';
import '../../../products/models/product_models.dart';
import '../../models/stocktake_models.dart';

/// Slide-over Quick Peek Drawer (`480px`, solid matte, `Esc` to close)
/// for inspecting a Physical Barcode Stocktaking Session (`STK...`).
class StocktakeQuickPeekDrawer extends ConsumerWidget {
  const StocktakeQuickPeekDrawer({
    super.key,
    required this.session,
    required this.onClose,
    this.onOpenEditor,
    this.onDuplicate,
  });

  final StocktakeSession session;
  final VoidCallback onClose;
  final VoidCallback? onOpenEditor;
  final VoidCallback? onDuplicate;

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _fmtQty(double v) => v % 1 == 0
      ? WatadProduct.formatNumber(v, decimals: 0)
      : WatadProduct.formatNumber(v, decimals: 2);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final isDraft = session.status == StocktakeStatus.draft;
    final isCounting = session.status == StocktakeStatus.counting;
    final isPosted = session.status == StocktakeStatus.posted;
    final hideVariances = session.blindCountMode && !isPosted;
    final statusPal = session.status.colorKey.resolve(colors);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          color: colors.panel,
          child: Container(
            width: 480,
            decoration: BoxDecoration(
              color: colors.panel,
              border: BorderDirectional(
                start: BorderSide(color: colors.borderStrong, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(bottom: BorderSide(color: colors.border)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AuditTagPill(
                            label: session.code,
                            palette: colors.indigo,
                          ),
                          const SizedBox(width: 6),
                          if (isDraft)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: colors.panel,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: colors.borderStrong),
                              ),
                              child: Text(
                                session.status.labelAr,
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            )
                          else
                            AuditTagPill(
                              label: session.status.labelAr,
                              palette: statusPal,
                            ),
                          if (session.blindCountMode) ...[
                            const SizedBox(width: 6),
                            AuditTagPill(
                              label: 'جرد أعمى',
                              palette: colors.teal,
                            ),
                          ],
                          const Spacer(),
                          WatadAuditHistoryButton(
                            module: AuditModule.inventory,
                            entityType: 'stocktake_session',
                            entityId: session.id,
                            entityCode: session.code,
                            entityTitle: 'جلسة جرد ${session.code}',
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'إغلاق (Esc)',
                            onPressed: onClose,
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${session.warehouseName} — ${session.scopeLabel}',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'التاريخ: ${_fmtDate(session.sessionDate)} • تم العد: ${session.countedLines}/${session.totalLines} • المنشئ: ${session.createdBy}',
                        style: context.tabularStyle(
                          textTheme.labelSmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!hideVariances)
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              AuditTagPill(
                                label: 'مطابق: ${session.matchedLines}',
                                palette: colors.emerald,
                              ),
                              AuditTagPill(
                                label: 'عجز: ${session.shortageLines}',
                                palette: colors.rose,
                              ),
                              AuditTagPill(
                                label: 'زيادة: ${session.surplusLines}',
                                palette: colors.blue,
                              ),
                              if (session.uncountedLines > 0)
                                AuditTagPill(
                                  label: 'لم يُعد: ${session.uncountedLines}',
                                  palette: colors.amber,
                                ),
                            ],
                          )
                        else
                          AuditTagPill(
                            label: 'وضع الجرد الأعمى نشط — الرصيد الدفتري والفروقات مخفية',
                            palette: colors.teal,
                          ),
                        if (session.notes != null &&
                            session.notes!.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: colors.border),
                            ),
                            child: Text(
                              'ملاحظات: ${session.notes}',
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Text(
                          'الأصناف (${session.lines.length} صنف)',
                          style: context.tabularStyle(
                            textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: colors.border),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < session.lines.length; i++) ...[
                                () {
                                  final l = session.lines[i];
                                  final v = l.varianceQty;
                                  final pal = !l.isCounted
                                      ? colors.amber
                                      : (l.hasShortage
                                          ? colors.rose
                                          : (l.hasSurplus
                                              ? colors.blue
                                              : colors.emerald));
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                l.productName,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Text(
                                                hideVariances
                                                    ? 'كود ${l.productCode} • معدود: ${l.isCounted ? _fmtQty(l.countedQty) : "لم يُعد"} ${l.unitName}'
                                                    : 'كود ${l.productCode} • دفتري: ${_fmtQty(l.systemQtySnapshot)} • فعلي: ${l.isCounted ? _fmtQty(l.countedQty) : "لم يُعد"}',
                                                style: context.tabularStyle(
                                                  textTheme.labelSmall?.copyWith(
                                                    color: colors.textMuted,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        if (!hideVariances)
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: pal.tintBg,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  border: Border.all(
                                                    color: pal.tintBorder,
                                                  ),
                                                ),
                                                child: Text(
                                                  !l.isCounted
                                                      ? 'لم يُعد'
                                                      : (v == 0
                                                          ? 'مطابق'
                                                          : (v > 0
                                                              ? '+${_fmtQty(v)}'
                                                              : _fmtQty(v))),
                                                  style: context.tabularStyle(
                                                    textTheme.labelSmall
                                                        ?.copyWith(
                                                      color: pal.primary,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              if (l.isCounted && v != 0)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    top: 2,
                                                  ),
                                                  child: Text(
                                                    '${WatadProduct.formatNumber(l.varianceCostValue)} ج.م',
                                                    style: context.tabularStyle(
                                                      textTheme.labelSmall
                                                          ?.copyWith(
                                                        color: pal.primary,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  );
                                }(),
                                if (i + 1 < session.lines.length)
                                  Divider(height: 1, color: colors.border),
                              ],
                            ],
                          ),
                        ),
                        if (!hideVariances) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: session.netVarianceCostValue < 0
                                  ? colors.rose.tintBg
                                  : colors.emerald.tintBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: session.netVarianceCostValue < 0
                                    ? colors.rose.tintBorder
                                    : colors.emerald.tintBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'صافي قيمة الفروقات:',
                                  style: textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${WatadProduct.formatNumber(session.netVarianceCostValue)} ج.م',
                                  style: context.tabularStyle(
                                    textTheme.titleSmall?.copyWith(
                                      color: session.netVarianceCostValue < 0
                                          ? colors.rose.primary
                                          : colors.emerald.primary,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Footer
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(top: BorderSide(color: colors.border)),
                  ),
                  child: Row(
                    children: [
                      if ((isDraft || isCounting) && onOpenEditor != null)
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: onOpenEditor,
                            icon: const Icon(Icons.qr_code_scanner, size: 15),
                            label: Text(
                              isCounting
                                  ? 'استكمال الجرد بالباركود'
                                  : 'فتح الجلسة وبدء الجرد',
                            ),
                          ),
                        )
                      else if (onOpenEditor != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onOpenEditor,
                            icon:
                                const Icon(Icons.visibility_outlined, size: 15),
                            label: const Text('استعراض جلسة الجرد'),
                          ),
                        ),
                      if (onDuplicate != null) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: onDuplicate,
                          icon: const Icon(Icons.copy_outlined, size: 15),
                          label: const Text('نسخ'),
                        ),
                      ],
                    ],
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
