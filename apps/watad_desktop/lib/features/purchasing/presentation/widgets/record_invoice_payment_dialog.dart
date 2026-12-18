import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../products/models/product_models.dart';
import '../../models/purchase_invoice_models.dart';
import '../../providers/purchase_invoices_provider.dart';

/// Compact enterprise dialog to record a full or partial supplier payment
/// against a posted [PurchaseInvoice].
class RecordInvoicePaymentDialog extends ConsumerStatefulWidget {
  const RecordInvoicePaymentDialog({
    super.key,
    required this.invoice,
  });

  final PurchaseInvoice invoice;

  @override
  ConsumerState<RecordInvoicePaymentDialog> createState() =>
      _RecordInvoicePaymentDialogState();
}

class _RecordInvoicePaymentDialogState
    extends ConsumerState<RecordInvoicePaymentDialog> {
  late final TextEditingController _amountController;
  final TextEditingController _noteController = TextEditingController();
  late PurchasePaymentMethod _method;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.invoice.remainingDue.toStringAsFixed(2),
    );
    _method = widget.invoice.paymentMethod == PurchasePaymentMethod.credit
        ? PurchasePaymentMethod.cash
        : widget.invoice.paymentMethod;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = double.tryParse(_amountController.text.trim()) ?? 0;
    if (parsed <= 0) {
      setState(() => _error = 'يرجى إدخال مبلغ سداد صحيح أكبر من صفر.');
      return;
    }
    final err = ref.read(purchaseInvoicesProvider.notifier).recordPayment(
          invoiceId: widget.invoice.id,
          amount: parsed,
          method: _method,
          note: _noteController.text.trim().isEmpty
              ? null
              : _noteController.text.trim(),
        );
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final inv = widget.invoice;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.borderStrong),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
        contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: colors.emerald.tintBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.emerald.tintBorder),
              ),
              child: Icon(
                Icons.payments_outlined,
                size: 18,
                color: colors.emerald.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'تسجيل دفعة سداد للمورد',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${inv.code} · ${inv.supplierNameSnapshot}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.canvas,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'المتبقي المستحق',
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${WatadProduct.formatNumber(inv.remainingDue)} ج.م',
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.amber.primary,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    ActionChip(
                      label: const Text(
                        'سداد المتبقي بالكامل',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: colors.emerald.tintBg,
                      side: BorderSide(color: colors.emerald.tintBorder),
                      labelStyle: TextStyle(color: colors.emerald.primary),
                      onPressed: () {
                        _amountController.text =
                            inv.remainingDue.toStringAsFixed(2);
                        setState(() => _error = null);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              WatadTextField(
                controller: _amountController,
                label: 'المبلغ المدفوع (ج.م)',
                isRequired: true,
                errorText: _error,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              WatadDropdownField<PurchasePaymentMethod>(
                label: 'طريقة السداد',
                isRequired: true,
                value: _method,
                items: const [
                  DropdownMenuItem(
                    value: PurchasePaymentMethod.cash,
                    child: Text('نقدي من الخزينة'),
                  ),
                  DropdownMenuItem(
                    value: PurchasePaymentMethod.bankTransfer,
                    child: Text('تحويل بنكي / InstaPay'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _method = v);
                },
              ),
              const SizedBox(height: 12),
              WatadTextField(
                controller: _noteController,
                label: 'ملاحظة / رقم مرجع التحويل',
                hintText: 'اختياري: رقم إيصال الخزينة أو مرجع InstaPay...',
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.check_rounded, size: 16),
            label: const Text('تأكيد السداد'),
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
