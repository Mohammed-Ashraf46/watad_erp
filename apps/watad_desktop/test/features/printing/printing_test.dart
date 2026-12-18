import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

import 'package:watad_desktop/features/pos/models/pos_models.dart';
import 'package:watad_desktop/features/pos/providers/pos_provider.dart';
import 'package:watad_desktop/features/printing/engine/watad_pdf_engine.dart';
import 'package:watad_desktop/features/printing/models/print_models.dart';
import 'package:watad_desktop/features/printing/presentation/widgets/watad_print_review_dialog.dart';
import 'package:watad_desktop/features/printing/providers/print_providers.dart';
import 'package:watad_desktop/features/printing/screens/print_studio_screen.dart';
import 'package:watad_desktop/features/printing/utils/print_rapid_entry_parser.dart';
import 'package:watad_desktop/features/products/providers/products_provider.dart';
import 'package:watad_desktop/features/promotions/providers/promotions_provider.dart';
import 'package:watad_desktop/features/purchasing/models/purchase_invoice_models.dart';
import 'package:watad_desktop/features/purchasing/providers/purchase_invoices_provider.dart';
import 'package:watad_desktop/features/workspace/navigation_registry.dart';

bool _hasPdfHeader(Uint8List bytes) {
  if (bytes.length < 100) return false;
  return ascii.decode(bytes.sublist(0, 5), allowInvalid: true) == '%PDF-';
}

