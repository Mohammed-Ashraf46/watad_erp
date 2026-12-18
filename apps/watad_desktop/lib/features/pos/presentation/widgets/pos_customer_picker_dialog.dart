import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../partners/models/partner_models.dart';
import '../../../partners/providers/partners_provider.dart';
import '../../../products/models/product_models.dart';

/// Special return type distinguishing canceling vs explicitly resetting to Walk-In.
@immutable
class PosCustomerPickerResult {
  const PosCustomerPickerResult({required this.customer});

  /// `null` means Walk-In Cash Customer (`عميل نقدي (عابر)`).
  final WatadPartner? customer;
}

/// High-speed keyboard-driven Customer Picker (`F6`) for POS.
class PosCustomerPickerDialog extends ConsumerStatefulWidget {
  const PosCustomerPickerDialog({super.key});

  static Future<PosCustomerPickerResult?> show(BuildContext context) {
    return showDialog<PosCustomerPickerResult>(
      context: context,
      builder: (_) => const PosCustomerPickerDialog(),
    );
  }

  @override
  ConsumerState<PosCustomerPickerDialog> createState() =>
      _PosCustomerPickerDialogState();
}

class _PosCustomerPickerDialogState
    extends ConsumerState<PosCustomerPickerDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  int _highlightIdx = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final q = _searchCtrl.text.trim().toLowerCase();
    final customers = ref.watch(partnersProvider).where((p) {
      if (!p.isActive || !p.isCustomer) return false;
      if (q.isEmpty) return true;
      return p.nameAr.toLowerCase().contains(q) ||
          p.code.toLowerCase().contains(q) ||
          p.phone.toLowerCase().contains(q);
    }).toList();

    final safeIdx =
        customers.isEmpty ? 0 : _highlightIdx.clamp(0, customers.length - 1);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () {
            if (customers.isEmpty) return;
            setState(() => _highlightIdx = (safeIdx + 1) % customers.length);
          },
          const SingleActivator(LogicalKeyboardKey.arrowUp): () {
            if (customers.isEmpty) return;
            setState(
              () => _highlightIdx =
                  (safeIdx - 1 + customers.length) % customers.length,
            );
          },
          const SingleActivator(LogicalKeyboardKey.enter): () {
            if (customers.isEmpty) return;
            Navigator.of(context).pop(
              PosCustomerPickerResult(customer: customers[safeIdx]),
            );
          },
        },
        child: Dialog(
          backgroundColor: colors.panel,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: colors.borderStrong, width: 1),
          ),
          child: SizedBox(
            width: 620,
            height: 500,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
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
                        Icons.person_search_outlined,
                        size: 20,
                        color: colors.blue.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'اختيار العميل (F6)',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).pop(
                          const PosCustomerPickerResult(customer: null),
                        ),
                        icon: const Icon(Icons.person_outline, size: 15),
                        label: const Text('عميل نقدي (عابر)'),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: WatadTextField(
                    label: 'بحث عن العميل',
                    controller: _searchCtrl,
                    focusNode: _searchFocus,
                    hintText: 'ابحث بالاسم أو الكود الرقمي أو الهاتف...',
                    prefixIcon: const Icon(Icons.search, size: 17),
                    onChanged: (_) => setState(() => _highlightIdx = 0),
                    onSubmitted: (_) {
                      if (customers.isNotEmpty) {
                        Navigator.of(context).pop(
                          PosCustomerPickerResult(customer: customers[safeIdx]),
                        );
                      }
                    },
                  ),
                ),

                Expanded(
                  child: customers.isEmpty
                      ? Center(
                          child: Text(
                            'لا يوجد عميل مطابق للبحث الحالي.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        )
                      : RepaintBoundary(
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            itemCount: customers.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, idx) {
                              final c = customers[idx];
                              final highlighted = idx == safeIdx;
                              return InkWell(
                                onTap: () => Navigator.of(context).pop(
                                  PosCustomerPickerResult(customer: c),
                                ),
                                splashFactory: NoSplash.splashFactory,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: highlighted
                                        ? colors.blue.tintBg
                                        : colors.surface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: highlighted
                                          ? colors.blue.primary
                                          : colors.border,
                                      width: highlighted ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.panel,
                                          borderRadius:
                                              BorderRadius.circular(5),
                                          border:
                                              Border.all(color: colors.border),
                                        ),
                                        child: Text(
                                          c.code,
                                          style:
                                              textTheme.labelSmall?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              c.nameAr,
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                color: colors.textPrimary,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              'هاتف: ${c.phone.isEmpty ? "—" : c.phone} • حد الائتمان: ${WatadProduct.formatNumber(c.creditLimit)} ج.م',
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                color: colors.textSecondary,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            '${WatadProduct.formatNumber(c.receivableBalance)} ج.م',
                                            style:
                                                textTheme.bodySmall?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: c.receivableBalance > 0
                                                  ? colors.amber.primary
                                                  : colors.textPrimary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            'المديونية',
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: colors.textMuted,
                                            ),
                                          ),
                                        ],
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
    );
  }
}
