import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:watad_core/watad_core.dart';

import '../../models/print_models.dart';
import '../../providers/print_providers.dart';

/// Modal dialog configuring default system printers per print category.
class PrinterPreferencesDialog extends ConsumerStatefulWidget {
  const PrinterPreferencesDialog({super.key});

  @override
  ConsumerState<PrinterPreferencesDialog> createState() =>
      _PrinterPreferencesDialogState();
}

class _PrinterPreferencesDialogState
    extends ConsumerState<PrinterPreferencesDialog> {
  List<Printer> _systemPrinters = const [];
  bool _loadingPrinters = true;

  String? _barcodePrinter;
  String? _a4Printer;
  String? _pos80Printer;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(printerPreferencesProvider);
    _barcodePrinter = prefs.barcodeThermalPrinterName;
    _a4Printer = prefs.a4LaserPrinterName;
    _pos80Printer = prefs.posReceipt80mmPrinterName;
    _loadPrinters();
  }

  Future<void> _loadPrinters() async {
    final printers = await ref
        .read(printerPreferencesProvider.notifier)
        .discoverSystemPrinters();
    if (!mounted) return;
    setState(() {
      _systemPrinters = printers;
      _loadingPrinters = false;
    });
  }

  void _save() {
    ref.read(printerPreferencesProvider.notifier).updatePreferences(
          PrinterPreferences(
            barcodeThermalPrinterName: _barcodePrinter,
            a4LaserPrinterName: _a4Printer,
            posReceipt80mmPrinterName: _pos80Printer,
          ),
        );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;

    final printerNames = <String>{
      for (final p in _systemPrinters) p.name,
      ?_barcodePrinter,
      ?_a4Printer,
      ?_pos80Printer,
    }.toList()
      ..sort();

    List<DropdownMenuItem<String?>> buildItems() => [
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('طابعة النظام الافتراضية'),
          ),
          for (final name in printerNames)
            DropdownMenuItem<String?>(
              value: name,
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
        },
        child: Dialog(
          backgroundColor: colors.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(spacing.borderRadius),
            side: BorderSide(color: colors.borderStrong),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: colors.panel,
                    border: Border(bottom: BorderSide(color: colors.border)),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(spacing.borderRadius),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.print_outlined,
                        size: 18,
                        color: colors.indigo.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'إعدادات الطابعات الافتراضية',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'تحديث قائمة طابعات النظام',
                        onPressed: () {
                          setState(() => _loadingPrinters = true);
                          _loadPrinters();
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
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
                      if (_loadingPrinters)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'جاري اكتشاف الطابعات المثبتة على ويندوز...',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colors.blue.tintBg,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: colors.blue.tintBorder),
                          ),
                          child: Text(
                            _systemPrinters.isEmpty
                                ? 'لم يتم رصد طابعات مثبتة — سيتم استخدام نافذة الطباعة للنظام تلقائياً.'
                                : 'تم اكتشاف ${_systemPrinters.length} طابعة مثبتة على النظام.',
                            style: context.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: colors.blue.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      WatadDropdownField<String?>(
                        label: 'طابعة استيكرات الباركود (38×25 / 50×25 مم)',
                        value: _barcodePrinter,
                        items: buildItems(),
                        onChanged: (v) => setState(() => _barcodePrinter = v),
                      ),
                      const SizedBox(height: 12),
                      WatadDropdownField<String?>(
                        label: 'طابعة تيكت الرفوف والساينات (A4 / A5 / A6)',
                        value: _a4Printer,
                        items: buildItems(),
                        onChanged: (v) => setState(() => _a4Printer = v),
                      ),
                      const SizedBox(height: 12),
                      WatadDropdownField<String?>(
                        label: 'طابعة بون الكاشير (80mm Roll)',
                        value: _pos80Printer,
                        items: buildItems(),
                        onChanged: (v) => setState(() => _pos80Printer = v),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.panel,
                    border: Border(top: BorderSide(color: colors.border)),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(spacing.borderRadius),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('إلغاء'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _save,
                        icon: const Icon(Icons.check_rounded, size: 16),
                        label: const Text('حفظ التفضيلات'),
                      ),
                    ],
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
