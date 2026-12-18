import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

import '../../../audit/presentation/widgets/audit_ui_helpers.dart';
import '../../../products/models/product_models.dart';
import '../../models/purchase_invoice_models.dart';
import '../../utils/goods_receipt_engine.dart';

@immutable
class PostInvoicePriceReviewResult {
  const PostInvoicePriceReviewResult({
    required this.updatedLines,
    required this.applySellingPriceUpdates,
  });

  final List<PurchaseInvoiceLine> updatedLines;
  final bool applySellingPriceUpdates;
}

/// Pre-posting review modal triggered when any line has a retail price change,
/// below-cost alert, supplier cost increase, or 3-Way Match warning.
class PostInvoicePriceReviewDialog extends StatefulWidget {
  const PostInvoicePriceReviewDialog({
    super.key,
    required this.lines,
    this.threeWayMatchIssues = const <ThreeWayMatchIssue>[],
  });

  final List<PurchaseInvoiceLine> lines;
  final List<ThreeWayMatchIssue> threeWayMatchIssues;

  @override
  State<PostInvoicePriceReviewDialog> createState() =>
      _PostInvoicePriceReviewDialogState();
}

class _PostInvoicePriceReviewDialogState
    extends State<PostInvoicePriceReviewDialog> {
  late List<PurchaseInvoiceLine> _lines;
  late final Map<String, TextEditingController> _priceCtrls;
  late bool _applyPriceUpdates;

  @override
  void initState() {
    super.initState();
    _lines = List<PurchaseInvoiceLine>.from(widget.lines);
    _priceCtrls = {
      for (final l in _lines)
        l.lineId: TextEditingController(text: l.sellingPrice.toStringAsFixed(2)),
    };
    _applyPriceUpdates = _lines.any((l) => l.hasSellingPriceChanged);
  }

  @override
  void dispose() {
    for (final c in _priceCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _updateLinePrice(int idx, String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null || parsed < 0) return;
    setState(() {
      _lines[idx] = _lines[idx].copyWith(sellingPrice: parsed);
      if (_lines[idx].hasSellingPriceChanged) {
        _applyPriceUpdates = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    final affectedIndices = <int>[
      for (var i = 0; i < _lines.length; i++)
        if (_lines[i].hasSellingPriceChanged ||
            _lines[i].isSellingBelowCost ||
            _lines[i].hasPriceIncrease)
          i,
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.borderStrong),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
        contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.amber.tintBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.amber.tintBorder),
              ),
              child: Icon(
                Icons.price_check_outlined,
                size: 18,
                color: colors.amber.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'مراجعة الأسعار والاعتماد النهائي',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 760,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Impact strip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.blue.tintBg.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: colors.blue.tintBorder),
                ),
                child: Text(
                  'سيتم توليد توريد مخزني تلقائي • تحديث متوسط التكلفة (AVCO) • تحديث رصيد وتارجت المورد • إغلاق/تحديث أوامر الشراء المرتبطة',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colors.blue.primary,
                  ),
                ),
              ),
              if (widget.threeWayMatchIssues.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.amber.tintBg.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: colors.amber.tintBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تنبيهات المطابقة الثلاثية (${widget.threeWayMatchIssues.length})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: colors.amber.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final issue in widget.threeWayMatchIssues.take(4))
                        Text(
                          '• ${issue.productName}: ${issue.titleAr} (${issue.detailsAr})',
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textPrimary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),

              // Review table
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.canvas,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: colors.tableHeader,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(5),
                          ),
                          border: Border(
                            bottom: BorderSide(color: colors.border),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                'الصنف',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'صافي القطعة الجديد',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'سعر البيع بالكتالوج',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'سعر البيع المعتمد',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'الهامش الجديد',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: affectedIndices.length,
                          separatorBuilder: (_, _) =>
                              Divider(height: 1, color: colors.border),
                          itemBuilder: (context, pos) {
                            final idx = affectedIndices[pos];
                            final line = _lines[idx];
                            final belowCost = line.isSellingBelowCost;
                            final marginColor = belowCost
                                ? colors.rose.primary
                                : (line.profitMarginPercent < 10
                                    ? colors.amber.primary
                                    : colors.emerald.primary);

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      line.productName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '${WatadProduct.formatNumber(line.effectivePieceNetCost)} ج.م',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      '${WatadProduct.formatNumber(line.catalogSellingPriceSnapshot)} ج.م',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.textSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        end: 8,
                                      ),
                                      child: SizedBox(
                                        height: 32,
                                        child: TextField(
                                          controller: _priceCtrls[line.lineId],
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                          decoration: InputDecoration(
                                            isDense: true,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 6,
                                            ),
                                            filled: true,
                                            fillColor: colors.surface,
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                              borderSide: BorderSide(
                                                color: colors.borderStrong,
                                              ),
                                            ),
                                          ),
                                          onChanged: (v) =>
                                              _updateLinePrice(idx, v),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Row(
                                      children: [
                                        Text(
                                          '${line.profitMarginPercent.toStringAsFixed(1)}%',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: marginColor,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        if (belowCost) ...[
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: AuditTagPill(
                                              label: 'أقل من التكلفة',
                                              palette: colors.rose,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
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
              const SizedBox(height: 12),

              WatadToggleRow(
                label: 'تحديث أسعار البيع المعدّلة في كروت الأصناف تلقائياً',
                subtitle:
                    'عند التفعيل، سيتم تحديث سعر البيع القطاعي للصنف في قاعدة الأصناف ونقاط البيع فور الاعتماد',
                value: _applyPriceUpdates,
                useSwitch: true,
                onChanged: (v) => setState(() => _applyPriceUpdates = v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('تراجع للمراجعة'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(
              PostInvoicePriceReviewResult(
                updatedLines: _lines,
                applySellingPriceUpdates: _applyPriceUpdates,
              ),
            ),
            icon: const Icon(Icons.check_circle_outline, size: 16),
            label: const Text('تأكيد الحفظ والاعتماد'),
            style: FilledButton.styleFrom(
              backgroundColor: colors.emerald.primary,
              foregroundColor: Colors.white,
              splashFactory: NoSplash.splashFactory,
            ),
          ),
        ],
      ),
    );
  }
}
