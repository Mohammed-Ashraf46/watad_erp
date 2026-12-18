import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../models/partner_models.dart';
import '../providers/partner_groups_provider.dart';
import 'partner_editor_draft.dart';

/// Quick Add Mode (`إدخال سريع`) — Fast daily partner entry sharing the exact
/// same [PartnerEditorController] state as Full Mode.
class PartnerQuickAddPanel extends ConsumerStatefulWidget {
  const PartnerQuickAddPanel({
    super.key,
    required this.controller,
  });

  final PartnerEditorController controller;

  @override
  ConsumerState<PartnerQuickAddPanel> createState() =>
      _PartnerQuickAddPanelState();
}

class _PartnerQuickAddPanelState extends ConsumerState<PartnerQuickAddPanel> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _extraDescCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _whatsappCtrl;
  late final TextEditingController _supDiscountCtrl;
  late final TextEditingController _openingPayableCtrl;
  late final TextEditingController _creditLimitCtrl;
  late final TextEditingController _deliveryAreaCtrl;

  @override
  void initState() {
    super.initState();
    final d = widget.controller.draft;
    _codeCtrl = TextEditingController(text: d.code);
    _nameCtrl = TextEditingController(text: d.nameAr);
    _extraDescCtrl = TextEditingController(text: d.extraDescription);
    _phoneCtrl = TextEditingController(text: d.phone);
    _whatsappCtrl = TextEditingController(text: d.whatsapp);
    _supDiscountCtrl = TextEditingController(
      text: d.rebateAgreement.invoiceDiscountPercent.toStringAsFixed(1),
    );
    _openingPayableCtrl = TextEditingController(
      text: d.payableBalance.toStringAsFixed(2),
    );
    _creditLimitCtrl = TextEditingController(
      text: d.creditLimit.toStringAsFixed(0),
    );
    _deliveryAreaCtrl = TextEditingController(
      text: d.defaultDeliveryAddress?.area ?? '',
    );
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _extraDescCtrl.dispose();
    _phoneCtrl.dispose();
    _whatsappCtrl.dispose();
    _supDiscountCtrl.dispose();
    _openingPayableCtrl.dispose();
    _creditLimitCtrl.dispose();
    _deliveryAreaCtrl.dispose();
    super.dispose();
  }

  void _syncFieldValues() {
    final d = widget.controller.draft;
    if (_codeCtrl.text != d.code) _codeCtrl.text = d.code;
  }

  @override
  Widget build(BuildContext context) {
    _syncFieldValues();
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final groups = ref.watch(partnerGroupsProvider);
    final supplierGroups = groups
        .where((g) => g.kind == PartnerGroupKind.supplierGroup)
        .toList(growable: false);
    final customerGroups = groups
        .where((g) => g.kind == PartnerGroupKind.customerGroup)
        .toList(growable: false);
    final d = widget.controller.draft;
    final dupPhone = widget.controller.duplicatePhonePartnerName;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'الإدخال السريع للشريك التجاري'),
          const SizedBox(height: 16),

          // Role Switcher
          WatadLabeledField(
            label: 'دور الشريك في النظام',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final role in PartnerRole.values)
                  ChoiceChip(
                    label: Text(role.labelAr),
                    selected: d.role == role,
                    onSelected: (_) => widget.controller.setRole(role),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _QuickRow(
            first: WatadTextField(
              controller: _codeCtrl,
              label: 'الكود الرقمي *',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              suffixIcon: IconButton(
                onPressed: () {
                  widget.controller.regenerateCode();
                  _codeCtrl.text = widget.controller.draft.code;
                },
                tooltip: 'توليد كود رقمي تلقائي',
                icon: const Icon(Icons.autorenew, size: 16),
              ),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(code: v.trim()),
              ),
            ),
            second: WatadTextField(
              controller: _nameCtrl,
              label: 'الاسم الكامل / اسم الشركة *',
              hintText: 'مثال: شركة النيل للتوزيع',
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(nameAr: v),
              ),
            ),
          ),
          const SizedBox(height: 16),

          WatadTextField(
            controller: _extraDescCtrl,
            label: 'وصف إضافي',
            hintText: 'مثال: موزع رسمي لمنطقة الدلتا - توريد يومي',
            maxLines: 2,
            onChanged: (v) => widget.controller.updateDraft(
              d.copyWith(extraDescription: v),
            ),
          ),
          const SizedBox(height: 16),

          _QuickRow(
            first: WatadTextField(
              controller: _phoneCtrl,
              label: 'رقم الموبايل الرئيسي',
              hintText: '01000000000',
              keyboardType: TextInputType.phone,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(phone: v.trim()),
              ),
            ),
            second: WatadTextField(
              controller: _whatsappCtrl,
              label: 'رقم الواتساب',
              hintText: '01000000000',
              keyboardType: TextInputType.phone,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(whatsapp: v.trim()),
              ),
            ),
          ),
          if (dupPhone != null) ...[
            const SizedBox(height: 8),
            Text(
              'تنبيه: رقم الموبايل مسجل مسبقاً لدى ($dupPhone).',
              style: textTheme.labelSmall?.copyWith(color: colors.amber.primary),
            ),
          ],

          if (d.isSupplier) ...[
            const SizedBox(height: 20),
            const WatadFormSection(title: 'إعدادات المورد السريعة'),
            const SizedBox(height: 16),
            _QuickRow(
              first: WatadDropdownField<String?>(
                label: 'مجموعة الموردين',
                value: supplierGroups.any((g) => g.id == d.supplierGroupId)
                    ? d.supplierGroupId
                    : null,
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('بدون مجموعة'),
                  ),
                  for (final g in supplierGroups)
                    DropdownMenuItem<String?>(
                      value: g.id,
                      child: Text('${g.code} ${g.nameAr}'),
                    ),
                ],
                onChanged: (id) {
                  final grp = widget.controller.groupById(id);
                  widget.controller.setSupplierGroup(grp);
                  _supDiscountCtrl.text = widget
                      .controller.draft.rebateAgreement.invoiceDiscountPercent
                      .toStringAsFixed(1);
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
                    widget.controller.updateDraft(
                      d.copyWith(paymentPolicy: v),
                    );
                  }
                },
              ),
            ),
            const SizedBox(height: 16),
            _QuickRow(
              first: WatadTextField(
                controller: _supDiscountCtrl,
                label: 'خصم فاتورة ثابت %',
                keyboardType: TextInputType.number,
                textStyle: context.tabularStyle(textTheme.bodyMedium),
                onChanged: (v) => widget.controller.updateDraft(
                  d.copyWith(
                    rebateAgreement: d.rebateAgreement.copyWith(
                      invoiceDiscountPercent: double.tryParse(v.trim()) ?? 0,
                    ),
                  ),
                ),
              ),
              second: WatadTextField(
                controller: _openingPayableCtrl,
                label: 'الرصيد الافتتاحي المستحق للمورد (ج.م)',
                readOnly: !widget.controller.isNewMode,
                keyboardType: TextInputType.number,
                textStyle: context.tabularStyle(textTheme.bodyMedium),
                onChanged: (v) => widget.controller.updateDraft(
                  d.copyWith(
                    payableBalance: double.tryParse(v.trim()) ?? 0,
                  ),
                ),
              ),
            ),
          ],

          if (d.isCustomer) ...[
            const SizedBox(height: 20),
            const WatadFormSection(title: 'إعدادات العميل السريعة'),
            const SizedBox(height: 16),
            _QuickRow(
              first: WatadDropdownField<String?>(
                label: 'مجموعة العملاء',
                value: customerGroups.any((g) => g.id == d.customerGroupId)
                    ? d.customerGroupId
                    : null,
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('بدون مجموعة'),
                  ),
                  for (final g in customerGroups)
                    DropdownMenuItem<String?>(
                      value: g.id,
                      child: Text('${g.code} ${g.nameAr}'),
                    ),
                ],
                onChanged: (id) {
                  final grp = widget.controller.groupById(id);
                  widget.controller.setCustomerGroup(grp);
                  _creditLimitCtrl.text =
                      widget.controller.draft.creditLimit.toStringAsFixed(0);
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
            _QuickRow(
              first: WatadToggleRow(
                label: 'تفعيل البيع الآجل',
                value: d.allowCredit,
                onChanged: (v) => widget.controller.updateDraft(
                  d.copyWith(allowCredit: v),
                ),
              ),
              second: WatadTextField(
                controller: _creditLimitCtrl,
                label: 'حد الائتمان (ج.م)',
                readOnly: !d.allowCredit,
                keyboardType: TextInputType.number,
                textStyle: context.tabularStyle(textTheme.bodyMedium),
                onChanged: (v) => widget.controller.updateDraft(
                  d.copyWith(creditLimit: double.tryParse(v.trim()) ?? 0),
                ),
              ),
            ),
            const SizedBox(height: 16),
            WatadTextField(
              controller: _deliveryAreaCtrl,
              label: 'منطقة التوصيل الافتراضية',
              hintText: 'مثال: مصر الجديدة / مدينة نصر',
              onChanged: (v) {
                final area = v.trim();
                final list = List<PartnerDeliveryAddress>.from(
                  d.deliveryAddresses,
                );
                if (area.isEmpty) return;
                if (list.isEmpty) {
                  list.add(
                    PartnerDeliveryAddress(
                      label: 'العنوان الرئيسي',
                      area: area,
                      isDefault: true,
                    ),
                  );
                } else {
                  final idx = list.indexWhere((a) => a.isDefault);
                  final targetIdx = idx >= 0 ? idx : 0;
                  list[targetIdx] = list[targetIdx].copyWith(area: area);
                }
                widget.controller.updateDraft(
                  d.copyWith(deliveryAddresses: list),
                );
              },
            ),
          ],

          const SizedBox(height: 20),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => widget.controller.setQuickMode(false),
              icon: const Icon(Icons.tune_outlined, size: 16),
              label: const Text('فتح التبويبات الكاملة والتفاصيل المتقدمة'),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickRow extends StatelessWidget {
  const _QuickRow({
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
