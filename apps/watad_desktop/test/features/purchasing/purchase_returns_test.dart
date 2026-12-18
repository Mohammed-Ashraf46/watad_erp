import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/audit/models/audit_models.dart';
import 'package:watad_desktop/features/audit/providers/audit_log_provider.dart';
import 'package:watad_desktop/features/master_data/providers/warehouses_provider.dart';
import 'package:watad_desktop/features/partners/providers/partners_provider.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_order_models.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_return_models.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_return_editor_screen.dart';
import 'package:watad_desktop/features/purchasing/presentation/purchase_returns_screen.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_invoices_provider.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_returns_provider.dart';
import 'package:watad_desktop/features/purchasing/utils/purchase_return_engine.dart';

Widget _wrapScreen(Widget child, {ProviderContainer? container}) {
  final widget = MaterialApp(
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
    return UncontrolledProviderScope(container: container, child: widget);
  }
  return ProviderScope(child: widget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('PurchaseReturnEngine & ShareFormatter', () {
    test('validateBeforePost rejects empty lines and excessive return qty', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final products = container.read(productsProvider).products;
      final warehouses = container.read(warehousesProvider);
      final firstProd = products.first;
      final invoice = container.read(purchaseInvoicesProvider).first;

      final emptyRet = PurchaseReturn(
        id: '',
        sequenceNumber: 99,
        supplierId: 'sup_1',
        supplierCodeSnapshot: 'SUP001',
        supplierNameSnapshot: 'مورد تجريبي',
        warehouseId: 'wh_main',
        warehouseNameSnapshot: 'المخزن الرئيسي',
        returnDate: DateTime(2026, 12, 7),
        settlementMethod: PurchaseReturnSettlement.deductFromBalance,
        defaultReason: PurchaseReturnReason.damaged,
        lines: const [],
      );
      expect(
        PurchaseReturnEngine.validateBeforePost(
          doc: emptyRet,
          products: products,
          warehouses: warehouses,
        ),
        isNotNull,
      );

      final overStockRet = emptyRet.copyWith(
        lines: [
          PurchaseReturnLine(
            lineId: 'l1',
            productId: firstProd.id,
            productCode: firstProd.itemCode,
            productName: firstProd.nameAr,
            unitId: firstProd.baseUnit.unitId,
            unitName: 'وحدة أساسية',
            conversionFactor: 1,
            returnQty: 999999,
            unitNetCost: 50,
          ),
        ],
      );
      expect(
        PurchaseReturnEngine.validateBeforePost(
          doc: overStockRet,
          products: products,
          warehouses: warehouses,
        ),
        contains('الرصيد المتاح في المخزن'),
      );

      final invLine = invoice.lines.first;
      final overInvoiceRet = emptyRet.copyWith(
        linkedInvoiceId: invoice.id,
        linkedInvoiceCode: invoice.code,
        warehouseId: invoice.warehouseId,
        supplierId: invoice.supplierId,
        lines: [
          PurchaseReturnLine(
            lineId: 'l2',
            sourceInvoiceLineId: invLine.lineId,
            productId: invLine.productId,
            productCode: invLine.productCode,
            productName: invLine.productName,
            unitId: invLine.unitId,
            unitName: invLine.unitName,
            conversionFactor: invLine.conversionFactor,
            returnQty: invLine.remainingReturnableQty + 5,
            unitNetCost: invLine.unitNetCost,
          ),
        ],
      );
      expect(
        PurchaseReturnEngine.validateBeforePost(
          doc: overInvoiceRet,
          products: products,
          warehouses: warehouses,
          sourceInvoice: invoice,
        ),
        contains('تجاوز الحد المسموح للإرجاع'),
      );
    });

    test('PurchaseReturnShareFormatter outputs Arabic WhatsApp summary', () {
      final ret = PurchaseReturn(
        id: 'pr_1',
        sequenceNumber: 1,
        status: PurchaseReturnStatus.posted,
        supplierId: 'sup_1',
        supplierCodeSnapshot: 'SUP001',
        supplierNameSnapshot: 'شركة النيل',
        warehouseId: 'wh_main',
        warehouseNameSnapshot: 'المخزن الرئيسي',
        linkedInvoiceId: 'pi_1',
        linkedInvoiceCode: 'PI000000001',
        returnDate: DateTime(2026, 12, 7),
        settlementMethod: PurchaseReturnSettlement.deductFromBalance,
        defaultReason: PurchaseReturnReason.damaged,
        headerDeductionType: HeaderDiscountType.fixed,
        headerDeductionValue: 10,
        lines: const [
          PurchaseReturnLine(
            lineId: 'l1',
            productId: 'prod_1',
            productCode: '100001',
            productName: 'أرز الضحى 1 كجم',
            unitId: 'u1',
            unitName: 'قطعة',
            conversionFactor: 1,
            returnQty: 5,
            unitNetCost: 30,
          ),
        ],
      );
      final txt = PurchaseReturnShareFormatter.formatForWhatsApp(
        ret,
        includePrices: true,
      );
      expect(txt, contains('PR000000001'));
      expect(txt, contains('شركة النيل'));
      expect(txt, contains('140'));
    });
  });

  group('PurchaseReturnsNotifier E2E', () {
    test('postReturn deducts stock, reduces supplier payable, and links PI', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final invoices = container.read(purchaseInvoicesProvider);
      final postedInvoice = invoices.firstWhere(
        (i) => i.status.name == 'posted' && i.hasReturnableLines,
      );
      final invLine = postedInvoice.lines.first;

      final prodBefore = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == invLine.productId);
      final stockBefore = prodBefore.warehouseStocks
          .where((w) => w.warehouseId == postedInvoice.warehouseId)
          .fold(0.0, (sum, w) => sum + w.currentQty);

      final supBefore = container
          .read(partnersProvider)
          .firstWhere((s) => s.id == postedInvoice.supplierId);

      final returnQty = stockBefore >= 1 ? 1.0 : 0.0;
      if (returnQty == 0) return;

      final draft = PurchaseReturn(
        id: '',
        sequenceNumber: 0,
        status: PurchaseReturnStatus.draft,
        supplierId: postedInvoice.supplierId,
        supplierCodeSnapshot: postedInvoice.supplierCodeSnapshot,
        supplierNameSnapshot: postedInvoice.supplierNameSnapshot,
        warehouseId: postedInvoice.warehouseId,
        warehouseNameSnapshot: postedInvoice.warehouseNameSnapshot,
        linkedInvoiceId: postedInvoice.id,
        linkedInvoiceCode: postedInvoice.code,
        returnDate: DateTime.now(),
        settlementMethod: PurchaseReturnSettlement.deductFromBalance,
        defaultReason: PurchaseReturnReason.damaged,
        lines: [
          PurchaseReturnLine(
            lineId: 'pr_test_line_1',
            sourceInvoiceLineId: invLine.lineId,
            productId: invLine.productId,
            productCode: invLine.productCode,
            productName: invLine.productName,
            unitId: invLine.unitId,
            unitName: invLine.unitName,
            conversionFactor: invLine.conversionFactor,
            maxReturnableQtySnapshot: invLine.remainingReturnableQty,
            returnQty: returnQty,
            unitNetCost: invLine.unitNetCost,
            reason: PurchaseReturnReason.damaged,
          ),
        ],
      );

      final res =
          container.read(purchaseReturnsProvider.notifier).postReturn(draft);
      expect(res.error, isNull);
      expect(res.posted, isNotNull);
      final posted = res.posted!;
      expect(posted.status, PurchaseReturnStatus.posted);

      final prodAfter = container
          .read(productsProvider)
          .products
          .firstWhere((p) => p.id == invLine.productId);
      final stockAfter = prodAfter.warehouseStocks
          .where((w) => w.warehouseId == postedInvoice.warehouseId)
          .fold(0.0, (sum, w) => sum + w.currentQty);
      expect(
        stockAfter,
        closeTo(stockBefore - (returnQty * invLine.conversionFactor), 0.001),
      );

      final supAfter = container
          .read(partnersProvider)
          .firstWhere((s) => s.id == postedInvoice.supplierId);
      final expectedBalance =
          (supBefore.payableBalance - posted.netTotal).clamp(0.0, double.infinity);
      expect(supAfter.payableBalance, closeTo(expectedBalance, 0.01));

      final updatedInvoice = container
          .read(purchaseInvoicesProvider.notifier)
          .byId(postedInvoice.id)!;
      expect(updatedInvoice.linkedReturnIds, contains(posted.id));
      expect(updatedInvoice.linkedReturnCodes, contains(posted.code));

      final audits = container.read(auditLogProvider);
      expect(
        audits.any(
          (a) =>
              a.entityType == 'purchase_return' &&
              a.entityId == posted.id &&
              a.action == AuditAction.approved,
        ),
        isTrue,
      );
    });
  });

  group('PurchaseReturns UI Layout & Overflow Tests', () {
    testWidgets('PurchaseReturnsScreen renders cleanly at 1280x720',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_wrapScreen(const PurchaseReturnsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('مرتجعات الموردين'), findsOneWidget);
      expect(find.text('PR000000001'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'PurchaseReturnEditorScreen renders cleanly at 1280x720 & 1920x1080',
        (tester) async {
      for (final size in [const Size(1280, 720), const Size(1920, 1080)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          _wrapScreen(const PurchaseReturnEditorScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('PR0000000'), findsOneWidget);
        expect(find.text('حفظ مؤقت (Ctrl+S)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('PurchaseReturnEditorScreen pushes lines from sourceInvoiceId',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final postedInv = container
          .read(purchaseInvoicesProvider)
          .firstWhere((i) => i.status.name == 'posted' && i.hasReturnableLines);

      await tester.pumpWidget(
        _wrapScreen(
          PurchaseReturnEditorScreen(sourceInvoiceId: postedInv.id),
          container: container,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مرتبط بفاتورة ${postedInv.code}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
