import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:watad_core/watad_core.dart';
import '../../models/purchase_order_models.dart';

/// Unified smart discount input combining a tabular numeric box with an inline
/// `%` | `ج.م` segmented toggle pill.
class WatadUnifiedDiscountField extends StatelessWidget {
  const WatadUnifiedDiscountField({
    super.key,
    required this.controller,
    required this.discountType,
    required this.onTypeChanged,
    required this.onValueChanged,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final HeaderDiscountType discountType;
  final ValueChanged<HeaderDiscountType> onTypeChanged;
  final ValueChanged<String> onValueChanged;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      height: 36,
      width: 158,
      decoration: BoxDecoration(
        color: readOnly ? colors.panel : colors.canvas,
        border: Border.all(color: colors.border, width: 1),
        borderRadius: BorderRadius.circular(spacing.borderRadius),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              readOnly: readOnly,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.%]')),
              ],
              style: context.tabularStyle(
                textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: '0',
                hintStyle: context.tabularStyle(
                  textTheme.labelMedium?.copyWith(color: colors.textMuted),
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
              ),
              onChanged: (raw) {
                if (raw.contains('%')) {
                  final cleaned = raw.replaceAll('%', '');
                  controller.value = TextEditingValue(
                    text: cleaned,
                    selection: TextSelection.collapsed(offset: cleaned.length),
                  );
                  if (discountType != HeaderDiscountType.percent) {
                    onTypeChanged(HeaderDiscountType.percent);
                  }
                  onValueChanged(cleaned);
                  return;
                }
                onValueChanged(raw);
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: colors.panel,
              border: Border.all(color: colors.border, width: 1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ModeChip(
                  label: '%',
                  active: discountType == HeaderDiscountType.percent,
                  onTap: readOnly
                      ? null
                      : () => onTypeChanged(HeaderDiscountType.percent),
                ),
                _ModeChip(
                  label: 'ج.م',
                  active: discountType == HeaderDiscountType.fixed,
                  onTap: readOnly
                      ? null
                      : () => onTypeChanged(HeaderDiscountType.fixed),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.active,
    this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: active ? colors.indigo.tintBg : Colors.transparent,
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: active ? colors.indigo.primary : colors.textMuted,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