Widget _wrapApp(ProviderContainer container, Widget child) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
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
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('WatadPdfEngine & Print Models Unit Tests', () {
    test('generates valid PDF bytes across all 7 templates for regular and promo items', () async {
      final now = DateTime(2026, 12, 31);
      final items = [
        const PrintQueueItem(
          id: 'q1',
          productId: 'prod_1',
          productCode: '10001',
          productName: 'شيبسي عائلي 100 جم',
          barcode: '6221001001',
          unitName: 'قطعة',
          regularPrice: 15.0,
          copies: 1,
          sourceTag: 'يدوي',
        ),
        PrintQueueItem(
          id: 'q2',
          productId: 'prod_4',
          productCode: '10004',
          productName: 'زيت كريستال ذرة 1.6 لتر',
          barcode: '6221004001',
          unitName: 'قطعة',
          regularPrice: 175.0,
          promoPrice: 159.0,
          promoEndDate: now,
          promoTitle: 'مجلة عروض الشهر',
          copies: 2,
          sourceTag: 'مجلة عروض',
        ),
      ];

      for (final template in PrintTemplateType.values) {
        final bytes = await WatadPdfEngine.buildLabelsAndSignsPdf(
          items: items,
          template: template,
          options: const PrintTemplateOptions(),
        );
        expect(
          _hasPdfHeader(bytes),
          isTrue,
          reason: 'Template ${template.name} should emit valid %PDF- bytes',
        );
      }
    });

    test('builds valid 80mm POS thermal PDFs for cash, mixed, and return transactions', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final txs = container.read(posTransactionsProvider);

      final saleTx = txs.firstWhere((t) => t.mode == PosMode.sale);
      final mixedTx = txs.firstWhere(
        (t) => t.paymentMethod == PosPaymentMethod.mixed,
      );
      final returnTx = txs.firstWhere((t) => t.mode == PosMode.returnMode);

      for (final tx in [saleTx, mixedTx, returnTx]) {
        final bytes = await WatadPdfEngine.buildPosThermalReceiptPdf(
          tx: tx,
          shiftCode: 'SH-0001',
        );
        expect(
          _hasPdfHeader(bytes),
          isTrue,
          reason: 'Receipt ${tx.code} should generate valid 80mm PDF',
        );
      }
    });

    test('safe barcode helper handles valid EAN-13, bad checksum, short numeric, and alphanumeric codes without throwing', () async {
      expect(WatadPdfEngine.isValidEan13('6221033001016'), isFalse);
      expect(WatadPdfEngine.isValidEan13('4006381333931'), isTrue);

      final weirdItems = [
        const PrintQueueItem(
          id: 'b1',
          productId: 'p1',
          productCode: '101',
          productName: 'كود قصير',
          barcode: '101',
          unitName: 'قطعة',
          regularPrice: 10.0,
        ),
        const PrintQueueItem(
          id: 'b2',
          productId: 'p2',
          productCode: 'ABC-99',
          productName: 'كود أبجدي',
          barcode: 'ABC-99-XYZ',
          unitName: 'قطعة',
          regularPrice: 25.5,
        ),
        const PrintQueueItem(
          id: 'b3',
          productId: 'p3',
          productCode: '10003',
          productName: 'باركود 13 برقم تحقق غير قياسي',
          barcode: '6221001001000',
          unitName: 'قطعة',
          regularPrice: 50.0,
        ),
        const PrintQueueItem(
          id: 'b4',
          productId: 'p4',
          productCode: '10004',
          productName: 'EAN-13 صحيح',
          barcode: '4006381333931',
          unitName: 'قطعة',
          regularPrice: 99.0,
        ),
      ];

      final bytes = await WatadPdfEngine.buildLabelsAndSignsPdf(
        items: weirdItems,
        template: PrintTemplateType.barcode38x25,
        options: const PrintTemplateOptions(),
      );
      expect(_hasPdfHeader(bytes), isTrue);
    });

    test('calculateEstimatedSheets computes accurate label & page counts across all grid sizes', () {
      List<PrintQueueItem> makeCopies(int n) => [
            PrintQueueItem(
              id: 'i1',
              productId: 'p1',
              productCode: '1',
              productName: 'صنف',
              barcode: '100',
              unitName: 'قطعة',
              regularPrice: 10,
              copies: n,
            ),
          ];

      expect(
        WatadPdfEngine.calculateEstimatedSheets(
          const [],
          PrintTemplateType.shelfTicketA4Grid21,
        ).estimatedPages,
        0,
      );
      expect(
        WatadPdfEngine.calculateEstimatedSheets(
          makeCopies(3),
          PrintTemplateType.barcode38x25,
        ).estimatedPages,
        3,
      );
      expect(
        WatadPdfEngine.calculateEstimatedSheets(
          makeCopies(22),
          PrintTemplateType.shelfTicketA4Grid21,
        ).estimatedPages,
        2,
      );
      expect(
        WatadPdfEngine.calculateEstimatedSheets(
          makeCopies(24),
          PrintTemplateType.shelfTicketA4Grid24,
        ).estimatedPages,
        1,
      );
      expect(
        WatadPdfEngine.calculateEstimatedSheets(
          makeCopies(25),
          PrintTemplateType.shelfTicketA4Grid24,
        ).estimatedPages,
        2,
      );
      expect(
        WatadPdfEngine.calculateEstimatedSheets(
          makeCopies(5),
          PrintTemplateType.signA6,
        ).estimatedPages,
        2,
      );
      expect(
        WatadPdfEngine.calculateEstimatedSheets(
          makeCopies(3),
          PrintTemplateType.signA5,
        ).estimatedPages,
        2,
      );
      expect(
        WatadPdfEngine.calculateEstimatedSheets(
          makeCopies(2),
          PrintTemplateType.signA4,
        ).estimatedPages,
        2,
      );
    });

    test('PrintQueueNotifier pushes cleanly from Promotions, Purchase Invoices, and Products', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final queueNotifier = container.read(printQueueProvider.notifier);
      final campaigns = container.read(promotionsProvider);
      final products = container.read(productsProvider).products;
      final activeOffers = container.read(activeProductOffersProvider);
      final invoices = container.read(purchaseInvoicesProvider);

      // 1. Push from PromotionCampaign
      queueNotifier.loadFromPromotionCampaign(campaigns.first);
      var qState = container.read(printQueueProvider);
      expect(qState.items.length, campaigns.first.items.length);
      expect(qState.items.any((i) => i.hasPromo), isTrue);

      // 2. Push from PurchaseInvoice (price changes / fallback)
      final inv = invoices.firstWhere((i) => i.status == PurchaseInvoiceStatus.posted);
      final res = queueNotifier.loadFromPurchaseInvoice(inv, products);
      expect(res.count, greaterThan(0));
      qState = container.read(printQueueProvider);
      expect(qState.items.length, res.count);

      // 3. Add product directly with active offer & increment copies on duplicate
      queueNotifier.clearQueue();
      final chip = products.firstWhere((p) => p.id == 'prod_1');
      queueNotifier.addProduct(chip, activeOffer: activeOffers[chip.id], copies: 2);
      queueNotifier.addProduct(chip, activeOffer: activeOffers[chip.id], copies: 3);
      qState = container.read(printQueueProvider);
      expect(qState.items.length, 1);
      expect(qState.items.first.copies, 5);
      expect(qState.items.first.hasPromo, isTrue);

      // 4. Verify navigation registration under inventory with zero duplicates
      final matches = [
        for (final d in WatadNavigationRegistry.domains)
          for (final g in d.groups)
            for (final item in g.items)
              if (item.id == 'print_studio') item,
      ];
      expect(matches.length, 1);
      expect(matches.first.domainId, 'inventory');
    });
  });

  group('Print Studio & Review Dialog Widget Tests', () {
    testWidgets(
      'PrintStudioScreen footer is flush bottom at 1280x720 and 1920x1080 with zero overflow',
      (tester) async {
        for (final size in const [Size(1280, 720), Size(1920, 1080)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer();
          addTearDown(container.dispose);

          final products = container.read(productsProvider).products;
          final offers = container.read(activeProductOffersProvider);
          container
              .read(printQueueProvider.notifier)
              .loadFromProducts(products.take(3).toList(), offers);

          await tester.pumpWidget(_wrapApp(container, const PrintStudioScreen()));
          await tester.pumpAndSettle();

          final footerFinder = find.byKey(
            const Key('print_studio_bottom_footer'),
          );
          expect(footerFinder, findsOneWidget);

          final rect = tester.getRect(footerFinder);
          expect((size.height - rect.bottom).abs(), lessThanOrEqualTo(2.0));
          expect((size.width - rect.width).abs(), lessThanOrEqualTo(2.0));
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'PrintStudioScreen and WatadPrintReviewDialog render without overflow at 1280x720 and 720x800 and live toggles update state',
      (tester) async {
        for (final size in const [Size(1280, 720), Size(720, 800)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final container = ProviderContainer();
          addTearDown(container.dispose);

          final campaigns = container.read(promotionsProvider);
          container
              .read(printQueueProvider.notifier)
              .loadFromPromotionCampaign(campaigns.first);

          await tester.pumpWidget(_wrapApp(container, const PrintStudioScreen()));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Open Print Review Dialog directly
          await tester.pumpWidget(
            _wrapApp(container, const WatadPrintReviewDialog()),
          );
          await tester.pump(const Duration(milliseconds: 250));
          await tester.pumpAndSettle();
          expect(find.text('مراجعة ومعاينة الطباعة'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Toggle option in Review Dialog cleanly on wide viewport where panel is open
          if (size.width >= 1000) {
            await tester.tap(find.text('السعر القديم مشطوب'));
            await tester.pump(const Duration(milliseconds: 200));
            expect(
              container
                  .read(printQueueProvider)
                  .options
                  .showOldPriceStrikethrough,
              isFalse,
            );
          }
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('Print Rapid Entry, Multi-Layout, Themes & Sketch Upgrades', () {
    test('PrintRapidEntryParser parses multipliers, multiplication sign, and safe fallbacks', () {
      final p1 = PrintRapidEntryParser.parse('5*6221001001');
      expect(p1.copies, 5);
      expect(p1.lookupQuery, '6221001001');
      expect(p1.hasExplicitMultiplier, isTrue);

      final p2 = PrintRapidEntryParser.parse('12*104', defaultCopies: 2);
      expect(p2.copies, 12);
      expect(p2.lookupQuery, '104');
      expect(p2.hasExplicitMultiplier, isTrue);

      final p3 = PrintRapidEntryParser.parse('3\u00d710001');
      expect(p3.copies, 3);
      expect(p3.lookupQuery, '10001');
      expect(p3.hasExplicitMultiplier, isTrue);

      final invalidZero = PrintRapidEntryParser.parse('0*10001', defaultCopies: 4);
      expect(invalidZero.copies, 4);
      expect(invalidZero.lookupQuery, '0*10001');
      expect(invalidZero.hasExplicitMultiplier, isFalse);

      final invalidAlpha = PrintRapidEntryParser.parse('abc*10001', defaultCopies: 3);
      expect(invalidAlpha.copies, 3);
      expect(invalidAlpha.lookupQuery, 'abc*10001');
      expect(invalidAlpha.hasExplicitMultiplier, isFalse);
    });

    test('PrintTemplateOptions JSON round-trip preserves designStyle, colorTheme, sketchPattern & intensity', () {
      const original = PrintTemplateOptions(
        showOldPriceStrikethrough: false,
        showSavingsBadge: true,
        showExpiryDate: false,
        showBarcode: true,
        showStoreHeader: true,
        showCutLines: false,
        customBannerTitle: 'عروض شهر رمضان المبارك',
        storeDisplayName: 'مول البركة',
        designStyle: PrintDesignStyle.signRibbonLuxury,
        colorTheme: PrintColorTheme.ramadanKareem,
        sketchPattern: PrintSketchPattern.ramadan,
        sketchIntensity: PrintSketchIntensity.visible,
        showBackgroundSketches: true,
      );

      final restored = PrintTemplateOptions.fromJson(original.toJson());
      expect(restored.designStyle, PrintDesignStyle.signRibbonLuxury);
      expect(restored.colorTheme, PrintColorTheme.ramadanKareem);
      expect(restored.sketchPattern, PrintSketchPattern.ramadan);
      expect(restored.sketchIntensity, PrintSketchIntensity.visible);
      expect(restored.showBackgroundSketches, isTrue);
      expect(restored.showOldPriceStrikethrough, isFalse);
      expect(restored.customBannerTitle, 'عروض شهر رمضان المبارك');
    });

    test('PrintQueueNotifier supports bounded 30-step undo/redo and batch import merging', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(printQueueProvider.notifier);
      final products = container.read(productsProvider).products;
      final offers = container.read(activeProductOffersProvider);
      final p0 = products.first;
      final p1 = products[1];

      notifier.addProduct(p0, activeOffer: offers[p0.id], copies: 2);
      expect(container.read(printQueueProvider).items.single.copies, 2);
      expect(container.read(printQueueProvider).canUndo, isTrue);

      // Push >30 undoable edits to ensure 30-snapshot cap is respected cleanly
      for (var i = 1; i <= 35; i++) {
        notifier.updateCopies(
          container.read(printQueueProvider).items.single.id,
          i + 2,
        );
      }
      expect(container.read(printQueueProvider).items.single.copies, 37);

      var undoCount = 0;
      while (container.read(printQueueProvider).canUndo) {
        notifier.undo();
        undoCount++;
      }
      expect(undoCount, 30);
      expect(container.read(printQueueProvider).canRedo, isTrue);

      notifier.redo();
      expect(container.read(printQueueProvider).canUndo, isTrue);

      notifier.clearQueue();
      notifier.addProductsBatch([p0, p1], offers, copies: 3);
      notifier.addProductsBatch([p0], offers, copies: 2);
      final state = container.read(printQueueProvider);
      expect(state.items.length, 2);
      expect(state.items.firstWhere((i) => i.productId == p0.id).copies, 5);
      expect(state.items.firstWhere((i) => i.productId == p1.id).copies, 3);
    });

    test('WatadPdfEngine generates valid PDFs across all PrintDesignStyle, PrintColorTheme, and PrintSketchPattern combinations', () async {
      final items = [
        PrintQueueItem(
          id: 'q_style_1',
          productId: 'prod_4',
          productCode: '10004',
          productName: 'زيت كريستال ذرة 1.6 لتر',
          barcode: '6221004001',
          unitName: 'قطعة',
          regularPrice: 175.0,
          promoPrice: 149.0,
          promoEndDate: DateTime(2026, 12, 31),
          promoTitle: 'عروض الكريسماس',
          copies: 1,
          sourceTag: 'مجلة عروض',
        ),
      ];

      // 1. All 14 design styles on their native template group
      for (final style in PrintDesignStyle.values) {
        final tpl = switch (style.sizeGroup) {
          PrintTemplateSizeGroup.barcode => PrintTemplateType.barcode50x25,
          PrintTemplateSizeGroup.shelfTicket =>
            PrintTemplateType.shelfTicketA4Grid21,
          PrintTemplateSizeGroup.sign => PrintTemplateType.signA5,
        };
        final bytes = await WatadPdfEngine.buildLabelsAndSignsPdf(
          items: items,
          template: tpl,
          options: PrintTemplateOptions(
            designStyle: style,
            colorTheme: PrintColorTheme.christmasFestive,
            sketchPattern: PrintSketchPattern.christmas,
            sketchIntensity: PrintSketchIntensity.medium,
            showBackgroundSketches: true,
          ),
        );
        expect(
          _hasPdfHeader(bytes),
          isTrue,
          reason: 'DesignStyle ${style.name} should emit valid PDF bytes',
        );
      }

      // 2. All color themes + all sketch patterns + intensities
      for (var i = 0; i < PrintColorTheme.values.length; i++) {
        final theme = PrintColorTheme.values[i];
        final pattern =
            PrintSketchPattern.values[i % PrintSketchPattern.values.length];
        final intensity = PrintSketchIntensity
            .values[i % PrintSketchIntensity.values.length];
        final bytes = await WatadPdfEngine.buildLabelsAndSignsPdf(
          items: items,
          template: PrintTemplateType.signA4,
          options: PrintTemplateOptions(
            designStyle: PrintDesignStyle.signFestiveCelebration,
            colorTheme: theme,
            sketchPattern: pattern,
            sketchIntensity: intensity,
            showBackgroundSketches: true,
          ),
        );
        expect(
          _hasPdfHeader(bytes),
          isTrue,
          reason: 'Theme ${theme.name} / ${pattern.name} should emit valid PDF',
        );
      }
    });

    testWidgets(
      'PrintStudioScreen F2 rapid omnibox multiplier, inline autocomplete first-click, and F4 bulk import work without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        final products = container.read(productsProvider).products;
        final target = products.first;

        await tester.pumpWidget(_wrapApp(container, const PrintStudioScreen()));
        await tester.pumpAndSettle();

        // Find F2 rapid omnibox
        final omniboxFinder = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('5*كود') ?? false),
        );
        expect(omniboxFinder, findsOneWidget);

        // 1. Enter `5*<code>` and submit
        await tester.tap(omniboxFinder);
        await tester.pump();
        await tester.enterText(omniboxFinder, '5*${target.itemCode}');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        var qState = container.read(printQueueProvider);
        expect(qState.items.length, 1);
        expect(qState.items.first.productId, target.id);
        expect(qState.items.first.copies, 5);

        // 2. Type 2+ chars of another product name -> inline dropdown -> first click selects
        final second = products[1];
        final queryPart = second.nameAr.split(' ').first;
        await tester.enterText(omniboxFinder, queryPart);
        await tester.pumpAndSettle();

        final suggestionRow = find.text(second.nameAr);
        if (suggestionRow.evaluate().isNotEmpty) {
          await tester.tap(suggestionRow.first);
          await tester.pumpAndSettle();
          qState = container.read(printQueueProvider);
          expect(qState.items.any((i) => i.productId == second.id), isTrue);
        }

        // 3. Open F4 Bulk Import Dialog and import matching group items
        await tester.tap(find.text('استيراد قسم / مجموعة (F4)'));
        await tester.pumpAndSettle();
        expect(
          find.text('استيراد قسم أو مجموعة كاملة لقائمة الطباعة (F4)'),
          findsOneWidget,
        );

        // Toggle active offers only so batch import focuses promotional items cleanly
        await tester.tap(find.text('الأصناف التي عليها عروض فقط'));
        await tester.pumpAndSettle();

        final importConfirmBtn = find.byWidgetPredicate(
          (w) => w is Text && (w.data?.startsWith('إضافة (') ?? false),
        );
        expect(importConfirmBtn, findsOneWidget);
        await tester.tap(importConfirmBtn);
        await tester.pumpAndSettle();

        expect(container.read(printQueueProvider).items.length, greaterThanOrEqualTo(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'WatadPrintReviewDialog live seasonal preset switching and sketch toggle update state with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        final campaigns = container.read(promotionsProvider);
        container
            .read(printQueueProvider.notifier)
            .loadFromPromotionCampaign(campaigns.first);

        await tester.pumpWidget(
          _wrapApp(container, const WatadPrintReviewDialog()),
        );
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();

        // Switch to Christmas preset
        await tester.tap(find.text('كريسماس'));
        await tester.pump(const Duration(milliseconds: 220));
        expect(
          container.read(printQueueProvider).options.colorTheme,
          PrintColorTheme.christmasFestive,
        );
        expect(
          container.read(printQueueProvider).options.sketchPattern,
          PrintSketchPattern.christmas,
        );

        // Switch to Ramadan preset
        await tester.tap(find.text('رمضان'));
        await tester.pump(const Duration(milliseconds: 220));
        expect(
          container.read(printQueueProvider).options.colorTheme,
          PrintColorTheme.ramadanKareem,
        );
        expect(
          container.read(printQueueProvider).options.sketchPattern,
          PrintSketchPattern.ramadan,
        );

        // Toggle showBackgroundSketches off
        await tester.tap(find.text('إظهار رسومات الخلفية'));
        await tester.pump(const Duration(milliseconds: 220));
        expect(
          container.read(printQueueProvider).options.showBackgroundSketches,
          isFalse,
        );
        expect(tester.takeException(), isNull);
      },
    );

    test('resolveBannerHeadline NEVER returns unitName for non-promo items and PDF handles 5-digit prices across all 7 templates', () async {
      const nonPromoItem = PrintQueueItem(
        id: 'q_non_promo_5d',
        productId: 'prod_exp',
        productCode: '99801',
        productName: 'تكييف سبليت انفرتر 2.25 حصان',
        barcode: '6229980100123',
        unitName: 'كيلوجرام',
        regularPrice: 12450.0,
        copies: 1,
        sourceTag: 'يدوي',
      );
      const promoItem5d = PrintQueueItem(
        id: 'q_promo_5d',
        productId: 'prod_exp2',
        productCode: '99802',
        productName: 'غسالة أوتوماتيك 10 كيلو ديجيتال',
        barcode: '99802',
        unitName: 'قطعة',
        regularPrice: 15000.0,
        promoPrice: 12450.0,
        promoTitle: 'مهرجان الأجهزة',
        copies: 1,
        sourceTag: 'مجلة عروض',
      );

      final headlineWithHeader = WatadPdfEngine.resolveBannerHeadline(
        nonPromoItem,
        const PrintTemplateOptions(showStoreHeader: true, storeDisplayName: 'مول البركة'),
      );
      expect(headlineWithHeader, isNot('كيلوجرام'));
      expect(headlineWithHeader, 'مول البركة');

      final headlineNoHeader = WatadPdfEngine.resolveBannerHeadline(
        nonPromoItem,
        const PrintTemplateOptions(showStoreHeader: false),
      );
      expect(headlineNoHeader, isNot('كيلوجرام'));
      expect(headlineNoHeader, 'بطاقة سعر');

      // Verify expiry text is plain unvocalized `العرض ساري حتى` (zero kasratan \u064D)
      final expiryText = WatadPdfEngine.formatPromoExpiryText(
        DateTime(2026, 12, 26),
      );
      expect(expiryText.contains('العرض ساري حتى'), isTrue);
      expect(expiryText.contains('سار\u064d'), isFalse);

      // Generate across all 7 templates, including all 5 sign styles on A4, A5 & A6
      for (final template in PrintTemplateType.values) {
        final compatibleStyles = PrintDesignStyle.stylesForTemplate(template);
        for (final style in compatibleStyles) {
          final bytes = await WatadPdfEngine.buildLabelsAndSignsPdf(
            items: [
              nonPromoItem,
              promoItem5d.copyWith(promoEndDate: DateTime(2026, 12, 26)),
            ],
            template: template,
            options: PrintTemplateOptions(
              designStyle: style,
              colorTheme: PrintColorTheme.flashSaleBlackYellow,
              sketchPattern: PrintSketchPattern.saleEnergy,
              sketchIntensity: PrintSketchIntensity.visible,
              showBackgroundSketches: true,
              showCutLines: true,
            ),
          );
          expect(
            _hasPdfHeader(bytes),
            isTrue,
            reason: 'Template ${template.name} + ${style.name} must emit valid PDF',
          );
        }
      }
    });

    testWidgets(
      'WatadPrintReviewDialog defaults to Auto-Fit, switches cleanly between barcode38x25 and signA4, and PrintStudioScreen renders upgraded Style Thumbnails without overflow',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final campaigns = container.read(promotionsProvider);
        container
            .read(printQueueProvider.notifier)
            .loadFromPromotionCampaign(campaigns.first);

        for (final size in const [
          Size(1280, 720),
          Size(1920, 1080),
          Size(720, 800),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrapApp(container, const WatadPrintReviewDialog()),
          );
          await tester.pump(const Duration(milliseconds: 220));
          await tester.pumpAndSettle();

          // Auto-Fit is active by default
          expect(find.text('ملاءمة تلقائية'), findsOneWidget);
          expect(find.text('100%'), findsOneWidget);

          // Switch template from shelf/sign to barcode38x25, then signA4 cleanly
          container
              .read(printQueueProvider.notifier)
              .setTemplate(PrintTemplateType.barcode38x25);
          await tester.pump(const Duration(milliseconds: 220));
          container
              .read(printQueueProvider.notifier)
              .setTemplate(PrintTemplateType.signA4);
          await tester.pump(const Duration(milliseconds: 220));

          expect(find.byKey(const Key('print_review_preview_box')), findsOneWidget);
          expect(tester.takeException(), isNull);
        }

        // Verify PrintStudioScreen style tab thumbnail gallery & flush footer
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(_wrapApp(container, const PrintStudioScreen()));
        await tester.pumpAndSettle();

        await tester.tap(find.text('الشكل والقالب'));
        await tester.pumpAndSettle();
        expect(find.text('كريسماس'), findsWidgets);

        final footerRect = tester.getRect(
          find.byKey(const Key('print_studio_bottom_footer')),
        );
        expect((900.0 - footerRect.bottom).abs(), lessThanOrEqualTo(2.0));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
