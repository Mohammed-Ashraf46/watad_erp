import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:watad_core/watad_core.dart';
import '../../models/partner_models.dart';
import '../partner_editor_draft.dart';

/// Tab 4: المالية والضرائب والبنوك (Always visible).
class TabPartnerFinance extends StatefulWidget {
  const TabPartnerFinance({
    super.key,
    required this.controller,
  });

  final PartnerEditorController controller;

  @override
  State<TabPartnerFinance> createState() => _TabPartnerFinanceState();
}

class _TabPartnerFinanceState extends State<TabPartnerFinance> {
  late final TextEditingController _payableCtrl;
  late final TextEditingController _receivableCtrl;
  late final TextEditingController _taxRegCtrl;
  late final TextEditingController _commRegCtrl;
  late final TextEditingController _withholdingCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _ibanCtrl;
  late final TextEditingController _instapayCtrl;

  @override
  void initState() {
    super.initState();
    final d = widget.controller.draft;
    _payableCtrl = TextEditingController(
      text: d.payableBalance.toStringAsFixed(2),
    );
    _receivableCtrl = TextEditingController(
      text: d.receivableBalance.toStringAsFixed(2),
    );
    _taxRegCtrl = TextEditingController(text: d.taxRegistrationNo);
    _commRegCtrl = TextEditingController(text: d.commercialRegisterNo);
    _withholdingCtrl = TextEditingController(
      text: d.withholdingTaxPercent.toStringAsFixed(1),
    );
    _bankNameCtrl = TextEditingController(text: d.bankName);
    _ibanCtrl = TextEditingController(text: d.iban);
    _instapayCtrl = TextEditingController(text: d.instapayOrWallet);
  }

  @override
  void dispose() {
    _payableCtrl.dispose();
    _receivableCtrl.dispose();
    _taxRegCtrl.dispose();
    _commRegCtrl.dispose();
    _withholdingCtrl.dispose();
    _bankNameCtrl.dispose();
    _ibanCtrl.dispose();
    _instapayCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final d = widget.controller.draft;
    final isNew = widget.controller.isNewMode;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'الأرصدة الافتتاحية والحالية'),
          const SizedBox(height: 16),

          if (d.isSupplier) ...[
            isNew
                ? WatadTextField(
                    controller: _payableCtrl,
                    label: 'الرصيد الافتتاحي / المستحق للمورد (دائن - ج.م)',
                    keyboardType: TextInputType.number,
                    textStyle: context.tabularStyle(textTheme.bodyMedium),
                    onChanged: (v) => widget.controller.updateDraft(
                      d.copyWith(
                        payableBalance: double.tryParse(v.trim()) ?? 0,
                      ),
                    ),
                  )
                : _ProtectedBalanceBadge(
                    label: 'الرصيد الحالي المستحق للمورد (دائن)',
                    value: '${WatadPartner.formatNumber(d.payableBalance)} ج.م',
                    palette: colors.indigo,
                  ),
            const SizedBox(height: 16),
          ],

          if (d.isCustomer) ...[
            isNew
                ? WatadTextField(
                    controller: _receivableCtrl,
                    label: 'الرصيد الافتتاحي / المستحق على العميل (مدين - ج.م)',
                    keyboardType: TextInputType.number,
                    textStyle: context.tabularStyle(textTheme.bodyMedium),
                    onChanged: (v) => widget.controller.updateDraft(
                      d.copyWith(
                        receivableBalance: double.tryParse(v.trim()) ?? 0,
                      ),
                    ),
                  )
                : _ProtectedBalanceBadge(
                    label: 'الرصيد الحالي المستحق على العميل (مدين)',
                    value:
                        '${WatadPartner.formatNumber(d.receivableBalance)} ج.م',
                    palette:
                        d.isOverCreditLimit ? colors.rose : colors.amber,
                  ),
            const SizedBox(height: 16),
          ],

          const SizedBox(height: 6),
          const WatadFormSection(title: 'البيانات الضريبية والقانونية (مصر)'),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _taxRegCtrl,
              label: 'رقم التسجيل الضريبي (9 أرقام)',
              hintText: '100442819',
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(9),
              ],
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(taxRegistrationNo: v.trim()),
              ),
            ),
            second: WatadTextField(
              controller: _commRegCtrl,
              label: 'رقم السجل التجاري',
              hintText: '88214',
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(commercialRegisterNo: v.trim()),
              ),
            ),
          ),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _withholdingCtrl,
              label: 'نسبة ضريبة الخصم والتحصيل %',
              hintText: '1.0',
              keyboardType: TextInputType.number,
              textStyle: context.tabularStyle(textTheme.bodyMedium),
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(
                  withholdingTaxPercent: double.tryParse(v.trim()) ?? 0,
                ),
              ),
            ),
            second: WatadToggleRow(
              label: 'خاضع لضريبة القيمة المضافة (VAT)',
              value: d.vatRegistered,
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(vatRegistered: v),
              ),
            ),
          ),

          const SizedBox(height: 22),
          const WatadFormSection(title: 'الحسابات البنكية والتحويلات الإلكترونية'),
          const SizedBox(height: 16),

          _ResponsivePair(
            first: WatadTextField(
              controller: _bankNameCtrl,
              label: 'اسم البنك',
              hintText: 'البنك التجاري الدولي CIB',
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(bankName: v),
              ),
            ),
            second: WatadTextField(
              controller: _instapayCtrl,
              label: 'رقم InstaPay أو المحفظة الإلكترونية',
              hintText: '01000000000 / name@instapay',
              onChanged: (v) => widget.controller.updateDraft(
                d.copyWith(instapayOrWallet: v.trim()),
              ),
            ),
          ),
          const SizedBox(height: 16),

          WatadTextField(
            controller: _ibanCtrl,
            label: 'رقم الحساب / IBAN',
            hintText: 'EG380019000500000000263180002',
            textStyle: context.tabularStyle(textTheme.bodyMedium),
            onChanged: (v) => widget.controller.updateDraft(
              d.copyWith(iban: v.trim()),
            ),
          ),

          const SizedBox(height: 22),
          const WatadFormSection(title: 'حالة الحساب'),
          const SizedBox(height: 12),

          WatadToggleRow(
            label: 'الحساب نشط في النظام',
            value: d.isActive,
            onChanged: (v) => widget.controller.updateDraft(
              d.copyWith(isActive: v),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProtectedBalanceBadge extends StatelessWidget {
  const _ProtectedBalanceBadge({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final WatadSemanticPalette palette;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.tintBg,
        border: Border.all(color: palette.tintBorder, width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 4,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 15, color: palette.primary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: palette.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: context.tabularStyle(
              textTheme.titleSmall?.copyWith(
                color: palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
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
