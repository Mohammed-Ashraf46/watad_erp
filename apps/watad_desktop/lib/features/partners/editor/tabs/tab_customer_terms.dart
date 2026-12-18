import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:watad_core/watad_core.dart';
import '../../models/partner_models.dart';
import '../partner_editor_draft.dart';

/// Tab 3: التسعير والائتمان والتوصيل (Visible ONLY when `isCustomer`).
class TabCustomerTerms extends StatefulWidget {
  const TabCustomerTerms({
    super.key,
    required this.controller,
  });

  final PartnerEditorController controller;

  @override
  State<TabCustomerTerms> createState() => _TabCustomerTermsState();
}

class _TabCustomerTermsState extends State<TabCustomerTerms> {
  late final TextEditingController _fixedDiscCtrl;
  late final TextEditingController _creditLimitCtrl;
  late final TextEditingController _graceDaysCtrl;
  late final TextEditingController _loyaltyCodeCtrl;
  late final TextEditingController _loyaltyPointsCtrl;
  late final TextEditingController _cashierNoteCtrl;
  late final TextEditingController _monthlyTargetSalesCtrl;
  late final TextEditingController _yearlyTargetSalesCtrl;

  // Inline add delivery address controllers
  final TextEditingController _addrLabelCtrl = TextEditingController();
  final TextEditingController _addrAreaCtrl = TextEditingController();
  final TextEditingController _addrStreetCtrl = TextEditingController();
  final TextEditingController _addrLandmarkCtrl = TextEditingController();
  final TextEditingController _addrFeeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final d = widget.controller.draft;
    _fixedDiscCtrl = TextEditingController(
      text: d.fixedDiscountPercent.toStringAsFixed(1),
    );
    _creditLimitCtrl = TextEditingController(
      text: d.creditLimit.toStringAsFixed(0),
    );
    _graceDaysCtrl = TextEditingController(text: '${d.creditGraceDays}');
    _loyaltyCodeCtrl = TextEditingController(text: d.loyaltyCardCode);
    _loyaltyPointsCtrl = TextEditingController(text: '${d.loyaltyPoints}');
    _cashierNoteCtrl = TextEditingController(text: d.cashierPopupNote);
    _monthlyTargetSalesCtrl = TextEditingController(
      text: d.performance.monthlyTargetSales.toStringAsFixed(0),
    );
    _yearlyTargetSalesCtrl = TextEditingController(
      text: d.performance.yearlyTargetSales.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _fixedDiscCtrl.dispose();
    _creditLimitCtrl.dispose();
    _graceDaysCtrl.dispose();
    _loyaltyCodeCtrl.dispose();
    _loyaltyPointsCtrl.dispose();
    _cashierNoteCtrl.dispose();
    _monthlyTargetSalesCtrl.dispose();
    _yearlyTargetSalesCtrl.dispose();
    _addrLabelCtrl.dispose();
    _addrAreaCtrl.dispose();
    _addrStreetCtrl.dispose();
    _addrLandmarkCtrl.dispose();
    _addrFeeCtrl.dispose();
    super.dispose();
  }

  void _generateLoyaltyCode() {
    final d = widget.controller.draft;
    final generated = '880${d.code.padLeft(5, '0')}';
    _loyaltyCodeCtrl.text = generated;
    widget.controller.updateDraft(d.copyWith(loyaltyCardCode: generated));
  }

