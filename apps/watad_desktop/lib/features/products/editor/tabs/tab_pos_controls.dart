import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';
import '../../models/product_models.dart';
import '../product_editor_draft.dart';

/// Tab 5: ضوابط الكاشير والرقابة
class TabPosControls extends StatelessWidget {
  const TabPosControls({
    super.key,
    required this.controller,
  });

  final ProductEditorController controller;

  @override
  Widget build(BuildContext context) {
    final draft = controller.draft;
    final c = draft.posControls;

    void update({
      bool? allowBelowCost,
      bool? allowManualDiscount,
      bool? allowCashierPriceEdit,
      bool? autoShelfLabelOnPriceChange,
      bool? salesBlocked,
      bool? purchasesBlocked,
    }) {
      controller.setPosControls(
        ProductPosControls(
          allowBelowCost: allowBelowCost ?? c.allowBelowCost,
          allowManualDiscount: allowManualDiscount ?? c.allowManualDiscount,
          allowCashierPriceEdit:
              allowCashierPriceEdit ?? c.allowCashierPriceEdit,
          autoShelfLabelOnPriceChange:
              autoShelfLabelOnPriceChange ?? c.autoShelfLabelOnPriceChange,
          salesBlocked: salesBlocked ?? c.salesBlocked,
          purchasesBlocked: purchasesBlocked ?? c.purchasesBlocked,
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const WatadFormSection(title: 'صلاحيات الكاشير والتسعير'),
          const SizedBox(height: 16),
          WatadToggleRow(
            label: 'السماح بالبيع أقل من التكلفة',
            subtitle: 'يمر على الكاشير بدون توقف أو طلب كارت مشرف',
            value: c.allowBelowCost,
            useSwitch: true,
            onChanged: (v) => update(allowBelowCost: v),
          ),
          const SizedBox(height: 12),
          WatadToggleRow(
            label: 'السماح بالخصم اليدوي على الكاشير',
            subtitle: 'يسمح للكاشير بتطبيق خصم يدوي وفق صلاحياته',
            value: c.allowManualDiscount,
            useSwitch: true,
            onChanged: (v) => update(allowManualDiscount: v),
          ),
          const SizedBox(height: 12),
          WatadToggleRow(
            label: 'السماح بتعديل السعر على الكاشير',
            subtitle: 'مناسب للأصناف متغيرة السعر يومياً (مثل الخضار والفاكهة)',
            value: c.allowCashierPriceEdit,
            useSwitch: true,
            onChanged: (v) => update(allowCashierPriceEdit: v),
          ),
          const SizedBox(height: 12),
          WatadToggleRow(
            label: 'إضافة تلقائية لقائمة طباعة استيكرات الأرفف عند تغير السعر',
            value: c.autoShelfLabelOnPriceChange,
            useSwitch: true,
            onChanged: (v) => update(autoShelfLabelOnPriceChange: v),
          ),
          const SizedBox(height: 22),
          const WatadFormSection(title: 'حالة التجميد والتفعيل'),
          const SizedBox(height: 16),
          WatadToggleRow(
            label: 'إيقاف البيع مؤقتاً',
            subtitle: 'يمنع ظهور الصنف أو تمريره على شاشة الكاشير',
            value: c.salesBlocked,
            useSwitch: true,
            onChanged: (v) => update(salesBlocked: v),
          ),
          const SizedBox(height: 12),
          WatadToggleRow(
            label: 'إيقاف الشراء مؤقتاً',
            subtitle: 'يمنع إضافته في فواتير وطلبات الشراء الجديدة',
            value: c.purchasesBlocked,
            useSwitch: true,
            onChanged: (v) => update(purchasesBlocked: v),
          ),
          const SizedBox(height: 12),
          WatadToggleRow(
            label: 'الصنف نشط في النظام',
            value: draft.isActive,
            useSwitch: true,
            onChanged: controller.setActive,
          ),
        ],
      ),
    );
  }
}
