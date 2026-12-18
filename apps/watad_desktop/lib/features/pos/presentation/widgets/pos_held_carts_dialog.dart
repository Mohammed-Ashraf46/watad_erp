import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../products/models/product_models.dart';
import '../../models/pos_models.dart';
import '../../providers/pos_provider.dart';

/// Modal displaying Held/Suspended Carts (`F8`) for quick recall or removal.
class PosHeldCartsDialog extends ConsumerWidget {
  const PosHeldCartsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const PosHeldCartsDialog(),
    );
  }

  String _fmtTime(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final heldCarts = ref.watch(posSessionProvider.select((s) => s.heldCarts));
    final notifier = ref.read(posSessionProvider.notifier);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: colors.panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.borderStrong, width: 1),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540, maxHeight: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(10)),
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.pause_circle_outline_rounded,
                      size: 20,
                      color: colors.amber.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'الفواتير المعلقة (F8) — ${heldCarts.length}',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: heldCarts.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'لا توجد فواتير معلقة حالياً.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: heldCarts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final h = heldCarts[idx];
                          final pal = h.mode == PosMode.returnMode
                              ? colors.rose
                              : colors.blue;
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: colors.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            h.label,
                                            style: textTheme.bodySmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: colors.textPrimary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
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
                                              h.mode == PosMode.returnMode
                                                  ? 'مرتجع'
                                                  : 'مبيعات',
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                color: pal.primary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${h.customerName ?? "عميل نقدي"} • ${h.lines.length} صنف • الساعة ${_fmtTime(h.heldAt)}',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colors.textSecondary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${WatadProduct.formatNumber(h.netTotal)} ج.م',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: colors.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                IconButton(
                                  onPressed: () =>
                                      notifier.deleteHeldCart(h.id),
                                  tooltip: 'حذف',
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: colors.rose.primary,
                                  ),
                                ),
                                FilledButton(
                                  onPressed: () {
                                    notifier.recallHeldCart(h.id);
                                    Navigator.of(context).pop();
                                  },
                                  child: const Text('استرجاع'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
