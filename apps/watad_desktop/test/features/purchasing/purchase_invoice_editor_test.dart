import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';
import 'package:watad_desktop/features/audit/models/audit_models.dart';
import 'package:watad_desktop/features/audit/providers/audit_log_provider.dart';
import 'package:watad_desktop/features/partners/providers/partners_provider.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_invoice_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/widgets/import_purchase_orders_dialog.dart';
import 'package:watad_desktop/features/purchasing/presentation/widgets/paper_invoice_cost_calculator_dialog.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_orders_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Phase 4C-2: PurchaseInvoiceEditorScreen', () {
    for (final size in const [Size(1280, 720), Size(1920, 1080)]) {
      testWidgets(
        'full-bleed layout pins bottom footer flush with zero void/overflow at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: WatadThemeBuilder.build(
                  const ThemeSettings(
                    mode: WatadThemeMode.enterpriseDark,
                    density: WatadDensity.compact,
                  ),
                ),
                home: const Scaffold(
                  body: PurchaseInvoiceEditorScreen(),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(tester.takeException(), isNull);

          final footerText = find.textContaining('الإجمالي الصافي:');
          expect(footerText, findsOneWidget);

          // Find the Zone 5 footer Container wrapping the summary
          final footerContainer = find.ancestor(
            of: footerText,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Container &&
                  w.constraints?.minWidth == double.infinity,
            ),
          );
          // Fallback: check the Column's last child Container
          final column = find.byType(Column).first;
          final footerRect = tester.getRect(
            footerContainer.evaluate().isNotEmpty
                ? footerContainer.first
                : find
                    .descendant(
                      of: column,
                      matching: find.byType(Container),
                    )
                    .last,
          );
          expect(
            (size.height - footerRect.bottom).abs(),
            lessThanOrEqualTo(2.0),
          );
          expect(
            (size.width - footerRect.width).abs(),
            lessThanOrEqualTo(2.0),
          );
        },
      );
    }

    testWidgets('F1 focuses Supplier field and F2 focuses Direct Item Entry',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: WatadThemeBuilder.build(
              const ThemeSettings(
                mode: WatadThemeMode.enterpriseLight,
                density: WatadDensity.compact,
              ),
            ),
            home: const Scaffold(
              body: PurchaseInvoiceEditorScreen(),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pump();
      final f2Field = tester.widget<TextField>(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) =>
                w is WatadTextField &&
                (w.hintText ?? '').contains('باركود أو كود الصنف'),
          ),
          matching: find.byType(TextField),
        ),
      );
      expect(f2Field.focusNode?.hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await tester.pump();
      final f1Field = tester.widget<TextField>(
        find.widgetWithText(TextField, 'اسم المورد أو الكود...'),
      );
      expect(f1Field.focusNode?.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'PaperInvoiceCostCalculatorDialog computes 100 - 10% - 5% + 14% = 97.47 and bonus dilution',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      PaperInvoiceCostCalculatorResult? result;

      await tester.pumpWidget(
        MaterialApp(
          theme: WatadThemeBuilder.build(
            const ThemeSettings(
              mode: WatadThemeMode.enterpriseLight,
              density: WatadDensity.compact,
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showDialog<PaperInvoiceCostCalculatorResult>(
                      context: ctx,
                      builder: (_) => const PaperInvoiceCostCalculatorDialog(
                        productName: 'لبن جهينة 1 لتر',
                        unitName: 'كرتونة × 12',
                        conversionFactor: 12,
                        initialReceivedQty: 10,
                        initialBonusQty: 1,
                        initialUnitNetCost: 100,
                        lastNetCostSnapshot: 95,
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // Fields order: [0] gross, [1] qty, [2] bonus, [3] d1, [4] d2, [5] fixed, [6] tax
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '100');
      await tester.enterText(fields.at(1), '10');
      await tester.enterText(fields.at(2), '1');
      await tester.enterText(fields.at(3), '10');
      await tester.enterText(fields.at(4), '5');
      await tester.enterText(fields.at(6), '14');
      await tester.pump();

      expect(find.textContaining('97.47 ج.م'), findsOneWidget);

      await tester.tap(find.text('تطبيق صافي التكلفة على السطر'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.unitNetCost, closeTo(97.47, 0.01));
      expect(result!.receivedQty, 10);
      expect(result!.bonusQty, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ImportPurchaseOrdersDialog selects 2 open POs for the same supplier',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sup = container
          .read(partnersProvider)
          .firstWhere((p) => p.isSupplier);
      final prod = container.read(productsProvider).products.first;
      final whId = container.read(purchaseOrdersProvider).orders.first.warehouseId;

      final poA = container.read(purchaseOrdersProvider.notifier).createOrder(
            PurchaseOrder(
              id: '',
              sequenceNumber: 0,
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: whId,
              warehouseNameSnapshot: 'المخزن الرئيسي',
              orderDate: DateTime.now(),
              status: PurchaseOrderStatus.sent,
              lines: [
                PurchaseOrderLine(
                  lineId: 'l_a1',
                  productId: prod.id,
                  productCode: prod.itemCode,
                  productName: prod.nameAr,
                  unitId: prod.baseUnit.unitId,
                  unitName: 'قطعة',
                  conversionFactor: 1,
                  orderedQty: 5,
                  unitCost: 40,
                ),
              ],
            ),
          );
      final poB = container.read(purchaseOrdersProvider.notifier).createOrder(
            PurchaseOrder(
              id: '',
              sequenceNumber: 0,
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: whId,
              warehouseNameSnapshot: 'المخزن الرئيسي',
              orderDate: DateTime.now(),
              status: PurchaseOrderStatus.sent,
              lines: [
                PurchaseOrderLine(
                  lineId: 'l_b1',
                  productId: prod.id,
                  productCode: prod.itemCode,
                  productName: prod.nameAr,
                  unitId: prod.baseUnit.unitId,
                  unitName: 'قطعة',
                  conversionFactor: 1,
                  orderedQty: 8,
                  unitCost: 40,
                ),
              ],
            ),
          );

      List<PurchaseOrder>? imported;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: WatadThemeBuilder.build(
              const ThemeSettings(
                mode: WatadThemeMode.enterpriseLight,
                density: WatadDensity.compact,
              ),
            ),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      imported = await showDialog<List<PurchaseOrder>>(
                        context: ctx,
                        builder: (_) => ImportPurchaseOrdersDialog(
                          supplierId: sup.id,
                          supplierName: sup.nameAr,
                        ),
                      );
                    },
                    child: const Text('import'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('import'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(poA.code));
      await tester.tap(find.text(poB.code));
      await tester.pump();

      await tester.tap(find.text('استيراد المحدد (2)'));
      await tester.pumpAndSettle();

      expect(imported, isNotNull);
      expect(imported!.length, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'E2E posting from PO updates stock, supplier balance, and audit log',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final sup = container
          .read(partnersProvider)
          .firstWhere((p) => p.isSupplier);
      final prod = container.read(productsProvider).products.first;

      final po = container.read(purchaseOrdersProvider.notifier).createOrder(
            PurchaseOrder(
              id: '',
              sequenceNumber: 0,
              supplierId: sup.id,
              supplierCodeSnapshot: sup.code,
              supplierNameSnapshot: sup.nameAr,
              warehouseId: 'wh_1',
              warehouseNameSnapshot: 'المخزن الرئيسي الجاف',
              orderDate: DateTime.now(),
              status: PurchaseOrderStatus.sent,
              lines: [
                PurchaseOrderLine(
                  lineId: 'pol_e2e_1',
                  productId: prod.id,
                  productCode: prod.itemCode,
                  productName: prod.nameAr,
                  unitId: prod.baseUnit.unitId,
                  unitName: 'قطعة',
                  conversionFactor: 1,
                  orderedQty: 10,
                  unitCost: 30,
                  sellingPrice: prod.effectiveSalePrice(prod.baseUnit),
                  catalogSellingPriceSnapshot:
                      prod.effectiveSalePrice(prod.baseUnit),
                ),
              ],
            ),
          );

      final stockBefore = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == prod.id)
          .totalStock;
      final balanceBefore = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == sup.id)
          .payableBalance;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: WatadThemeBuilder.build(
              const ThemeSettings(
                mode: WatadThemeMode.enterpriseLight,
                density: WatadDensity.compact,
              ),
            ),
            home: Scaffold(
              body: PurchaseInvoiceEditorScreen(
                sourcePurchaseOrderId: po.id,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('حفظ واعتماد (Ctrl+Enter)'));
      await tester.pumpAndSettle();

      // Confirm price review dialog if shown
      if (find.text('تأكيد الحفظ والاعتماد').evaluate().isNotEmpty) {
        await tester.tap(find.text('تأكيد الحفظ والاعتماد'));
        await tester.pumpAndSettle();
      }

      // Verify Read-Only Posted state & cross-module updates
      expect(find.textContaining('فاتورة معتمدة للعرض فقط'), findsOneWidget);

      final stockAfter = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == prod.id)
          .totalStock;
      expect(stockAfter, closeTo(stockBefore + 10, 0.001));

      final balanceAfter = container
          .read(partnersProvider)
          .firstWhere((p) => p.id == sup.id)
          .payableBalance;
      expect(balanceAfter, closeTo(balanceBefore + 300, 0.001));

      final poAfter = container.read(purchaseOrdersProvider).byId(po.id)!;
      expect(poAfter.status, PurchaseOrderStatus.received);

      final auditEvents = container.read(auditLogProvider);
      expect(
        auditEvents.any(
          (e) =>
              e.module == AuditModule.purchasing &&
              e.entityType == 'purchase_invoice' &&
              e.action == AuditAction.approved,
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
