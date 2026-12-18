import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../auth/state/auth_controller.dart';
import '../../../master_data/providers/warehouses_provider.dart';
import '../../models/pos_models.dart';
import '../../providers/pos_provider.dart';

/// Modal & inline onboarding form for opening a new Cashier Shift (`فتح وردية جديدة`).
class OpenShiftDialog extends ConsumerStatefulWidget {
  const OpenShiftDialog({super.key});

  static Future<PosShift?> show(BuildContext context) {
    return showDialog<PosShift>(
      context: context,
      builder: (_) => const OpenShiftDialog(),
    );
  }

  @override
  ConsumerState<OpenShiftDialog> createState() => _OpenShiftDialogState();
}

class _OpenShiftDialogState extends ConsumerState<OpenShiftDialog> {
  final TextEditingController _floatCtrl = TextEditingController(text: '500');
  final FocusNode _floatFocus = FocusNode();
  String? _warehouseId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final warehouses = ref.read(warehousesProvider);
    final posWh = warehouses.where((w) => w.isDefaultPos).firstOrNull ??
        warehouses.firstOrNull;
    _warehouseId = posWh?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _floatFocus.requestFocus();
      _floatCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _floatCtrl.text.length,
      );
    });
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _floatFocus.dispose();
    super.dispose();
  }

  void _submit() {
    final floatVal = double.tryParse(_floatCtrl.text.trim());
    if (floatVal == null || floatVal < 0) {
      setState(() => _error = 'يرجى إدخال قيمة صحيحة للعهدة الافتتاحية.');
      _floatFocus.requestFocus();
      return;
    }
    final warehouses = ref.read(warehousesProvider);
    final selectedWh = warehouses.where((w) => w.id == _warehouseId).firstOrNull ??
        warehouses.firstOrNull;
    if (selectedWh == null) {
      setState(() => _error = 'يرجى اختيار مخزن البيع أولاً.');
      return;
    }
    final user = ref.read(authControllerProvider).currentUser;
    final shift = ref.read(posShiftsProvider.notifier).openShift(
          openingFloat: floatVal,
          warehouseId: selectedWh.id,
          warehouseName: selectedWh.name,
          terminalName: user?.terminalCode.isNotEmpty == true
              ? '${user!.terminalCode} — ${user.branchName}'
              : null,
        );
    Navigator.of(context).pop(shift);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final textTheme = Theme.of(context).textTheme;
    final warehouses = ref.watch(warehousesProvider);
    final user = ref.watch(authControllerProvider).currentUser;
    final cashierName = user?.fullName ?? 'طارق إبراهيم';
    final terminalLabel = user != null
        ? '${user.terminalCode} • ${user.branchName}'
        : 'POS-01 • الفرع الرئيسي';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: colors.panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.borderStrong, width: 1),
        ),
        child: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(10)),
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: colors.emerald.tintBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: colors.emerald.tintBorder),
                      ),
                      child: Icon(
                        Icons.lock_open_rounded,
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
                            'فتح وردية جديدة',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            'الكاشير: $cashierName • $terminalLabel',
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WatadDropdownField<String?>(
                      label: 'مخزن الصرف / صالة البيع',
                      isRequired: true,
                      value: warehouses.any((w) => w.id == _warehouseId)
                          ? _warehouseId
                          : null,
                      items: [
                        for (final w in warehouses)
                          DropdownMenuItem<String?>(
                            value: w.id,
                            child: Text(w.name),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        _warehouseId = v;
                        _error = null;
                      }),
                    ),
                    const SizedBox(height: 12),
                    WatadTextField(
                      label: 'العهدة الافتتاحية في الدرج (ج.م)',
                      isRequired: true,
                      controller: _floatCtrl,
                      focusNode: _floatFocus,
                      hintText: '500.00',
                      errorText: _error,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      textStyle: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      onSubmitted: (_) => _submit(),
                    ),
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(10)),
                  border: Border(top: BorderSide(color: colors.border)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('إلغاء'),
                    ),
                    FilledButton.icon(
                      onPressed: _submit,
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('فتح الوردية وبدء البيع'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.emerald.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
