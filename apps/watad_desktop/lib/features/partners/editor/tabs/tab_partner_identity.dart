import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../../models/partner_models.dart';
import '../../providers/partner_groups_provider.dart';
import '../../providers/partners_provider.dart';
import '../partner_editor_draft.dart';

/// Tab 1: الهوية والتصنيف والوصف (Always visible).
class TabPartnerIdentity extends ConsumerStatefulWidget {
  const TabPartnerIdentity({
    super.key,
    required this.controller,
  });

  final PartnerEditorController controller;

  @override
  ConsumerState<TabPartnerIdentity> createState() =>
      _TabPartnerIdentityState();
}

class _TabPartnerIdentityState extends ConsumerState<TabPartnerIdentity> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameArCtrl;
  late final TextEditingController _tradeNameCtrl;
  late final TextEditingController _extraDescCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _altPhoneCtrl;
  late final TextEditingController _whatsappCtrl;
  late final TextEditingController _govCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _notesCtrl;

  String? _supGroupBanner;
  String? _cusGroupBanner;

  @override
  void initState() {
    super.initState();
    final d = widget.controller.draft;
    _codeCtrl = TextEditingController(text: d.code);
    _nameArCtrl = TextEditingController(text: d.nameAr);
    _tradeNameCtrl = TextEditingController(text: d.tradeName);
    _extraDescCtrl = TextEditingController(text: d.extraDescription);
    _phoneCtrl = TextEditingController(text: d.phone);
    _altPhoneCtrl = TextEditingController(text: d.altPhone);
    _whatsappCtrl = TextEditingController(text: d.whatsapp);
    _govCtrl = TextEditingController(text: d.governorate);
    _addressCtrl = TextEditingController(text: d.address);
    _notesCtrl = TextEditingController(text: d.internalNotes);
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameArCtrl.dispose();
    _tradeNameCtrl.dispose();
    _extraDescCtrl.dispose();
    _phoneCtrl.dispose();
    _altPhoneCtrl.dispose();
    _whatsappCtrl.dispose();
    _govCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final groups = ref.watch(partnerGroupsProvider);
    ref.watch(partnersProvider);

    final supplierGroups = groups
        .where((g) => g.kind == PartnerGroupKind.supplierGroup)
        .toList(growable: false);
    final customerGroups = groups
        .where((g) => g.kind == PartnerGroupKind.customerGroup)
        .toList(growable: false);

    final d = widget.controller.draft;
    if (_codeCtrl.text != d.code) _codeCtrl.text = d.code;
    final dupPhone = widget.controller.duplicatePhonePartnerName;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'الدور والكود والهوية التجارية'),
          const SizedBox(height: 16),

          WatadLabeledField(
            label: 'دور الشريك التجاري',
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

          _ResponsivePair(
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
              controller: _nameArCtrl,
              label: 'الاسم الكامل / اسم الشركة *',
              hintText: 'شركة النيل للتوريدات الغذائية',
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(nameAr: v),
              ),
            ),
          ),
          const SizedBox(height: 16),

          WatadTextField(
            controller: _tradeNameCtrl,
            label: 'الاسم التجاري / الشهرة (اختياري)',
            hintText: 'El Nile Trading Co.',
            onChanged: (v) => widget.controller.updateDraft(
              d.copyWith(tradeName: v),
            ),
          ),
          const SizedBox(height: 16),

          WatadTextField(
            controller: _extraDescCtrl,
            label: 'وصف إضافي',
            hintText:
                'مثال: موزع رسمي لمنطقة الدلتا - توريد يومي للمنتجات المبردة',
            maxLines: 3,
            onChanged: (v) => widget.controller.updateDraft(
              d.copyWith(extraDescription: v),
            ),
          ),

          const SizedBox(height: 20),
          const WatadFormSection(title: 'التصنيف في شجرة المجموعات'),
          const SizedBox(height: 16),

          if (d.isSupplier) ...[
            WatadDropdownField<String?>(
              label: 'مجموعة الموردين (شجرة الموردين)',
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
                widget.controller.setSupplierGroup(
                  grp,
                  applyDefaults: widget.controller.isNewMode,
                );
                setState(() {
                  _supGroupBanner = grp == null
                      ? null
                      : 'المجموعة (${grp.code} ${grp.nameAr}): ${grp.defaultPaymentPolicy.labelAr} (${grp.defaultPaymentDays} يوم) • خصم ${grp.defaultInvoiceDiscountPercent.toStringAsFixed(1)}%';
                });
              },
            ),
            if (_supGroupBanner != null) ...[
              const SizedBox(height: 8),
              _InheritanceBanner(
                text: _supGroupBanner!,
                palette: colors.blue,
                showApplyBtn: !widget.controller.isNewMode &&
                    d.supplierGroupId != null,
                onApply: () {
                  final grp = widget.controller.groupById(d.supplierGroupId);
                  if (grp != null) {
                    widget.controller.applySupplierGroupDefaults(grp);
                  }
                },
              ),
            ],
            const SizedBox(height: 16),
          ],

          if (d.isCustomer) ...[
            WatadDropdownField<String?>(
              label: 'مجموعة العملاء (شجرة العملاء)',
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
                widget.controller.setCustomerGroup(
                  grp,
                  applyDefaults: widget.controller.isNewMode,
                );
                setState(() {
                  _cusGroupBanner = grp == null
                      ? null
                      : 'المجموعة (${grp.code} ${grp.nameAr}): شريحة ${grp.defaultPriceTier.labelAr} • ${grp.defaultAllowCredit ? 'آجل (${WatadPartner.formatNumber(grp.defaultCreditLimit, decimals: 0)} ج.م)' : 'نقدي'} • خصم ${grp.defaultDiscountPercent.toStringAsFixed(1)}%';
                });
              },
            ),
            if (_cusGroupBanner != null) ...[
              const SizedBox(height: 8),
              _InheritanceBanner(
                text: _cusGroupBanner!,
                palette: colors.teal,
                showApplyBtn: !widget.controller.isNewMode &&
                    d.customerGroupId != null,
                onApply: () {
                  final grp = widget.controller.groupById(d.customerGroupId);
                  if (grp != null) {
                    widget.controller.applyCustomerGroupDefaults(grp);
                  }
                },
              ),
            ],
            const SizedBox(height: 16),
          ],

          const SizedBox(height: 4),
          const WatadFormSection(title: 'بيانات الاتصال والموقع'),
          const SizedBox(height: 16),

          _ResponsivePair(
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
              controller: _altPhoneCtrl,
              label: 'موبايل بديل',
              hintText: '01100000000',
              keyboardType: TextInputType.phone,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(altPhone: v.trim()),
              ),
            ),
          ),
          if (dupPhone != null) ...[
            const SizedBox(height: 6),
            Text(
              'تنبيه: رقم الموبايل مسجل مسبقاً لدى ($dupPhone).',
              style: textTheme.labelSmall?.copyWith(color: colors.amber.primary),
            ),
          ],
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _whatsappCtrl,
              label: 'رقم الواتساب',
              hintText: '01000000000',
              keyboardType: TextInputType.phone,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              suffixIcon: TextButton(
                onPressed: () {
                  final phone = _phoneCtrl.text.trim();
                  _whatsappCtrl.text = phone;
                  widget.controller.updateDraft(d.copyWith(whatsapp: phone));
                },
                child: const Text('نفس الموبايل'),
              ),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(whatsapp: v.trim()),
              ),
            ),
            second: WatadTextField(
              controller: _govCtrl,
              label: 'المحافظة',
              hintText: 'القاهرة',
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(governorate: v.trim()),
              ),
            ),
          ),
          const SizedBox(height: 16),

          WatadTextField(
            controller: _addressCtrl,
            label: 'العنوان التفصيلي',
            hintText: 'المنطقة الصناعية — قطعة 14',
            onChanged: (v) => widget.controller.updateDraft(
              d.copyWith(address: v),
            ),
          ),
          const SizedBox(height: 16),

          WatadTextField(
            controller: _notesCtrl,
            label: 'ملاحظات إدارية داخلية',
            hintText: 'ملاحظات خاصة بفريق الإدارة والمشتريات...',
            maxLines: 2,
            onChanged: (v) => widget.controller.updateDraft(
              d.copyWith(internalNotes: v),
            ),
          ),
        ],
      ),
    );
  }
}

class _InheritanceBanner extends StatelessWidget {
  const _InheritanceBanner({
    required this.text,
    required this.palette,
    required this.showApplyBtn,
    required this.onApply,
  });

  final String text;
  final WatadSemanticPalette palette;
  final bool showApplyBtn;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.primary,
                  fontWeight: FontWeight.w600,
                ),
          ),
          if (showApplyBtn)
            OutlinedButton(
              onPressed: onApply,
              child: const Text('تطبيق افتراضيات المجموعة'),
            ),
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
