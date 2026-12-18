import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';

import '../../../src/workspace/workspace_notifier.dart';
import '../../products/models/product_models.dart';
import '../../products/providers/products_provider.dart';
import '../../purchasing/presentation/widgets/product_advanced_search_dialog.dart';
import '../../purchasing/presentation/widgets/watad_floating_toast.dart';
import '../../purchasing/utils/purchase_order_line_factory.dart';
import '../models/pos_models.dart';
import '../providers/pos_provider.dart';
import '../theme/pos_theme_presets.dart';
import '../utils/pos_barcode_parser.dart';
import 'widgets/close_shift_dialog.dart';
import 'widgets/open_shift_dialog.dart';
import 'widgets/pos_customer_picker_dialog.dart';
import 'widgets/pos_held_carts_dialog.dart';
import 'widgets/pos_return_dialogs.dart';
import 'widgets/pos_thermal_receipt_dialog.dart';

/// Ultra-Fast Keyboard-First Supermarket POS Cockpit (`شاشة الكاشير`).
class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final TextEditingController _scannerCtrl = TextEditingController();
  final FocusNode _scannerFocus = FocusNode();

  final TextEditingController _quickQtyCtrl = TextEditingController();
  final FocusNode _quickQtyFocus = FocusNode();

  final TextEditingController _tenderedCtrl = TextEditingController();
  final FocusNode _tenderedFocus = FocusNode();

  final TextEditingController _mixedCashCtrl = TextEditingController();
  final FocusNode _mixedCashFocus = FocusNode();
  final TextEditingController _mixedCardCtrl = TextEditingController();
  final FocusNode _mixedCardFocus = FocusNode();

  final WatadFloatingToastController _toast = WatadFloatingToastController();
  final ScrollController _cartScrollCtrl = ScrollController();

  ProductFastIndex? _fastIndex;
  List<WatadProduct> _lastIndexedProducts = const [];
  List<WatadProduct> _scannerSuggestions = const [];
  bool _modalOpen = false;
  String? _syncedSelectedLineId;
  double? _syncedSelectedQty;

  static const List<String> _returnReasons = [
    'استبدال / تغيير رأي',
    'عيب / تالف',
    'صلاحية',
    'خطأ كاشير',
  ];

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(activeShiftProvider) != null) {
        _focusScanner();
      }
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _scannerCtrl.dispose();
    _scannerFocus.dispose();
    _quickQtyCtrl.dispose();
    _quickQtyFocus.dispose();
    _tenderedCtrl.dispose();
    _tenderedFocus.dispose();
    _mixedCashCtrl.dispose();
    _mixedCashFocus.dispose();
    _mixedCardCtrl.dispose();
    _mixedCardFocus.dispose();
    _cartScrollCtrl.dispose();
    _toast.dismiss();
    super.dispose();
  }

  void _focusScanner() {
    if (!mounted) return;
    _scannerFocus.requestFocus();
    _scannerCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _scannerCtrl.text.length,
    );
  }

  void _focusQuickQty(PosActiveCart cart) {
    final selected = cart.selectedLine;
    if (selected == null || !mounted) return;
    _quickQtyCtrl.text = WatadProduct.formatNumber(selected.qty);
    _quickQtyFocus.requestFocus();
    _quickQtyCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _quickQtyCtrl.text.length,
    );
  }

  PosPalette _currentPalette() {
    final mode = ref.read(posSessionProvider).mode;
    final preset = ref.read(posThemePresetProvider);
    return PosPalette.resolve(mode: mode, salesPreset: preset);
  }

  Future<T?> _showThemedDialog<T>(Widget dialog) {
    final themed = _currentPalette().buildThemeData(context);
    return showDialog<T>(
      context: context,
      builder: (_) => Theme(data: themed, child: dialog),
    );
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted || _modalOpen) return false;
    if (!TickerMode.valuesOf(context).enabled) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.f11) {
      ref.read(workspaceProvider.notifier).exitPosFullViewport();
      return true;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (_scannerSuggestions.isNotEmpty || _scannerCtrl.text.isNotEmpty) {
        setState(() {
          _scannerSuggestions = const [];
          _scannerCtrl.clear();
        });
        _focusScanner();
        return true;
      }
      return false;
    }

    final activeShift = ref.read(activeShiftProvider);
    if (activeShift == null) return false;

    final isCtrl = HardwareKeyboard.instance.isControlPressed;
    final notifier = ref.read(posSessionProvider.notifier);
    final session = ref.read(posSessionProvider);

    if (key == LogicalKeyboardKey.f2) {
      _focusScanner();
      return true;
    }
    if (key == LogicalKeyboardKey.f3) {
      _openProductSearch();
      return true;
    }
    if (key == LogicalKeyboardKey.f4 ||
        ((key == LogicalKeyboardKey.numpadMultiply ||
                key == LogicalKeyboardKey.asterisk) &&
            _scannerCtrl.text.trim().isEmpty &&
            !_quickQtyFocus.hasFocus)) {
      _focusQuickQty(session.activeCart);
      return true;
    }
    if (key == LogicalKeyboardKey.f5 && session.mode == PosMode.returnMode) {
      _openRecallReceiptForReturn();
      return true;
    }
    if (key == LogicalKeyboardKey.f6) {
      _openCustomerPicker();
      return true;
    }
    if (key == LogicalKeyboardKey.f7) {
      _holdCart();
      return true;
    }
    if (key == LogicalKeyboardKey.f8) {
      _openHeldCarts();
      return true;
    }
    if (key == LogicalKeyboardKey.f9) {
      _toggleMode();
      return true;
    }
    if (key == LogicalKeyboardKey.f10) {
      notifier.toggleAutoQtyAfterScan();
      final nextOn = ref.read(posSessionProvider).autoFocusQtyAfterScan;
      _toast.show(
        context,
        message: nextOn
            ? 'تم تفعيل تعديل الكمية تلقائياً بعد كل مسح (F10)'
            : 'تم إيقاف تعديل الكمية التلقائي — مسح متواصل سريع',
        tone: WatadToastTone.info,
      );
      return true;
    }
    if (key == LogicalKeyboardKey.f12) {
      _checkout();
      return true;
    }
    if (isCtrl && key == LogicalKeyboardKey.keyZ) {
      if (notifier.undoLastCartAction()) {
        _toast.show(
          context,
          message: 'تم التراجع عن آخر تعديل في السلة',
          tone: WatadToastTone.info,
        );
      }
      return true;
    }
    if (key == LogicalKeyboardKey.arrowDown &&
        _scannerSuggestions.isEmpty &&
        !_tenderedFocus.hasFocus &&
        !_mixedCashFocus.hasFocus &&
        !_mixedCardFocus.hasFocus) {
      notifier.selectNextLine();
      return true;
    }
    if (key == LogicalKeyboardKey.arrowUp &&
        _scannerSuggestions.isEmpty &&
        !_tenderedFocus.hasFocus &&
        !_mixedCashFocus.hasFocus &&
        !_mixedCardFocus.hasFocus) {
      notifier.selectPreviousLine();
      return true;
    }
    if (_scannerCtrl.text.trim().isEmpty &&
        !_quickQtyFocus.hasFocus &&
        !_tenderedFocus.hasFocus &&
        !_mixedCashFocus.hasFocus &&
        !_mixedCardFocus.hasFocus) {
      if (key == LogicalKeyboardKey.numpadAdd ||
          key == LogicalKeyboardKey.add) {
        final err = notifier.incrementSelectedQty(1);
        if (err != null) {
          _toast.show(context, message: err, tone: WatadToastTone.warning);
        }
        return true;
      }
      if (key == LogicalKeyboardKey.numpadSubtract ||
          key == LogicalKeyboardKey.minus) {
        final err = notifier.incrementSelectedQty(-1);
        if (err != null) {
          _toast.show(context, message: err, tone: WatadToastTone.warning);
        }
        return true;
      }
      if (key == LogicalKeyboardKey.delete) {
        final sel = session.activeCart.selectedLine;
        if (sel != null) {
          notifier.removeLine(sel.lineId);
        }
        return true;
      }
    }
    return false;
  }

  ProductFastIndex _ensureIndex(List<WatadProduct> products) {
    if (!identical(_lastIndexedProducts, products)) {
      _fastIndex = ProductFastIndex.fromProducts(products);
      _lastIndexedProducts = products;
    }
    return _fastIndex!;
  }

  void _onScannerChanged(String value, List<WatadProduct> products) {
    final index = _ensureIndex(products);
    final q = value.trim();
    if (q.isEmpty || q.contains('*') || RegExp(r'^\d+$').hasMatch(q)) {
      if (_scannerSuggestions.isNotEmpty) {
        setState(() => _scannerSuggestions = const []);
      }
      return;
    }
    setState(() {
      _scannerSuggestions = index.searchByName(q, limit: 6);
    });
  }

  void _submitScan(String raw, List<WatadProduct> products) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;

    final session = ref.read(posSessionProvider);
    if (session.mode == PosMode.returnMode &&
        trimmed.toUpperCase().startsWith('POS')) {
      final allTxs = ref.read(posTransactionsProvider);
      final match = allTxs.cast<PosTransaction?>().firstWhere(
            (t) =>
                t != null &&
                t.mode == PosMode.sale &&
                t.code.toUpperCase() == trimmed.toUpperCase(),
            orElse: () => null,
          );
      if (match != null) {
        final err = ref
            .read(posSessionProvider.notifier)
            .loadSaleReceiptForReturn(match);
        setState(() {
          _scannerCtrl.clear();
          _scannerSuggestions = const [];
        });
        _toast.show(
          context,
          message: err ?? 'تم تحميل أصناف الفاتورة ${match.code} للمرتجع',
          tone: err != null ? WatadToastTone.warning : WatadToastTone.info,
        );
        _focusScanner();
        return;
      }
    }

    final index = _ensureIndex(products);
    final resolved = PosBarcodeParser.resolve(trimmed, index: index);

    if (resolved != null) {
      _insertProduct(
        product: resolved.product,
        matchedUnit: resolved.unit,
        flavorLabel: resolved.flavorLabel,
        barcodeScanned: resolved.barcodeScanned,
        qty: resolved.qty,
        overrideUnitPrice: resolved.overrideUnitPrice,
        isScaleItem: resolved.isScaleItem,
      );
      return;
    }

    if (_scannerSuggestions.isNotEmpty) {
      final p = _scannerSuggestions.first;
      _insertProduct(product: p, matchedUnit: p.baseUnit);
      return;
    }

    _toast.show(
      context,
      message: 'لم يتم العثور على صنف مطابق للكود "$trimmed".',
      tone: WatadToastTone.warning,
    );
    _focusScanner();
  }

  void _insertProduct({
    required WatadProduct product,
    ProductUnitConfig? matchedUnit,
    String? flavorLabel,
    String? barcodeScanned,
    double qty = 1.0,
    double? overrideUnitPrice,
    bool isScaleItem = false,
  }) {
    final prevLine = ref
        .read(posSessionProvider)
        .activeCart
        .lines
        .cast<PosCartLine?>()
        .firstWhere(
          (l) =>
              l != null &&
              l.productId == product.id &&
              l.unitId == (matchedUnit ?? product.baseUnit).unitId &&
              l.flavorLabel == flavorLabel,
          orElse: () => null,
        );
    final line = ref.read(posSessionProvider.notifier).addOrIncrementProduct(
          product: product,
          matchedUnit: matchedUnit,
          flavorLabel: flavorLabel,
          barcodeScanned: barcodeScanned,
          qty: qty,
          overrideUnitPrice: overrideUnitPrice,
          isScaleItem: isScaleItem,
        );
    if (prevLine != null &&
        ref.read(posSessionProvider).mode == PosMode.returnMode &&
        prevLine.maxReturnableQtySnapshot != null &&
        prevLine.qty == line.qty) {
      _toast.show(
        context,
        message:
            'الكمية المرتجعة تتجاوز المتاح من الفاتورة الأصلية (${WatadProduct.formatNumber(prevLine.maxReturnableQtySnapshot!, decimals: prevLine.maxReturnableQtySnapshot! % 1 == 0 ? 0 : 3)})',
        tone: WatadToastTone.warning,
      );
    }
    setState(() {
      _scannerCtrl.clear();
      _scannerSuggestions = const [];
    });
    _tenderedCtrl.clear();
    _mixedCashCtrl.clear();
    _mixedCardCtrl.clear();

    final autoQty = ref.read(posSessionProvider).autoFocusQtyAfterScan;
    if (autoQty && !isScaleItem) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _quickQtyCtrl.text = WatadProduct.formatNumber(line.qty);
        _quickQtyFocus.requestFocus();
        _quickQtyCtrl.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _quickQtyCtrl.text.length,
        );
      });
    } else {
      _focusScanner();
    }
  }

  void _commitQuickQty() {
    final cart = ref.read(posSessionProvider).activeCart;
    final sel = cart.selectedLine;
    if (sel == null) {
      _focusScanner();
      return;
    }
    final parsed = double.tryParse(_quickQtyCtrl.text.trim());
    if (parsed != null && parsed > 0) {
      final err =
          ref.read(posSessionProvider.notifier).updateLineQty(sel.lineId, parsed);
      if (err != null) {
        _toast.show(context, message: err, tone: WatadToastTone.warning);
        _quickQtyCtrl.text = WatadProduct.formatNumber(sel.qty);
      }
    }
    _focusScanner();
  }

  Future<void> _openRecallReceiptForReturn() async {
    final shift = ref.read(activeShiftProvider);
    if (shift == null) return;
    _modalOpen = true;
    final selected = await _showThemedDialog<PosTransaction>(
      const PosRecallReceiptForReturnDialog(),
    );
    _modalOpen = false;
    if (!mounted) return;
    if (selected != null) {
      final err = ref
          .read(posSessionProvider.notifier)
          .loadSaleReceiptForReturn(selected);
      _tenderedCtrl.clear();
      _mixedCashCtrl.clear();
      _mixedCardCtrl.clear();
      _toast.show(
        context,
        message:
            err ?? 'تم استدعاء أصناف الفاتورة ${selected.code} بأسعارها الأصلية',
        tone: err != null ? WatadToastTone.warning : WatadToastTone.info,
      );
    }
    _focusScanner();
  }

  Future<void> _openThermalReceiptPreview(PosTransaction tx) async {
    _modalOpen = true;
    final shifts = ref.read(posShiftsProvider);
    String? shiftCode;
    for (final s in shifts) {
      if (s.id == tx.shiftId) {
        shiftCode = s.code;
        break;
      }
    }
    await _showThemedDialog<void>(
      PosThermalReceiptDialog(transaction: tx, shiftCode: shiftCode),
    );
    _modalOpen = false;
    if (mounted) _focusScanner();
  }

  Future<void> _openProductSearch() async {
    final shift = ref.read(activeShiftProvider);
    if (shift == null) return;
    _modalOpen = true;
    final picked = await _showThemedDialog<WatadProduct>(
      ProductAdvancedSearchDialog(warehouseId: shift.warehouseId),
    );
    _modalOpen = false;
    if (!mounted) return;
    if (picked != null) {
      _insertProduct(product: picked, matchedUnit: picked.baseUnit);
    } else {
      _focusScanner();
    }
  }

  Future<void> _openCustomerPicker() async {
    _modalOpen = true;
    final res = await _showThemedDialog<PosCustomerPickerResult>(
      const PosCustomerPickerDialog(),
    );
    _modalOpen = false;
    if (!mounted) return;
    if (res != null) {
      ref.read(posSessionProvider.notifier).setCustomer(res.customer);
    }
    _focusScanner();
  }

  void _holdCart() {
    final held = ref.read(posSessionProvider.notifier).holdCurrentCart();
    if (held == null) {
      _toast.show(
        context,
        message: 'السلة فارغة — لا توجد أصناف لتعليقها.',
        tone: WatadToastTone.warning,
      );
      return;
    }
    _tenderedCtrl.clear();
    _mixedCashCtrl.clear();
    _mixedCardCtrl.clear();
    _toast.show(
      context,
      message: 'تم تعليق الفاتورة (${held.label})',
      tone: WatadToastTone.info,
    );
    _focusScanner();
  }

  Future<void> _openHeldCarts() async {
    _modalOpen = true;
    await _showThemedDialog<void>(const PosHeldCartsDialog());
    _modalOpen = false;
    if (mounted) _focusScanner();
  }

  void _toggleMode() {
    ref.read(posSessionProvider.notifier).toggleMode();
    _tenderedCtrl.clear();
    _mixedCashCtrl.clear();
    _mixedCardCtrl.clear();
    final mode = ref.read(posSessionProvider).mode;
    _toast.show(
      context,
      message: mode == PosMode.returnMode
          ? 'تم التحويل إلى وضع الإرجاع (ثيم أحمر ثابت)'
          : 'تم التحويل إلى وضع البيع والمبيعات',
      tone: mode == PosMode.returnMode
          ? WatadToastTone.warning
          : WatadToastTone.info,
    );
    _focusScanner();
  }

  Future<void> _openShift() async {
    _modalOpen = true;
    final shift = await _showThemedDialog<PosShift>(const OpenShiftDialog());
    _modalOpen = false;
    if (shift != null && mounted) {
      _toast.show(
        context,
        message: 'تم فتح الوردية ${shift.code} بنجاح',
        tone: WatadToastTone.success,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusScanner());
    }
  }

  Future<void> _closeShift(PosShift shift) async {
    _modalOpen = true;
    final closed = await _showThemedDialog<PosShift>(
      CloseShiftDialog(shift: shift),
    );
    _modalOpen = false;
    if (closed != null && mounted) {
      _toast.show(
        context,
        message: 'تم إغلاق الوردية ${closed.code} وتسجيل تقرير Z-Report',
        tone: WatadToastTone.success,
      );
    }
  }

  Future<void> _openDiscountDialog(PosActiveCart cart) async {
    final ctrl = TextEditingController(
      text: cart.discountValue > 0
          ? WatadProduct.formatNumber(cart.discountValue)
          : '',
    );
    var isPercent = cart.discountIsPercent;
    _modalOpen = true;
    final confirmed = await _showThemedDialog<bool>(
      StatefulBuilder(
        builder: (ctx, setDlg) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('خصم على الفاتورة'),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      ChoiceChip(
                        selected: !isPercent,
                        label: const Text('مبلغ (ج.م)'),
                        onSelected: (_) => setDlg(() => isPercent = false),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        selected: isPercent,
                        label: const Text('نسبة (%)'),
                        onSelected: (_) => setDlg(() => isPercent = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  WatadTextField(
                    label: isPercent ? 'نسبة الخصم %' : 'قيمة الخصم (ج.م)',
                    controller: ctrl,
                    hintText: '0',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onSubmitted: (_) => Navigator.of(ctx).pop(true),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  ctrl.text = '0';
                  Navigator.of(ctx).pop(true);
                },
                child: const Text('إزالة الخصم'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('تطبيق'),
              ),
            ],
          ),
        ),
      ),
    );
    _modalOpen = false;
    if (confirmed == true && mounted) {
      final val = double.tryParse(ctrl.text.trim()) ?? 0;
      ref.read(posSessionProvider.notifier).setCartDiscount(
            value: val,
            isPercent: isPercent,
          );
    }
    ctrl.dispose();
    if (mounted) _focusScanner();
  }

  Future<void> _confirmClearCart(PosActiveCart cart) async {
    if (cart.lines.isEmpty) return;
    if (cart.lines.length > 1) {
      _modalOpen = true;
      final ok = await _showThemedDialog<bool>(
        Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إفراغ السلة'),
            content: Text(
              'هل تريد إفراغ ${cart.lines.length} أصناف من السلة الحالية؟',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('إفراغ السلة'),
              ),
            ],
          ),
        ),
      );
      _modalOpen = false;
      if (ok != true || !mounted) return;
    }
    ref.read(posSessionProvider.notifier).clearActiveCart();
    _tenderedCtrl.clear();
    _mixedCashCtrl.clear();
    _mixedCardCtrl.clear();
    _focusScanner();
  }

  Future<void> _checkout() async {
    final session = ref.read(posSessionProvider);
    final cart = session.activeCart;
    if (cart.lines.isEmpty) {
      _toast.show(
        context,
        message: 'السلة فارغة — أضف صنفاً واحداً على الأقل.',
        tone: WatadToastTone.error,
      );
      _focusScanner();
      return;
    }

    if (session.mode == PosMode.sale) {
      final total = cart.netTotal;
      if (session.paymentMethod == PosPaymentMethod.cash &&
          (session.amountTendered <= 0 || session.amountTendered + 0.01 < total)) {
        _toast.show(
          context,
          message:
              'يرجى إدخال المبلغ المدفوع من العميل أولاً أو الضغط على «مطابق»',
          tone: WatadToastTone.error,
        );
        _tenderedFocus.requestFocus();
        _tenderedCtrl.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _tenderedCtrl.text.length,
        );
        return;
      }
      if (session.paymentMethod == PosPaymentMethod.mixed &&
          (session.mixedCashAmount + session.mixedCardAmount + 0.01 < total ||
              session.mixedCardAmount > total + 0.01)) {
        _toast.show(
          context,
          message:
              'يرجى ضبط مبالغ الدفع المختلط (نقدي + فيزا) لتغطية الإجمالي المطلوب.',
          tone: WatadToastTone.error,
        );
        _mixedCashFocus.requestFocus();
        return;
      }
    } else {
      _modalOpen = true;
      final confirmed = await _showThemedDialog<bool>(
        ConfirmPosReturnDialog(
          cart: cart,
          paymentMethod: session.paymentMethod,
        ),
      );
      _modalOpen = false;
      if (confirmed != true || !mounted) {
        if (mounted) _focusScanner();
        return;
      }
    }

    final result =
        ref.read(posSessionProvider.notifier).completeCurrentTransaction();
    if (result.error != null) {
      _toast.show(
        context,
        message: result.error!,
        tone: WatadToastTone.error,
      );
      if (result.error!.contains('المدفوع')) {
        _tenderedFocus.requestFocus();
      }
      return;
    }
    final tx = result.transaction!;
    _tenderedCtrl.clear();
    _mixedCashCtrl.clear();
    _mixedCardCtrl.clear();
    _toast.show(
      context,
      message: tx.mode == PosMode.sale
          ? 'تم إتمام البيع ${tx.code} (${WatadProduct.formatNumber(tx.netTotal)} ج.م)${tx.changeGiven > 0 ? " • الباقي: ${WatadProduct.formatNumber(tx.changeGiven)} ج.م" : ""}'
          : 'تم اعتماد المرتجع ${tx.code} واسترداد ${WatadProduct.formatNumber(tx.netTotal)} ج.م',
      tone: tx.mode == PosMode.sale
          ? WatadToastTone.success
          : WatadToastTone.warning,
    );
    _focusScanner();
  }

  @override
  Widget build(BuildContext context) {
    final activeShift = ref.watch(activeShiftProvider);
    final mode = ref.watch(posSessionProvider.select((s) => s.mode));
    final salesPreset = ref.watch(posThemePresetProvider);
    final palette = PosPalette.resolve(mode: mode, salesPreset: salesPreset);
    final localTheme = palette.buildThemeData(context);
    final textTheme = localTheme.textTheme;

    if (activeShift == null) {
      return Theme(
        data: localTheme,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: palette.canvas,
            body: SizedBox.expand(
              child: Stack(
                children: [
                  PositionedDirectional(
                    top: 16,
                    end: 20,
                    child: Tooltip(
                      message:
                          'العودة لواجهة النظام الرئيسية (تبقى الوردية والسلة محفوظة)',
                      child: OutlinedButton.icon(
                        onPressed: () => ref
                            .read(workspaceProvider.notifier)
                            .exitPosFullViewport(),
                        icon: const Icon(Icons.exit_to_app_rounded, size: 17),
                        label: const Text('العودة للنظام'),
                      ),
                    ),
                  ),
                  Center(
                    child: CallbackShortcuts(
                      bindings: {
                        const SingleActivator(LogicalKeyboardKey.enter):
                            _openShift,
                      },
                      child: Container(
                        width: 472,
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: palette.borderStrong, width: 1),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: palette.heroCardBg,
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: palette.heroCardBorder),
                              ),
                              child: Icon(
                                Icons.point_of_sale_rounded,
                                size: 28,
                                color: palette.primary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'لا توجد وردية مفتوحة',
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'افتح وردية كاشير جديدة مع تحديد مخزن البيع والعهدة الافتتاحية للبدء في مسح الأصناف.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: SizedBox(
                                    height: 46,
                                    child: FilledButton.icon(
                                      autofocus: true,
                                      onPressed: _openShift,
                                      icon: const Icon(Icons.add, size: 18),
                                      label: const Text(
                                        '+ فتح وردية جديدة وبدء البيع',
                                      ),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: palette.primary,
                                        foregroundColor: palette.onPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  height: 46,
                                  child: OutlinedButton.icon(
                                    onPressed: () => ref
                                        .read(workspaceProvider.notifier)
                                        .exitPosFullViewport(),
                                    icon: const Icon(
                                      Icons.exit_to_app_rounded,
                                      size: 17,
                                    ),
                                    label: const Text('العودة للنظام'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: palette.textPrimary,
                                      side: BorderSide(
                                        color: palette.borderStrong,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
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

    final session = ref.watch(posSessionProvider);
    final cart = session.activeCart;
    final products = ref.watch(productsProvider.select((s) => s.products));

    final selLine = cart.selectedLine;
    if (selLine != null &&
        !_quickQtyFocus.hasFocus &&
        (_syncedSelectedLineId != selLine.lineId ||
            _syncedSelectedQty != selLine.qty)) {
      _syncedSelectedLineId = selLine.lineId;
      _syncedSelectedQty = selLine.qty;
      _quickQtyCtrl.text = WatadProduct.formatNumber(selLine.qty);
    } else if (selLine == null && _quickQtyCtrl.text.isNotEmpty) {
      _syncedSelectedLineId = null;
      _syncedSelectedQty = null;
      _quickQtyCtrl.clear();
    }

    final isReturn = mode == PosMode.returnMode;
    final netTotal = cart.netTotal;
    final changeDue = session.cashChangeDue;

    return Theme(
      data: localTheme,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: palette.canvas,
          body: SizedBox.expand(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Zone 1 — Top POS Command Bar (54px)
                _buildCommandBar(
                  context,
                  palette: palette,
                  shift: activeShift,
                  session: session,
                  cart: cart,
                  salesPreset: salesPreset,
                  isReturn: isReturn,
                ),

                // Zone 2 — Main 2-Column Ergonomic Split
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final cockpitWidth =
                          (constraints.maxWidth * 0.32).clamp(340.0, 440.0);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _buildScannerAndCartColumn(
                              context,
                              palette: palette,
                              cart: cart,
                              products: products,
                              isReturn: isReturn,
                              autoQty: session.autoFocusQtyAfterScan,
                            ),
                          ),
                          Container(width: 1, color: palette.borderStrong),
                          SizedBox(
                            width: cockpitWidth,
                            child: _buildLeftCockpitColumn(
                              context,
                              palette: palette,
                              session: session,
                              cart: cart,
                              isReturn: isReturn,
                              netTotal: netTotal,
                              changeDue: changeDue,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCommandBar(
    BuildContext context, {
    required PosPalette palette,
    required PosShift shift,
    required PosSessionState session,
    required PosActiveCart cart,
    required PosThemePreset salesPreset,
    required bool isReturn,
  }) {
    final notifier = ref.read(posSessionProvider.notifier);
    final presetNotifier = ref.read(posThemePresetProvider.notifier);
    final isLightBar = !palette.isDark && !palette.isReturnLocked;
    final barChipBg = isLightBar
        ? palette.surface
        : Colors.white.withValues(alpha: 0.14);
    final barChipBorder = isLightBar
        ? palette.topBarBorder
        : Colors.white.withValues(alpha: 0.25);

    return Container(
      height: 54,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: palette.topBarBg,
        border: Border(
          bottom: BorderSide(color: palette.topBarBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Pinned Start: Mode switcher (`بيع` | `إرجاع F9`)
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: isLightBar
                  ? palette.panel
                  : Colors.black.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: barChipBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ModeToggleChip(
                  label: 'بيع',
                  icon: Icons.point_of_sale_outlined,
                  selected: !isReturn,
                  activeBg: isLightBar ? palette.primary : Colors.white,
                  activeFg: isLightBar ? Colors.white : palette.primary,
                  inactiveFg: palette.topBarForeground,
                  onTap: () => notifier.setMode(PosMode.sale),
                ),
                const SizedBox(width: 4),
                _ModeToggleChip(
                  label: 'إرجاع F9',
                  icon: Icons.assignment_return_rounded,
                  selected: isReturn,
                  activeBg: Colors.white,
                  activeFg: PosPalette.returnLockedRed.primary,
                  inactiveFg: palette.topBarForeground,
                  onTap: () => notifier.setMode(PosMode.returnMode),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Scrollable middle command badges & theme controls
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [

                    // Active Shift Badge
                    Tooltip(
                      message:
                          'وردية ${shift.code} • ${shift.salesCount} فاتورة',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: barChipBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: barChipBorder),
                        ),
                        child: Text(
                          '${shift.code} (${shift.salesCount})',
                          style: TextStyle(
                            color: palette.topBarForeground,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),

                    // Customer Pill (F6)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: InkWell(
                        onTap: _openCustomerPicker,
                        splashFactory: NoSplash.splashFactory,
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: barChipBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: barChipBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _CmdKeycap(
                                'F6',
                                bg: isLightBar
                                    ? palette.heroCardBg
                                    : Colors.black.withValues(alpha: 0.25),
                                fg: palette.topBarForeground,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  cart.customerName,
                                  style: TextStyle(
                                    color: palette.topBarForeground,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (cart.customerId != null) ...[
                                const SizedBox(width: 5),
                                InkWell(
                                  onTap: () => notifier.setCustomer(null),
                                  child: Icon(
                                    Icons.close,
                                    size: 14,
                                    color: palette.topBarForeground,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 10),

                // End Controls Group
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isReturn)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 13,
                              color: PosPalette.returnLockedRed.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'ثيم الإرجاع أحمر ثابت',
                              style: TextStyle(
                                color: PosPalette.returnLockedRed.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final preset in PosThemePreset.values)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 3),
                              child: Tooltip(
                                message: preset.labelAr,
                                child: InkWell(
                                  onTap: () => presetNotifier.setPreset(preset),
                                  customBorder: const CircleBorder(),
                                  splashFactory: NoSplash.splashFactory,
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: preset.swatchColor,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: salesPreset == preset
                                            ? (isLightBar
                                                ? palette.textPrimary
                                                : Colors.white)
                                            : barChipBorder,
                                        width: salesPreset == preset ? 2.5 : 1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),

                    const SizedBox(width: 5),

                    // Auto-Qty Mode Toggle Pill (F10)
                    InkWell(
                      onTap: notifier.toggleAutoQtyAfterScan,
                      splashFactory: NoSplash.splashFactory,
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: session.autoFocusQtyAfterScan
                              ? (isLightBar ? palette.primary : Colors.white)
                              : barChipBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: barChipBorder),
                        ),
                        child: Text(
                          'F10 • كمية تلقائية',
                          style: TextStyle(
                            color: session.autoFocusQtyAfterScan
                                ? (isLightBar ? Colors.white : palette.primary)
                                : palette.topBarForeground,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),

                    // Held Carts Button (F8)
                    OutlinedButton(
                      onPressed: _openHeldCarts,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.topBarForeground,
                        backgroundColor: barChipBg,
                        side: BorderSide(color: barChipBorder),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 5,
                        ),
                        minimumSize: const Size(0, 32),
                      ),
                      child: Text(
                        'F8 • معلق (${session.heldCarts.length})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    const SizedBox(width: 8),

    // Pinned End: Close Shift + Exit Back to ERP (always visible & clickable)
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          onPressed: () => _closeShift(shift),
          icon: const Icon(Icons.lock_clock_outlined, size: 14),
          label: const Text(
            'إغلاق الوردية',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: palette.topBarForeground,
            backgroundColor: barChipBg,
            side: BorderSide(color: barChipBorder),
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 5,
            ),
            minimumSize: const Size(0, 32),
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message:
              'العودة لواجهة النظام الرئيسية (تبقى الوردية والسلة محفوظة)',
          child: OutlinedButton.icon(
            onPressed: () =>
                ref.read(workspaceProvider.notifier).exitPosFullViewport(),
            icon: const Icon(Icons.exit_to_app_rounded, size: 15),
            label: const Text(
              'العودة للنظام',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.topBarForeground,
              backgroundColor: barChipBg,
              side: BorderSide(color: barChipBorder),
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 5,
              ),
              minimumSize: const Size(0, 32),
            ),
          ),
        ),
      ],
    ),
  ],
),
    );
  }

  Widget _buildScannerAndCartColumn(
    BuildContext context, {
    required PosPalette palette,
    required PosActiveCart cart,
    required List<WatadProduct> products,
    required bool isReturn,
    required bool autoQty,
  }) {
    final notifier = ref.read(posSessionProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Scanner + Quick Qty Bar
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(bottom: BorderSide(color: palette.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: TextField(
                        controller: _scannerCtrl,
                        focusNode: _scannerFocus,
                        onChanged: (v) => _onScannerChanged(v, products),
                        onSubmitted: (v) => _submitScan(v, products),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          hintText: isReturn
                              ? 'امسح باركود الصنف المراد إرجاعه...'
                              : 'امسح الباركود أو اكتب الكود أو 5*باركود...',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: palette.textMuted,
                          ),
                          prefixIcon: Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 22,
                            color: palette.scannerRing,
                          ),
                          suffixIcon: Padding(
                            padding: const EdgeInsets.all(8),
                            child: _InlineBadge(
                              label: 'F2',
                              bg: palette.panel,
                              fg: palette.textSecondary,
                              border: palette.borderStrong,
                            ),
                          ),
                          filled: true,
                          fillColor: palette.inputFill,
                          hoverColor: palette.inputHoverFill,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: palette.inputBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: palette.inputBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: palette.scannerRing,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Inline '+' Add Button for mouse users
                  Tooltip(
                    message: 'إضافة الصنف (Enter)',
                    child: SizedBox(
                      width: 46,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () =>
                            _submitScan(_scannerCtrl.text, products),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: palette.primary,
                          backgroundColor: palette.heroCardBg,
                          side: BorderSide(color: palette.heroCardBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Icon(Icons.add_rounded, size: 22),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Inline Quick Qty Box (F4 / *)
                  SizedBox(
                    width: 112,
                    height: 48,
                    child: TextField(
                      controller: _quickQtyCtrl,
                      focusNode: _quickQtyFocus,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      onSubmitted: (_) => _commitQuickQty(),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      decoration: InputDecoration(
                        hintText: 'الكمية',
                        hintStyle: TextStyle(
                          fontSize: 12,
                          color: palette.textMuted,
                        ),
                        suffixIcon: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 11,
                          ),
                          child: _InlineBadge(
                            label: 'F4/*',
                            bg: autoQty ? palette.heroCardBg : palette.panel,
                            fg: autoQty ? palette.primary : palette.textSecondary,
                            border: autoQty
                                ? palette.heroCardBorder
                                : palette.borderStrong,
                          ),
                        ),
                        filled: true,
                        fillColor: palette.inputFill,
                        hoverColor: palette.inputHoverFill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: palette.inputBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: palette.inputBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: palette.primary,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Search Button (F3)
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _openProductSearch,
                      icon: const Icon(Icons.search_rounded, size: 18),
                      label: const Text(
                        'بحث (F3)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.textPrimary,
                        backgroundColor: palette.inputFill,
                        side: BorderSide(color: palette.inputBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  if (isReturn) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _openRecallReceiptForReturn,
                        icon: const Icon(Icons.receipt_long_outlined, size: 17),
                        label: const Text(
                          'استدعاء فاتورة (F5)',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: palette.danger,
                          backgroundColor: palette.heroCardBg,
                          side: BorderSide(color: palette.danger),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),

              // Return Reason Strip (ONLY in Return Mode)
              if (isReturn) ...[
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Text(
                        'سبب الإرجاع:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (final reason in _returnReasons)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: InkWell(
                            onTap: () => notifier.setReturnReason(reason),
                            splashFactory: NoSplash.splashFactory,
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: cart.returnReason == reason
                                    ? palette.primary
                                    : palette.panel,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: cart.returnReason == reason
                                      ? palette.primary
                                      : palette.border,
                                ),
                              ),
                              child: Text(
                                reason,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: cart.returnReason == reason
                                      ? palette.onPrimary
                                      : palette.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],

              // Controlled Name Search Suggestions
              if (_scannerSuggestions.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  constraints: const BoxConstraints(maxHeight: 190),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.borderStrong),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _scannerSuggestions.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: palette.border),
                    itemBuilder: (_, idx) {
                      final p = _scannerSuggestions[idx];
                      final price = p.effectiveSalePrice(p.baseUnit);
                      return InkWell(
                        onTap: () => _insertProduct(
                          product: p,
                          matchedUnit: p.baseUnit,
                        ),
                        splashFactory: NoSplash.splashFactory,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Text(
                                p.itemCode,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: palette.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  p.nameAr,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${WatadProduct.formatNumber(price)} ج.م',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: palette.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),

        // Cart Column Header + Body (horizontally scrollable on narrow MDI windows)
        Expanded(
          child: Builder(
            builder: (context) {
              final cartHeaderBar = Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: palette.panel,
                  border: Border(
                    bottom: BorderSide(color: palette.borderStrong),
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      child: Text('#', style: _thStyle(palette)),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text('الصنف والوحدة', style: _thStyle(palette)),
                    ),
                    SizedBox(
                      width: 132,
                      child: Text(
                        'الكمية',
                        textAlign: TextAlign.center,
                        style: _thStyle(palette),
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      child: Text(
                        'السعر',
                        textAlign: TextAlign.end,
                        style: _thStyle(palette),
                      ),
                    ),
                    SizedBox(
                      width: 112,
                      child: Text(
                        'الإجمالي',
                        textAlign: TextAlign.end,
                        style: _thStyle(palette),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        'حذف',
                        textAlign: TextAlign.center,
                        style: _thStyle(palette),
                      ),
                    ),
                  ],
                ),
              );

              if (cart.lines.isEmpty) {
                return Column(
                  children: [
                    LayoutBuilder(
                      builder: (_, cons) {
                        final tableW = math.max(cons.maxWidth, 600.0);
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(width: tableW, child: cartHeaderBar),
                        );
                      },
                    ),
                    Expanded(
                      child: Container(
                        color: palette.canvas,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: palette.heroCardBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: palette.heroCardBorder,
                                    ),
                                  ),
                                  child: Icon(
                                    isReturn
                                        ? Icons.assignment_return_outlined
                                        : Icons.qr_code_2_rounded,
                                    size: 28,
                                    color: palette.primary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  isReturn
                                      ? 'وضع الإرجاع نشط — امسح الأصناف المرتجعة من العميل'
                                      : 'جاهز للمسح — امسح أول صنف بالباركود أو اضغط F3 للبحث',
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }

              return LayoutBuilder(
                builder: (_, cons) {
                  final tableW = math.max(cons.maxWidth, 600.0);
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: tableW,
                      height: cons.maxHeight,
                      child: Column(
                        children: [
                          cartHeaderBar,
                          Expanded(
                            child: RepaintBoundary(
                              child: ListView.separated(
                                controller: _cartScrollCtrl,
                    itemCount: cart.lines.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: palette.border),
                    itemBuilder: (_, idx) {
                      final line = cart.lines[idx];
                      final isSelected =
                          line.lineId == cart.selectedLine?.lineId;
                      return InkWell(
                        onTap: () => notifier.selectLine(line.lineId),
                        splashFactory: NoSplash.splashFactory,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 54),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? palette.selectedRowBg
                                : palette.surface,
                            border: BorderDirectional(
                              start: BorderSide(
                                color: isSelected
                                    ? palette.primary
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 34,
                                child: Text(
                                  '${idx + 1}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textMuted,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            line.flavorLabel != null
                                                ? '${line.productName} (${line.flavorLabel})'
                                                : line.productName,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.textPrimary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (!isReturn && line.isPromoApplied) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: palette.isDark
                                                  ? const Color(0xFF064E3B)
                                                  : const Color(0xFFECFDF5),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: palette.isDark
                                                    ? const Color(0xFF10B981)
                                                    : const Color(0xFFA7F3D0),
                                              ),
                                            ),
                                            child: Text(
                                              'عرض • وفّرت ${WatadProduct.formatNumber(line.promoSavings)} ج.م',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: palette.isDark
                                                    ? const Color(0xFF6EE7B7)
                                                    : const Color(0xFF047857),
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    Text(
                                      '${line.productCode} • ${line.unitName}${line.isScaleItem ? " • ميزان" : ""}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: palette.textSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (!isReturn && line.isSplitPromoPricing)
                                      Text(
                                        '${WatadProduct.formatNumber(line.promoQtyApplied, decimals: line.promoQtyApplied % 1 == 0 ? 0 : 2)} بسعر العرض + ${WatadProduct.formatNumber(line.regularQtyApplied, decimals: line.regularQtyApplied % 1 == 0 ? 0 : 2)} عادي',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: palette.isDark
                                              ? const Color(0xFF6EE7B7)
                                              : const Color(0xFF047857),
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      )
                                    else if (!isReturn &&
                                        !line.isPromoApplied &&
                                        line.promoMinQtyMissing > 0)
                                      Text(
                                        'أضف ${WatadProduct.formatNumber(line.promoMinQtyMissing, decimals: line.promoMinQtyMissing % 1 == 0 ? 0 : 2)} لتفعيل سعر العرض',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: palette.warning,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    if (line.maxReturnableQtySnapshot != null)
                                      Text(
                                        'مرتجع مرتبط • الحد الأقصى: ${WatadProduct.formatNumber(line.maxReturnableQtySnapshot!, decimals: line.maxReturnableQtySnapshot! % 1 == 0 ? 0 : 2)}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: palette.danger,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 132,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _QtyStepBtn(
                                      icon: Icons.remove,
                                      palette: palette,
                                      onTap: () => notifier.updateLineQty(
                                        line.lineId,
                                        line.qty - 1,
                                      ),
                                    ),
                                    SizedBox(
                                      width: 58,
                                      child: Text(
                                        line.qty % 1 == 0
                                            ? line.qty.toInt().toString()
                                            : line.qty.toStringAsFixed(3),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                          color: palette.textPrimary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                    _QtyStepBtn(
                                      icon: Icons.add,
                                      palette: palette,
                                      onTap: () {
                                        final err = notifier.updateLineQty(
                                          line.lineId,
                                          line.qty + 1,
                                        );
                                        if (err != null) {
                                          _toast.show(
                                            context,
                                            message: err,
                                            tone: WatadToastTone.warning,
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 96,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      WatadProduct.formatNumber(line.unitPrice),
                                      textAlign: TextAlign.end,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: line.isPromoApplied
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: line.isPromoApplied
                                            ? (palette.isDark
                                                ? const Color(0xFF6EE7B7)
                                                : const Color(0xFF047857))
                                            : palette.textSecondary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    if (!isReturn && line.isPromoApplied)
                                      Text(
                                        WatadProduct.formatNumber(
                                          line.originalCatalogPrice,
                                        ),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: palette.textMuted,
                                          decoration:
                                              TextDecoration.lineThrough,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 112,
                                child: Text(
                                  '${WatadProduct.formatNumber(line.netLineTotal)} ج.م',
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: palette.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 48,
                                child: IconButton(
                                  onPressed: () =>
                                      notifier.removeLine(line.lineId),
                                  tooltip: 'حذف السطر (Del)',
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: palette.danger,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLeftCockpitColumn(
    BuildContext context, {
    required PosPalette palette,
    required PosSessionState session,
    required PosActiveCart cart,
    required bool isReturn,
    required double netTotal,
    required double changeDue,
  }) {
    final notifier = ref.read(posSessionProvider.notifier);
    final lastTx = session.lastCompletedTransaction;

    return Container(
      color: palette.surface,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Hero Grand Total Card (refined typography: 36px bold + 15px muted ج.م)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.heroCardBg,
                      borderRadius: BorderRadius.circular(10),
                      border:
                          Border.all(color: palette.heroCardBorder, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text(
                              isReturn
                                  ? 'المبلغ المسترد للعميل'
                                  : 'المطلوب سداده',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: palette.primary,
                              ),
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: () => _openDiscountDialog(cart),
                              splashFactory: NoSplash.splashFactory,
                              borderRadius: BorderRadius.circular(5),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.surface,
                                  borderRadius: BorderRadius.circular(5),
                                  border:
                                      Border.all(color: palette.borderStrong),
                                ),
                                child: Text(
                                  cart.discountAmount > 0
                                      ? 'خصم: -${WatadProduct.formatNumber(cart.discountAmount)} ج.م'
                                      : '+ خصم',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                WatadProduct.formatNumber(netTotal),
                                style: TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w900,
                                  color: isReturn
                                      ? palette.danger
                                      : palette.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'ج.م',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'الأصناف: ${cart.lines.length}  •  القطع: ${WatadProduct.formatNumber(cart.totalPiecesCount, decimals: cart.totalPiecesCount % 1 == 0 ? 0 : 2)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (!isReturn && cart.totalPromoSavings > 0) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: palette.isDark
                                  ? const Color(0xFF064E3B)
                                  : const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: palette.isDark
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFA7F3D0),
                              ),
                            ),
                            child: Text(
                              'وفّرت بالعروض: ${WatadProduct.formatNumber(cart.totalPromoSavings)} ج.م',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: palette.isDark
                                    ? const Color(0xFF6EE7B7)
                                    : const Color(0xFF047857),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 2. Payment Panel (Sales Mode) OR Clean Return Refund Card (Return Mode)
                  if (isReturn)
                    _buildReturnRefundCockpit(
                      palette: palette,
                      session: session,
                      cart: cart,
                      netTotal: netTotal,
                      notifier: notifier,
                    )
                  else
                    _buildSalesPaymentCockpit(
                      palette: palette,
                      session: session,
                      cart: cart,
                      netTotal: netTotal,
                      changeDue: changeDue,
                      notifier: notifier,
                    ),

                  const SizedBox(height: 10),

                  // Giant Primary Checkout CTA (height 48px)
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _checkout,
                      icon: Icon(
                        isReturn
                            ? Icons.assignment_return_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 20,
                      ),
                      label: Text(
                        isReturn
                            ? 'اعتماد المرتجع واسترداد المبلغ (F12)'
                            : 'إتمام البيع وتحصيل المبلغ (F12)',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.primary,
                        foregroundColor: palette.onPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Secondary quick actions
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 34,
                          child: OutlinedButton(
                            onPressed: _holdCart,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: palette.textPrimary,
                              side: BorderSide(color: palette.borderStrong),
                            ),
                            child: const Text(
                              'تعليق الفاتورة (F7)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 34,
                          child: OutlinedButton(
                            onPressed: () => _confirmClearCart(cart),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: palette.danger,
                              side: BorderSide(color: palette.borderStrong),
                            ),
                            child: const Text(
                              'إفراغ السلة',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Always-clear Last Completed Receipt & Change Due Strip
                  if (lastTx != null) ...[
                    const SizedBox(height: 8),
                    _LastReceiptCard(
                      tx: lastTx,
                      palette: palette,
                      onPreviewReceipt: () =>
                          _openThermalReceiptPreview(lastTx),
                      onDismiss: notifier.dismissLastCompletedTransaction,
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 8),

          // 3. Compact Always-Visible Keyboard Shortcuts Cheat-Sheet
          _ShortcutsCheatSheetCard(palette: palette),
        ],
      ),
    );
  }

  Widget _buildSalesPaymentCockpit({
    required PosPalette palette,
    required PosSessionState session,
    required PosActiveCart cart,
    required double netTotal,
    required double changeDue,
    required PosSessionNotifier notifier,
  }) {
    String shortLabel(PosPaymentMethod m) => switch (m) {
          PosPaymentMethod.cash => 'نقدي',
          PosPaymentMethod.card => 'فيزا',
          PosPaymentMethod.mixed => 'مختلط',
          PosPaymentMethod.credit => 'آجل',
        };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < PosPaymentMethod.values.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: i < PosPaymentMethod.values.length - 1 ? 5 : 0,
                  ),
                  child: Builder(
                    builder: (_) {
                      final method = PosPaymentMethod.values[i];
                      final disabled = method == PosPaymentMethod.credit &&
                          cart.customerId == null;
                      final selected = session.paymentMethod == method;
                      return Tooltip(
                        message: disabled
                            ? 'اختر عميلاً مسجلاً أولاً (F6)'
                            : method.labelAr,
                        child: InkWell(
                          onTap: disabled
                              ? null
                              : () {
                                  notifier.setPaymentMethod(method);
                                  if (method == PosPaymentMethod.mixed) {
                                    _mixedCashCtrl.text =
                                        netTotal.toStringAsFixed(2);
                                    _mixedCardCtrl.text = '0';
                                    _mixedCashFocus.requestFocus();
                                  } else if (method == PosPaymentMethod.cash) {
                                    _tenderedFocus.requestFocus();
                                  }
                                },
                          splashFactory: NoSplash.splashFactory,
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected ? palette.primary : palette.panel,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: selected
                                    ? palette.primary
                                    : palette.borderStrong,
                              ),
                            ),
                            child: Text(
                              shortLabel(method),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: disabled
                                    ? palette.textMuted
                                    : (selected
                                        ? palette.onPrimary
                                        : palette.textPrimary),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
        if (session.paymentMethod == PosPaymentMethod.cash) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: TextField(
                    controller: _tenderedCtrl,
                    focusNode: _tenderedFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                    ],
                    onChanged: (v) => notifier.setAmountTendered(
                      double.tryParse(v.trim()) ?? 0,
                    ),
                    onSubmitted: (_) => _checkout(),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      hintText: 'المدفوع من العميل (ج.م)',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: palette.textMuted,
                      ),
                      filled: true,
                      fillColor: palette.inputFill,
                      hoverColor: palette.inputHoverFill,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(7),
                        borderSide: BorderSide(color: palette.inputBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(7),
                        borderSide: BorderSide(color: palette.inputBorder),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Builder(
                builder: (_) {
                  final isUnderpaid = changeDue < -0.01;
                  final isNeutralZero = session.amountTendered <= 0.0001;
                  final displayAmount = isUnderpaid
                      ? math.max(0.0, netTotal - session.amountTendered)
                      : math.max(0.0, changeDue);
                  final bg = isUnderpaid
                      ? (isNeutralZero
                          ? palette.panel
                          : palette.warning.withValues(alpha: 0.12))
                      : (changeDue > 0.005
                          ? palette.changeSuccessBg
                          : palette.panel);
                  final border = isUnderpaid
                      ? (isNeutralZero ? palette.borderStrong : palette.warning)
                      : (changeDue > 0.005
                          ? palette.changeSuccessText.withValues(alpha: 0.5)
                          : palette.borderStrong);
                  final valColor = isUnderpaid
                      ? (isNeutralZero ? palette.textPrimary : palette.warning)
                      : (changeDue > 0.005
                          ? palette.changeSuccessText
                          : palette.textPrimary);

                  return Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          isUnderpaid ? 'المتبقي للتحصيل' : 'الباقي للعميل',
                          style: TextStyle(
                            fontSize: 10,
                            color: palette.textSecondary,
                          ),
                        ),
                        Text(
                          '${WatadProduct.formatNumber(displayAmount)} ج.م',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: valColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _BanknoteChip(
                label: 'مطابق',
                palette: palette,
                onTap: () {
                  notifier.setAmountTendered(netTotal);
                  _tenderedCtrl.text = netTotal.toStringAsFixed(2);
                  _tenderedFocus.requestFocus();
                  _tenderedCtrl.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: _tenderedCtrl.text.length,
                  );
                },
              ),
              for (final note in const [50, 100, 200, 500]) ...[
                const SizedBox(width: 4),
                _BanknoteChip(
                  label: '$note',
                  palette: palette,
                  onTap: () {
                    final next = session.amountTendered + note;
                    notifier.setAmountTendered(next);
                    _tenderedCtrl.text = next.toStringAsFixed(0);
                  },
                ),
              ],
            ],
          ),
        ] else if (session.paymentMethod == PosPaymentMethod.mixed) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'المدفوع نقدي (ج.م)',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _mixedCashCtrl,
                        focusNode: _mixedCashFocus,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                        ],
                        onChanged: (v) {
                          final cashVal = double.tryParse(v.trim()) ?? 0;
                          notifier.setMixedAmounts(cashAmount: cashVal);
                          final updated = ref.read(posSessionProvider);
                          _mixedCardCtrl.text =
                              updated.mixedCardAmount.toStringAsFixed(2);
                        },
                        onSubmitted: (_) => _checkout(),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          hintText: '0.00',
                          filled: true,
                          fillColor: palette.inputFill,
                          hoverColor: palette.inputHoverFill,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(7),
                            borderSide: BorderSide(color: palette.inputBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(7),
                            borderSide: BorderSide(color: palette.inputBorder),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'المدفوع فيزا (ج.م)',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _mixedCardCtrl,
                        focusNode: _mixedCardFocus,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                        ],
                        onChanged: (v) {
                          final cardVal = double.tryParse(v.trim()) ?? 0;
                          notifier.setMixedAmounts(cardAmount: cardVal);
                          final updated = ref.read(posSessionProvider);
                          _mixedCashCtrl.text =
                              updated.mixedCashAmount.toStringAsFixed(2);
                        },
                        onSubmitted: (_) => _checkout(),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          hintText: '0.00',
                          filled: true,
                          fillColor: palette.inputFill,
                          hoverColor: palette.inputHoverFill,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(7),
                            borderSide: BorderSide(color: palette.inputBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(7),
                            borderSide: BorderSide(color: palette.inputBorder),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (changeDue > 0.005) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: palette.changeSuccessBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: palette.changeSuccessText.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'الباقي نقداً للعميل:',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                  Text(
                    '${WatadProduct.formatNumber(changeDue)} ج.م',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: palette.changeSuccessText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildReturnRefundCockpit({
    required PosPalette palette,
    required PosSessionState session,
    required PosActiveCart cart,
    required double netTotal,
    required PosSessionNotifier notifier,
  }) {
    final isCreditRefund =
        session.paymentMethod == PosPaymentMethod.credit &&
            cart.customerId != null;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.heroCardBg.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.borderStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.assignment_return_outlined,
                size: 15,
                color: palette.danger,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'تفاصيل الاسترداد للعميل',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              if (cart.linkedSaleReceiptCode != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: palette.borderStrong),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'مربوط بالفاتورة ${cart.linkedSaleReceiptCode}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: palette.danger,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: notifier.unlinkSaleReceiptFromReturn,
                        child: Icon(
                          Icons.close,
                          size: 13,
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isCreditRefund
                        ? 'خصم من رصيد العميل'
                        : 'المبلغ المسترد من الدرج:',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${WatadProduct.formatNumber(netTotal)} ج.م',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: palette.danger,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => notifier.setPaymentMethod(PosPaymentMethod.cash),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: !isCreditRefund ? palette.primary : palette.surface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: !isCreditRefund
                            ? palette.primary
                            : palette.borderStrong,
                      ),
                    ),
                    child: Text(
                      'نقدي من الدرج',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: !isCreditRefund
                            ? palette.onPrimary
                            : palette.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Tooltip(
                  message: cart.customerId == null
                      ? 'اختر عميلاً مسجلاً أولاً (F6)'
                      : 'خصم قيمة المرتجع من مديونية العميل',
                  child: InkWell(
                    onTap: cart.customerId == null
                        ? null
                        : () =>
                            notifier.setPaymentMethod(PosPaymentMethod.credit),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color:
                            isCreditRefund ? palette.primary : palette.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isCreditRefund
                              ? palette.primary
                              : palette.borderStrong,
                        ),
                      ),
                      child: Text(
                        'خصم من حساب العميل',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: cart.customerId == null
                              ? palette.textMuted
                              : (isCreditRefund
                                  ? palette.onPrimary
                                  : palette.textPrimary),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  TextStyle _thStyle(PosPalette palette) => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: palette.textSecondary,
      );
}

class _LastReceiptCard extends StatelessWidget {
  const _LastReceiptCard({
    required this.tx,
    required this.palette,
    required this.onPreviewReceipt,
    required this.onDismiss,
  });

  final PosTransaction tx;
  final PosPalette palette;
  final VoidCallback onPreviewReceipt;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isSale = tx.mode == PosMode.sale;
    final badgeColor = isSale ? palette.changeSuccessText : palette.danger;
    final bgTint = isSale
        ? palette.changeSuccessBg
        : palette.danger.withValues(alpha: 0.09);

    return InkWell(
      onTap: onPreviewReceipt,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: bgTint,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'آخر عملية: ${tx.code}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        '(${WatadProduct.formatNumber(tx.netTotal)} ج.م)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'معاينة وطباعة الإيصال (80mm)',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      Icons.print_outlined,
                      size: 15,
                      color: badgeColor,
                    ),
                  ),
                ),
                InkWell(
                  onTap: onDismiss,
                  child: Icon(Icons.close, size: 14, color: palette.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isSale
                          ? 'الباقي للعميل: ${WatadProduct.formatNumber(tx.changeGiven)} ج.م'
                          : 'المبلغ المسترد: ${WatadProduct.formatNumber(tx.netTotal)} ج.م',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: badgeColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    'معاينة الإيصال',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeToggleChip extends StatelessWidget {
  const _ModeToggleChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeBg,
    required this.activeFg,
    required this.inactiveFg,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color activeBg;
  final Color activeFg;
  final Color inactiveFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: selected ? activeFg : inactiveFg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? activeFg : inactiveFg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CmdKeycap extends StatelessWidget {
  const _CmdKeycap(this.text, {required this.bg, required this.fg});

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: fg,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _InlineBadge extends StatelessWidget {
  const _InlineBadge({
    required this.label,
    required this.bg,
    required this.fg,
    required this.border,
  });

  final String label;
  final Color bg;
  final Color fg;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _QtyStepBtn extends StatelessWidget {
  const _QtyStepBtn({
    required this.icon,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final PosPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashFactory: NoSplash.splashFactory,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: palette.panel,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: palette.borderStrong),
        ),
        child: Icon(icon, size: 16, color: palette.textPrimary),
      ),
    );
  }
}

class _BanknoteChip extends StatelessWidget {
  const _BanknoteChip({
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final PosPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.panel,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: palette.borderStrong),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutsCheatSheetCard extends StatelessWidget {
  const _ShortcutsCheatSheetCard({required this.palette});

  final PosPalette palette;

  static const List<(String, String)> _items = [
    ('F2', 'الباركود'),
    ('F3', 'بحث صنف'),
    ('F4 / *', 'الكمية'),
    ('F5', 'فاتورة للمرتجع'),
    ('F6', 'العميل'),
    ('F7 / F8', 'تعليق/استرجاع'),
    ('F9', 'بيع / إرجاع'),
    ('F10', 'كمية تلقائية'),
    ('Del / ±', 'حذف / تعديل'),
    ('F12', 'إتمام الفاتورة'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'دليل الاختصارات السريع',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (_, c) {
              final itemW = (c.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 5,
                children: [
                  for (final pair in _items)
                    SizedBox(
                      width: itemW,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: palette.borderStrong),
                            ),
                            child: Text(
                              pair.$1,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: palette.primary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              pair.$2,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