  void _addAddress() {
    final area = _addrAreaCtrl.text.trim();
    if (area.isEmpty) return;
    final label = _addrLabelCtrl.text.trim().isEmpty
        ? 'العنوان'
        : _addrLabelCtrl.text.trim();
    widget.controller.addDeliveryAddress(
      PartnerDeliveryAddress(
        label: label,
        area: area,
        streetDetails: _addrStreetCtrl.text.trim(),
        landmark: _addrLandmarkCtrl.text.trim(),
        deliveryFee: double.tryParse(_addrFeeCtrl.text.trim()) ?? 0,
      ),
    );
    _addrLabelCtrl.clear();
    _addrAreaCtrl.clear();
    _addrStreetCtrl.clear();
    _addrLandmarkCtrl.clear();
    _addrFeeCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final d = widget.controller.draft;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'سياسة التسعير والخصم'),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadDropdownField<CustomerType>(
              label: 'نوع العميل',
              value: d.customerType,
              items: [
                for (final t in CustomerType.values)
                  DropdownMenuItem(value: t, child: Text(t.labelAr)),
              ],
              onChanged: (v) {
                if (v != null) {
                  widget.controller.updateDraft(d.copyWith(customerType: v));
                }
              },
            ),
            second: WatadDropdownField<PriceTier>(
              label: 'شريحة التسعير',
              value: d.priceTier,
              items: [
                for (final t in PriceTier.values)
                  DropdownMenuItem(value: t, child: Text(t.labelAr)),
              ],
              onChanged: (v) {
                if (v != null) {
                  widget.controller.updateDraft(d.copyWith(priceTier: v));
                }
              },
            ),
          ),
          const SizedBox(height: 16),

          WatadTextField(
            controller: _fixedDiscCtrl,
            label: 'نسبة خصم ثابتة %',
            keyboardType: TextInputType.number,
            textStyle: context.tabularStyle(textTheme.bodyMedium),
            onChanged: (v) => widget.controller.updateDraft(
              d.copyWith(
                fixedDiscountPercent: double.tryParse(v.trim()) ?? 0,
              ),
            ),
          ),

          const SizedBox(height: 22),
          const WatadFormSection(title: 'ضوابط البيع الآجل والائتمان'),
          const SizedBox(height: 16),

          WatadToggleRow(
            label: 'تفعيل البيع الآجل',
            value: d.allowCredit,
            onChanged: (v) => widget.controller.updateDraft(
              d.copyWith(allowCredit: v),
            ),
          ),
          if (d.allowCredit) ...[
            const SizedBox(height: 16),
            _ResponsivePair(
              first: WatadTextField(
                controller: _creditLimitCtrl,
                label: 'حد الائتمان (ج.م)',
                keyboardType: TextInputType.number,
                textStyle: context.tabularStyle(textTheme.bodyMedium),
                onChanged: (v) => widget.controller.updateDraft(
                  d.copyWith(creditLimit: double.tryParse(v.trim()) ?? 0),
                ),
              ),
              second: WatadTextField(
                controller: _graceDaysCtrl,
                label: 'فترة السماح للسداد (أيام)',
                keyboardType: TextInputType.number,
                textStyle: context.tabularStyle(textTheme.bodyMedium),
                onChanged: (v) => widget.controller.updateDraft(
                  d.copyWith(creditGraceDays: int.tryParse(v.trim()) ?? 0),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _ResponsivePair(
              first: WatadDropdownField<CreditOverLimitAction>(
                label: 'الإجراء على الكاشير عند تجاوز الحد',
                value: d.creditOverLimitAction,
                items: [
                  for (final a in CreditOverLimitAction.values)
                    DropdownMenuItem(value: a, child: Text(a.labelAr)),
                ],
                onChanged: (v) {
                  if (v != null) {
                    widget.controller.updateDraft(
                      d.copyWith(creditOverLimitAction: v),
                    );
                  }
                },
              ),
              second: WatadToggleRow(
                label: 'تجميد البيع الآجل مؤقتاً',
                value: d.creditFrozen,
                onChanged: (v) => widget.controller.updateDraft(
                  d.copyWith(creditFrozen: v),
                ),
              ),
            ),
          ],

          const SizedBox(height: 22),
          const WatadFormSection(title: 'الولاء وتنبيه الكاشير والتارجت'),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _loyaltyCodeCtrl,
              label: 'كود كارت الولاء',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              suffixIcon: IconButton(
                onPressed: _generateLoyaltyCode,
                tooltip: 'توليد كود كارت الولاء',
                icon: const Icon(Icons.autorenew, size: 16),
              ),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(loyaltyCardCode: v.trim()),
              ),
            ),
            second: WatadTextField(
              controller: _loyaltyPointsCtrl,
              label: 'رصيد النقاط',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(loyaltyPoints: int.tryParse(v.trim()) ?? 0),
              ),
            ),
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.amber.tintBg,
              border: Border.all(color: colors.amber.tintBorder, width: 1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: WatadTextField(
              controller: _cashierNoteCtrl,
              label: 'ملاحظة منبثقة للكاشير عند البيع',
              hintText: 'تظهر تلقائياً على شاشة الكاشير عند اختيار العميل...',
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(cashierPopupNote: v),
              ),
            ),
          ),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _monthlyTargetSalesCtrl,
              label: 'تارجت المبيعات الشهري (اختياري - ج.م)',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(
                  performance: d.performance.copyWith(
                    monthlyTargetSales: double.tryParse(v.trim()) ?? 0,
                  ),
                ),
              ),
            ),
            second: WatadTextField(
              controller: _yearlyTargetSalesCtrl,
              label: 'تارجت المبيعات السنوي (اختياري - ج.م)',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(
                  performance: d.performance.copyWith(
                    yearlyTargetSales: double.tryParse(v.trim()) ?? 0,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 22),
          const WatadFormSection(title: 'جدول عناوين التوصيل'),
          const SizedBox(height: 16),

          Wrap(
            spacing: 10,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 130,
                child: WatadTextField(
                  controller: _addrLabelCtrl,
                  label: 'التسمية',
                  hintText: 'المنزل / المحل',
                ),
              ),
              SizedBox(
                width: 140,
                child: WatadTextField(
                  controller: _addrAreaCtrl,
                  label: 'المنطقة *',
                  hintText: 'مدينة نصر',
                ),
              ),
              SizedBox(
                width: 190,
                child: WatadTextField(
                  controller: _addrStreetCtrl,
                  label: 'تفاصيل الشارع والدور',
                  hintText: '15 شارع عباس العقاد',
                ),
              ),
              SizedBox(
                width: 130,
                child: WatadTextField(
                  controller: _addrLandmarkCtrl,
                  label: 'علامة مميزة',
                  hintText: 'بجوار...',
                ),
              ),
              SizedBox(
                width: 105,
                child: WatadTextField(
                  controller: _addrFeeCtrl,
                  label: 'رسوم التوصيل',
                  hintText: '25',
                  keyboardType: TextInputType.number,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                ),
              ),
              SizedBox(
                height: spacing.controlHeight + 4,
                child: FilledButton.icon(
                  onPressed: _addAddress,
                  icon: const Icon(Icons.add, size: 15),
                  label: const Text('+ إضافة عنوان'),
                ),
              ),
            ],
          ),

          if (d.deliveryAddresses.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < d.deliveryAddresses.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () =>
                                widget.controller.setDefaultAddress(i),
                            tooltip: 'تعيين كعنوان افتراضي',
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            constraints: const BoxConstraints.tightFor(
                              width: 30,
                              height: 30,
                            ),
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              d.deliveryAddresses[i].isDefault
                                  ? Icons.star
                                  : Icons.star_border,
                              size: 16,
                              color: d.deliveryAddresses[i].isDefault
                                  ? colors.emerald.primary
                                  : colors.textMuted,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${d.deliveryAddresses[i].label} — ${d.deliveryAddresses[i].area}',
                                  style: textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (d.deliveryAddresses[i].streetDetails
                                    .isNotEmpty)
                                  Text(
                                    d.deliveryAddresses[i].streetDetails,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            '${WatadPartner.formatNumber(d.deliveryAddresses[i].deliveryFee, decimals: 0)} ج.م',
                            style: context.tabularStyle(textTheme.labelSmall),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () =>
                                widget.controller.removeDeliveryAddress(i),
                            tooltip: 'حذف',
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            constraints: const BoxConstraints.tightFor(
                              width: 30,
                              height: 30,
                            ),
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: colors.rose.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i != d.deliveryAddresses.length - 1)
                      Divider(height: 1, color: colors.border),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResponsivePair extends StatelessWidget {
  const _ResponsivePair({
    required this.first,
    required this.second,
  });

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              first,
              const SizedBox(height: 16),
              second,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: first),
            const SizedBox(width: 14),
            Expanded(child: second),
          ],
        );
      },
    );
  }
}
