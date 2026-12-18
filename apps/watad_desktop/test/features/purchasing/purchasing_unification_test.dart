import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/partners/models/partner_models.dart';
import 'package:watad_desktop/features/partners/providers/partners_provider.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_invoice_models.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_invoice_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_orders_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_return_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_returns_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/widgets/supplier_advanced_search_dialog.dart';
import 'package:watad_desktop/features/purchasing/presentation/widgets/watad_supplier_picker_field.dart';

Widget _wrap(Widget child, {ProviderContainer? container}) {
  final app = MaterialApp(
    theme: WatadThemeBuilder.build(
      const ThemeSettings(
        mode: WatadThemeMode.enterpriseLight,
        density: WatadDensity.compact,
      ),
    ),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  );
  if (container != null) {
    return UncontrolledProviderScope(container: container, child: app);
  }
  return ProviderScope(child: app);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('WatadSupplierPickerField & SupplierAdvancedSearchDialog', () {
    testWidgets(
      'clicking a supplier in overlay selects it on first tap; right-click opens SupplierAdvancedSearchDialog',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final container = ProviderContainer();
        addTearDown(container.dispose);
        final suppliers = container
            .read(partnersProvider)
            .where((p) => p.isSupplier && p.isActive)
            .toList();
        expect(suppliers.length, greaterThanOrEqualTo(2));

        WatadPartner? selected;
        await tester.pumpWidget(
          _wrap(
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: 360,
                child: WatadSupplierPickerField(
                  selectedSupplierId: null,
                  onSupplierSelected: (s) => selected = s,
                ),
              ),
            ),
            container: container,
          ),
        );
        await tester.pumpAndSettle();

        // Tap field to open overlay
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();

        // First tap on second supplier row in overlay must select immediately
        final target = suppliers[1];
        await tester.tap(find.text(target.nameAr).last);
        await tester.pumpAndSettle();
        expect(selected?.id, target.id);

        // Right-click on field opens SupplierAdvancedSearchDialog
        await tester.tap(
          find.byType(TextField),
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        expect(find.text('بحث متقدم عن الموردين'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SupplierAdvancedSearchDialog filters by name/code and selects on Enter',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final container = ProviderContainer();
        addTearDown(container.dispose);
        final suppliers = container
            .read(partnersProvider)
            .where((p) => p.isSupplier && p.isActive)
            .toList();
        final target = suppliers.first;

        WatadPartner? result;
        await tester.pumpWidget(
          _wrap(
            Builder(
              builder: (ctx) => FilledButton(
                onPressed: () async {
                  result = await SupplierAdvancedSearchDialog.show(ctx);
                },
                child: const Text('open'),
              ),
            ),
            container: container,
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, target.code);
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(result?.id, target.id);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('PurchaseOrdersScreen Fixes', () {
    testWidgets(
      'no copy/sparkle icons next to PO codes and 3-dots menu opens on all rows',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_wrap(const PurchaseOrdersScreen()));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);

        final moreButtons = find.byIcon(Icons.more_vert);
        expect(moreButtons, findsWidgets);

        // Tap the last visible ⋮ button (covers closedShort/received/cancelled rows)
        await tester.tap(moreButtons.last);
        await tester.pumpAndSettle();

        expect(find.text('معاينة سريعة'), findsOneWidget);
        expect(find.text('عرض السجل'), findsOneWidget);
        expect(find.text('تكرار الأمر'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('PurchaseInvoiceEditorScreen Streamlining', () {
    testWidgets(
      'removes paper invoice fields and exposes strictly آجل and نقدي payment methods',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_wrap(const PurchaseInvoiceEditorScreen()));
        await tester.pumpAndSettle();

        expect(find.text('رقم فاتورة المورد الورقية'), findsNothing);
        expect(find.text('إجمالي الفاتورة الورقية (اختياري)'), findsNothing);

        // Dismiss auto-opened F1 supplier overlay before tapping Row 2 dropdown
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        // Open payment method dropdown (currently defaults to آجل)
        await tester.tap(find.byType(DropdownButton<PurchasePaymentMethod>));
        await tester.pumpAndSettle();

        expect(find.text('نقدي'), findsWidgets);
        expect(find.text('تحويل بنكي / InstaPay'), findsNothing);
        expect(find.text('دفعة مقدمة + آجل'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('PurchaseReturns Unified Responsive Layout', () {
    testWidgets(
      'PurchaseReturnsScreen renders cleanly at 1280x720 and narrow 720x800 snapped window',
      (tester) async {
        for (final size in [const Size(1280, 720), const Size(720, 800)]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(_wrap(const PurchaseReturnsScreen()));
          await tester.pumpAndSettle();

          expect(find.text('مرتجعات الموردين'), findsOneWidget);
          expect(find.textContaining('الكل'), findsWidgets);
          expect(find.textContaining('معتمدة'), findsWidgets);
          expect(find.textContaining('مسودة'), findsWidgets);
          expect(find.text('الأحدث أولاً'), findsOneWidget);
          expect(find.textContaining('ط§ظ„'), findsNothing);
          expect(find.textContaining('ظ…ط¹'), findsNothing);
          expect(find.textContaining(','), findsWidgets);
          expect(tester.takeException(), isNull);
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    testWidgets(
      'PurchaseReturnEditorScreen uses WatadSupplierPickerField (F1), F2 barcode, F3 search without overflow',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_wrap(const PurchaseReturnEditorScreen()));
        await tester.pumpAndSettle();

        expect(find.byType(WatadSupplierPickerField), findsOneWidget);
        expect(find.text('بحث متقدم (F3)'), findsOneWidget);
        expect(
          find.textContaining('F2: امسح باركود'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
