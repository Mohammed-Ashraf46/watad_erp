import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

import '../../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../models/watad_report_date_range.dart';

/// Compact side-by-side `من تاريخ` and `إلى تاريخ` date pickers matching
/// `WatadLabeledField` typography and exact `36px` control height.
class WatadCompactDateRangeFields extends StatelessWidget {
  const WatadCompactDateRangeFields({
    super.key,
    required this.startDate,
    required this.endDate,
    required this.onChanged,
    this.startLabel = 'من تاريخ',
    this.endLabel = 'إلى تاريخ',
    this.fieldWidth = 148,
    this.toastController,
  });

  final DateTime? startDate;
  final DateTime? endDate;
  final void Function(DateTime? start, DateTime? end) onChanged;
  final String startLabel;
  final String endLabel;
  final double fieldWidth;
  final WatadFloatingToastController? toastController;

  Future<void> _pickDate(
    BuildContext context, {
    required bool isStart,
  }) async {
    final now = DateTime.now();
    final initial = isStart
        ? (startDate ?? endDate ?? now)
        : (endDate ?? startDate ?? now);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !context.mounted) return;

    final normalized = DateTime(picked.year, picked.month, picked.day);
    if (isStart) {
      if (endDate != null) {
        final endDay = DateTime(endDate!.year, endDate!.month, endDate!.day);
        if (normalized.isAfter(endDay)) {
          toastController?.show(
            context,
            message: 'تم تعديل النطاق تلقائياً لأن تاريخ البداية بعد النهاية.',
            tone: WatadToastTone.info,
          );
          onChanged(endDay, normalized);
          return;
        }
      }
      onChanged(normalized, endDate);
    } else {
      if (startDate != null) {
        final startDay =
            DateTime(startDate!.year, startDate!.month, startDate!.day);
        if (normalized.isBefore(startDay)) {
          toastController?.show(
            context,
            message: 'تم تعديل النطاق تلقائياً لأن تاريخ النهاية قبل البداية.',
            tone: WatadToastTone.info,
          );
          onChanged(normalized, startDay);
          return;
        }
      }
      onChanged(startDate, normalized);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        _CompactDateFieldBox(
          width: fieldWidth,
          label: startLabel,
          value: startDate,
          onTap: () => _pickDate(context, isStart: true),
          onClear: startDate == null ? null : () => onChanged(null, endDate),
        ),
        _CompactDateFieldBox(
          width: fieldWidth,
          label: endLabel,
          value: endDate,
          onTap: () => _pickDate(context, isStart: false),
          onClear: endDate == null ? null : () => onChanged(startDate, null),
        ),
      ],
    );
  }
}

class _CompactDateFieldBox extends StatelessWidget {
  const _CompactDateFieldBox({
    required this.width,
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
  });

  final double width;
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final hasValue = value != null;

    return SizedBox(
      width: width,
      child: WatadLabeledField(
        label: label,
        child: InkWell(
          onTap: onTap,
          splashFactory: NoSplash.splashFactory,
          borderRadius: BorderRadius.circular(spacing.borderRadius),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(spacing.borderRadius),
              border: Border.all(
                color: hasValue ? colors.indigo.tintBorder : colors.border,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: hasValue ? colors.indigo.primary : colors.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    hasValue
                        ? WatadReportDateRangeHelper.formatYmd(value!)
                        : 'الكل',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tabularStyle(
                      textTheme.bodySmall?.copyWith(
                        color: hasValue ? colors.textPrimary : colors.textMuted,
                        fontWeight:
                            hasValue ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                if (onClear != null)
                  InkWell(
                    onTap: onClear,
                    splashFactory: NoSplash.splashFactory,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.close,
                        size: 14,
                        color: colors.textMuted,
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
