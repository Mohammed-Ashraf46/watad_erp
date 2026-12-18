import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../../../src/workspace/workspace_notifier.dart';
import '../../../products/providers/products_provider.dart';
import '../../models/partner_models.dart';
import '../partner_editor_draft.dart';

/// Tab 2: التوريد والمناديب والخصومات (Visible ONLY when `isSupplier`).
class TabSupplierTerms extends ConsumerStatefulWidget {
  const TabSupplierTerms({
    super.key,
    required this.controller,
  });

  final PartnerEditorController controller;

  @override
  ConsumerState<TabSupplierTerms> createState() => _TabSupplierTermsState();
}

class _TabSupplierTermsState extends ConsumerState<TabSupplierTerms> {
  static const List<String> _weekdays = [
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  late final TextEditingController _payDaysCtrl;
  late final TextEditingController _invDiscCtrl;
  late final TextEditingController _earlyDiscCtrl;
  late final TextEditingController _monthlyTargetCtrl;
  late final TextEditingController _yearlyTargetCtrl;
  late final TextEditingController _bonusPctCtrl;
  late final TextEditingController _agreementNotesCtrl;

  // Inline add contact controllers
  final TextEditingController _contactNameCtrl = TextEditingController();
  final TextEditingController _contactRoleCtrl = TextEditingController();
  final TextEditingController _contactPhoneCtrl = TextEditingController();
  final TextEditingController _contactWhatsappCtrl = TextEditingController();
  bool _contactPrimary = false;

  @override
  void initState() {
    super.initState();
    final d = widget.controller.draft;
    final r = d.rebateAgreement;
    _payDaysCtrl = TextEditingController(text: '${d.paymentDays}');
    _invDiscCtrl = TextEditingController(
      text: r.invoiceDiscountPercent.toStringAsFixed(1),
    );
    _earlyDiscCtrl = TextEditingController(
      text: r.earlyPaymentDiscountPercent.toStringAsFixed(1),
    );
    _monthlyTargetCtrl = TextEditingController(
      text: r.monthlyTarget.toStringAsFixed(0),
    );
    _yearlyTargetCtrl = TextEditingController(
      text: r.yearlyTarget.toStringAsFixed(0),
    );
    _bonusPctCtrl = TextEditingController(
      text: r.targetBonusPercent.toStringAsFixed(1),
    );
    _agreementNotesCtrl = TextEditingController(text: r.agreementNotes);
  }

  @override
  void dispose() {
    _payDaysCtrl.dispose();
    _invDiscCtrl.dispose();
    _earlyDiscCtrl.dispose();
    _monthlyTargetCtrl.dispose();
    _yearlyTargetCtrl.dispose();
    _bonusPctCtrl.dispose();
    _agreementNotesCtrl.dispose();
    _contactNameCtrl.dispose();
    _contactRoleCtrl.dispose();
    _contactPhoneCtrl.dispose();
    _contactWhatsappCtrl.dispose();
    super.dispose();
  }

  void _addContact() {
    final name = _contactNameCtrl.text.trim();
    if (name.isEmpty) return;
    widget.controller.addContact(
      PartnerContactPerson(
        name: name,
        roleTitle: _contactRoleCtrl.text.trim().isEmpty
            ? 'مندوب مبيعات'
            : _contactRoleCtrl.text.trim(),
        phone: _contactPhoneCtrl.text.trim(),
        whatsapp: _contactWhatsappCtrl.text.trim(),
        isPrimary: _contactPrimary,
      ),
    );
    _contactNameCtrl.clear();
    _contactRoleCtrl.clear();
    _contactPhoneCtrl.clear();
    _contactWhatsappCtrl.clear();
    setState(() => _contactPrimary = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final d = widget.controller.draft;
    final r = d.rebateAgreement;

    final expectedYearlyBonus =
        r.yearlyTarget > 0 && r.targetBonusPercent > 0
            ? r.yearlyTarget * (r.targetBonusPercent / 100)
            : 0.0;

    final productsState = ref.watch(productsProvider);
    final linkedProducts = widget.controller.isNewMode
        ? const []
        : productsState.products
            .where(
              (p) => p.suppliers.any(
                (s) => s.supplierName.trim() == d.nameAr.trim(),
              ),
            )
            .toList(growable: false);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'ملف التوريد وجدول الزيارات'),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadDropdownField<SupplierType>(
              label: 'نوع المورد',
              value: d.supplierType,
              items: [
                for (final t in SupplierType.values)
                  DropdownMenuItem(value: t, child: Text(t.labelAr)),
              ],
              onChanged: (v) {
                if (v != null) {
                  widget.controller.updateDraft(d.copyWith(supplierType: v));
                }
              },
            ),
            second: WatadDropdownField<PaymentPolicy>(
              label: 'سياسة السداد',
              value: d.paymentPolicy,
              items: [
                for (final p in PaymentPolicy.values)
                  DropdownMenuItem(value: p, child: Text(p.labelAr)),
              ],
              onChanged: (v) {
                if (v != null) {
                  widget.controller.updateDraft(d.copyWith(paymentPolicy: v));
                }
              },
            ),
          ),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _payDaysCtrl,
              label: 'مدة السداد (أيام)',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(paymentDays: int.tryParse(v.trim()) ?? 0),
              ),
            ),
            second: WatadLabeledField(
              label: 'أيام زيارة المندوب / التوريد',
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final day in _weekdays)
                    FilterChip(
                      label: Text(day),
                      selected: d.visitDays.contains(day),
                      onSelected: (sel) {
                        final list = List<String>.from(d.visitDays);
                        if (sel) {
                          if (!list.contains(day)) list.add(day);
                        } else {
                          list.remove(day);
                        }
                        widget.controller.updateDraft(
                          d.copyWith(visitDays: list),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),
          const WatadFormSection(title: 'التعاقدات والخصومات والتارجت'),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _invDiscCtrl,
              label: 'خصم فاتورة ثابت %',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(
                  rebateAgreement: r.copyWith(
                    invoiceDiscountPercent: double.tryParse(v.trim()) ?? 0,
                  ),
                ),
              ),
            ),
            second: WatadTextField(
              controller: _earlyDiscCtrl,
              label: 'خصم تعجيل سداد %',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(
                  rebateAgreement: r.copyWith(
                    earlyPaymentDiscountPercent:
                        double.tryParse(v.trim()) ?? 0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _monthlyTargetCtrl,
              label: 'تارجت المشتريات الشهري (ج.م)',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(
                  rebateAgreement: r.copyWith(
                    monthlyTarget: double.tryParse(v.trim()) ?? 0,
                  ),
                ),
              ),
            ),
            second: WatadTextField(
              controller: _yearlyTargetCtrl,
              label: 'تارجت المشتريات السنوي (ج.م)',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(
                  rebateAgreement: r.copyWith(
                    yearlyTarget: double.tryParse(v.trim()) ?? 0,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _bonusPctCtrl,
              label: 'نسبة البونص / الخصم الخلفي %',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(
                  rebateAgreement: r.copyWith(
                    targetBonusPercent: double.tryParse(v.trim()) ?? 0,
                  ),
                ),
              ),
            ),
            second: WatadTextField(
              controller: _agreementNotesCtrl,
              label: 'شروط التعاقد وملاحظات البونص',
              hintText: 'تفاصيل صرف البونص والخصم الخلفي...',
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(
                  rebateAgreement: r.copyWith(agreementNotes: v),
                ),
              ),
            ),
          ),

          if (expectedYearlyBonus > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colors.emerald.tintBg,
                border: Border.all(color: colors.emerald.tintBorder, width: 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'البونص المتوقع عند تحقيق التارجت السنوي: ${WatadPartner.formatNumber(expectedYearlyBonus)} ج.م',
                style: context.tabularStyle(
                  textTheme.labelMedium?.copyWith(
                    color: colors.emerald.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 22),
          const WatadFormSection(title: 'جدول المناديب وجهات الاتصال'),
          const SizedBox(height: 16),

          Wrap(
            spacing: 10,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 170,
                child: WatadTextField(
                  controller: _contactNameCtrl,
                  label: 'اسم المندوب',
                  hintText: 'أحمد محمود',
                ),
              ),
              SizedBox(
                width: 145,
                child: WatadTextField(
                  controller: _contactRoleCtrl,
                  label: 'الصفة الوظيفية',
                  hintText: 'مندوب مبيعات',
                ),
              ),
              SizedBox(
                width: 130,
                child: WatadTextField(
                  controller: _contactPhoneCtrl,
                  label: 'الموبايل',
                  hintText: '01000000000',
                  keyboardType: TextInputType.phone,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                ),
              ),
              SizedBox(
                width: 130,
                child: WatadTextField(
                  controller: _contactWhatsappCtrl,
                  label: 'واتساب',
                  hintText: '01000000000',
                  keyboardType: TextInputType.phone,
                  textStyle: context.tabularStyle(textTheme.bodySmall),
                ),
              ),
              SizedBox(
                width: 120,
                child: WatadToggleRow(
                  label: 'رئيسي',
                  value: _contactPrimary,
                  onChanged: (v) => setState(() => _contactPrimary = v),
                ),
              ),
              SizedBox(
                height: spacing.controlHeight + 4,
                child: FilledButton.icon(
                  onPressed: _addContact,
                  icon: const Icon(Icons.add, size: 15),
                  label: const Text('+ إضافة'),
                ),
              ),
            ],
          ),

          if (d.contacts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.border, width: 1),
                borderRadius: BorderRadius.circular(spacing.borderRadius),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < d.contacts.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () =>
                                widget.controller.setPrimaryContact(i),
                            tooltip: 'تعيين كمندوب رئيسي',
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            constraints: const BoxConstraints.tightFor(
                              width: 30,
                              height: 30,
                            ),
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              d.contacts[i].isPrimary
                                  ? Icons.star
                                  : Icons.star_border,
                              size: 16,
                              color: d.contacts[i].isPrimary
                                  ? colors.amber.primary
                                  : colors.textMuted,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.contacts[i].name,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  d.contacts[i].roleTitle,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            d.contacts[i].phone,
                            style: context.tabularStyle(textTheme.labelSmall),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () =>
                                widget.controller.removeContact(i),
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
                    if (i != d.contacts.length - 1)
                      Divider(height: 1, color: colors.border),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 22),
          const WatadFormSection(title: 'ضوابط المورد'),
          const SizedBox(height: 12),

          Wrap(
            spacing: 14,
            runSpacing: 10,
            children: [
              SizedBox(
                width: 240,
                child: WatadToggleRow(
                  label: 'يقبل مرتجع منتهي الصلاحية',
                  value: d.acceptsExpiredReturns,
                  onChanged: (v) => widget.controller.updateDraft(
                    d.copyWith(acceptsExpiredReturns: v),
                  ),
                ),
              ),
              SizedBox(
                width: 220,
                child: WatadToggleRow(
                  label: 'إيقاف الشراء مؤقتاً',
                  value: d.purchaseBlocked,
                  onChanged: (v) => widget.controller.updateDraft(
                    d.copyWith(purchaseBlocked: v),
                  ),
                ),
              ),
              SizedBox(
                width: 220,
                child: WatadToggleRow(
                  label: 'إيقاف الصرف المالي مؤقتاً',
                  value: d.payoutBlocked,
                  onChanged: (v) => widget.controller.updateDraft(
                    d.copyWith(payoutBlocked: v),
                  ),
                ),
              ),
            ],
          ),

          if (!widget.controller.isNewMode) ...[
            const SizedBox(height: 22),
            const WatadFormSection(title: 'الأصناف المرتبطة بهذا المورد'),
            const SizedBox(height: 12),
            if (linkedProducts.isEmpty)
              Text(
                'لا توجد أصناف مرتبطة بهذا المورد حالياً.',
                style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.border, width: 1),
                  borderRadius: BorderRadius.circular(spacing.borderRadius),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < linkedProducts.length; i++) ...[
                      InkWell(
                        onTap: () {
                          final prod = linkedProducts[i];
                          ref
                              .read(workspaceProvider.notifier)
                              .openProductEditorTab(
                                productId: prod.id,
                                titleOverride: 'تعديل: ${prod.nameAr}',
                              );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Text(
                                linkedProducts[i].itemCode,
                                style: context.tabularStyle(
                                  textTheme.labelSmall?.copyWith(
                                    color: colors.blue.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  linkedProducts[i].nameAr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${WatadPartner.formatNumber(linkedProducts[i].baseUnit.salePrice)} ج.م',
                                style: context.tabularStyle(
                                  textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (i != linkedProducts.length - 1)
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
