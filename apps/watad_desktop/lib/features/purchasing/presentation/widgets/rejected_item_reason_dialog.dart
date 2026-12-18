import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

/// Quick door-rejection reason selector for GRN lines with damaged or
/// non-conforming goods returned at the warehouse door.
class RejectedItemReasonDialog extends StatefulWidget {
  const RejectedItemReasonDialog({
    super.key,
    required this.productName,
    this.initialReason,
  });

  final String productName;
  final String? initialReason;

  @override
  State<RejectedItemReasonDialog> createState() =>
      _RejectedItemReasonDialogState();
}

class _RejectedItemReasonDialogState extends State<RejectedItemReasonDialog> {
  static const List<String> _presets = [
    'كراتين تالفة',
    'صلاحية قصيرة',
    'مخالف للمواصفة',
    'كمية زائدة غير مطلوبة',
    'أخرى',
  ];

  late final TextEditingController _customCtrl;
  String? _selectedChip;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialReason?.trim() ?? '';
    if (_presets.contains(initial)) {
      _selectedChip = initial;
      _customCtrl = TextEditingController();
    } else {
      _selectedChip = initial.isNotEmpty ? 'أخرى' : null;
      _customCtrl = TextEditingController(text: initial);
    }
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    final custom = _customCtrl.text.trim();
    final result = (_selectedChip != null && _selectedChip != 'أخرى')
        ? (custom.isEmpty ? _selectedChip! : '$_selectedChip — $custom')
        : (custom.isEmpty ? 'رفض بالباب' : custom);
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.borderStrong),
        ),
        title: Row(
          children: [
            Icon(
              Icons.report_problem_outlined,
              size: 20,
              color: colors.rose.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'سبب الرفض بالباب — ${widget.productName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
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
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in _presets)
                    ChoiceChip(
                      label: Text(preset),
                      selected: _selectedChip == preset,
                      selectedColor: colors.rose.tintBg,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: _selectedChip == preset
                            ? colors.rose.primary
                            : colors.textPrimary,
                        fontWeight: _selectedChip == preset
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                      onSelected: (_) {
                        setState(() => _selectedChip = preset);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              WatadTextField(
                controller: _customCtrl,
                label: 'تفاصيل إضافية (اختياري)',
                hintText: 'اكتب سبب الرفض أو رقم التشغيلة التالفة...',
                maxLines: 2,
                onSubmitted: (_) => _confirm(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: _confirm,
            style: FilledButton.styleFrom(
              backgroundColor: colors.rose.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('حفظ السبب'),
          ),
        ],
      ),
    );
  }
}
