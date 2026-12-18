import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../pos/models/pos_models.dart';
import '../../products/models/product_models.dart';
import '../models/print_models.dart';
import 'watad_pdf_sketch_painter.dart';

/// Pure vector RTL Arabic PDF generation engine supporting all 7 size templates,
/// multi-layout design styles, seasonal color themes, subtle vector sketch
/// watermarks, and 80mm POS thermal receipts.
abstract final class WatadPdfEngine {
  static pw.Font? _cairoRegular;
  static pw.Font? _cairoBold;

  /// Loads and caches local bundled Cairo TTF fonts for offline RTL rendering.
  static Future<({pw.Font base, pw.Font bold})> loadArabicFonts() async {
    if (_cairoRegular != null && _cairoBold != null) {
      return (base: _cairoRegular!, bold: _cairoBold!);
    }
    final regData = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
    _cairoRegular = pw.Font.ttf(regData);
    _cairoBold = pw.Font.ttf(boldData);
    return (base: _cairoRegular!, bold: _cairoBold!);
  }

  /// Resolves banner headline deterministically. NEVER uses `item.unitName` as a
  /// headline when `item.hasPromo == false`.
  static String resolveBannerHeadline(
    PrintQueueItem item,
    PrintTemplateOptions options,
  ) {
    if (item.hasPromo) {
      final promoTitle = item.promoTitle?.trim() ?? '';
      if (promoTitle.isNotEmpty) return promoTitle;
      final banner = options.customBannerTitle.trim();
      return banner.isNotEmpty ? banner : 'عرض خاص';
    }
    if (options.showStoreHeader) {
      final store = options.storeDisplayName.trim();
      if (store.isNotEmpty) return store;
    }
    return 'بطاقة سعر';
  }

  /// Calculates total label count and sheet/page count accurately.
  static PrintBatchEstimate calculateEstimatedSheets(
    List<PrintQueueItem> items,
    PrintTemplateType template,
  ) {
    final totalLabels = items.fold<int>(
      0,
      (sum, item) => sum + math.max(1, item.copies),
    );
    if (totalLabels == 0) {
      return const PrintBatchEstimate(totalLabels: 0, estimatedPages: 0);
    }
    final perSheet = math.max(1, template.labelsPerSheet);
    final pages = (totalLabels + perSheet - 1) ~/ perSheet;
    return PrintBatchEstimate(totalLabels: totalLabels, estimatedPages: pages);
  }

  /// Validates whether [rawCode] is a valid 13-digit EAN-13 with valid check digit.
  static bool isValidEan13(String rawCode) {
    final code = rawCode.trim();
    if (code.length != 13 || !RegExp(r'^\d{13}$').hasMatch(code)) {
      return false;
    }
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final d = code.codeUnitAt(i) - 48;
      sum += i.isEven ? d : d * 3;
    }
    final expectedCheck = (10 - (sum % 10)) % 10;
    final actualCheck = code.codeUnitAt(12) - 48;
    return expectedCheck == actualCheck;
  }

  /// Returns `pw.Barcode.ean13()` for valid EAN-13 strings and safely falls
  /// back to `pw.Barcode.code128()` for short/internal/alphanumeric codes.
  static pw.Barcode resolveSafeBarcode(String rawCode) {
    if (isValidEan13(rawCode)) {
      return pw.Barcode.ean13();
    }
    return pw.Barcode.code128();
  }

  static String _safeBarcodeValue(PrintQueueItem item) {
    final primary = item.barcode.trim();
    if (primary.isNotEmpty) return primary;
    final fallback = item.productCode.trim();
    return fallback.isNotEmpty ? fallback : '10001';
  }

  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Clean unvocalized Arabic expiry text for signage footers (`ساري` without kasratan).
  static String formatPromoExpiryText(DateTime expiryDate) =>
      'العرض ساري حتى ${_fmtDate(expiryDate)} أو حتى نفاد الكمية';

  static String _fmtDateTime(DateTime d) =>
      '${_fmtDate(d)}  ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  static List<PrintQueueItem> _expandCopies(List<PrintQueueItem> items) {
    final expanded = <PrintQueueItem>[];
    for (final item in items) {
      final count = math.max(1, item.copies);
      for (var i = 0; i < count; i++) {
        expanded.add(item);
      }
    }
    return expanded;
  }

  /// Reusable quiet-zone barcode renderer:
  /// - Sets `drawText: false` on `pw.BarcodeWidget` so bars never touch digits.
  /// - Wraps bars in white quiet-zone padding.
  /// - Renders code digits cleanly in a separate `pw.FittedBox(scaleDown)` text
  ///   below the bars with explicit vertical separation.
  static pw.Widget _buildSafeBarcodeBlock({
    required String code,
    required double width,
    required double barHeight,
    double fontSize = 6.0,
    double verticalGap = 2.0,
    pw.Font? font,
    PdfColor inkColor = PdfColors.black,
    bool compact = false,
  }) {
    final safeW = math.max(24.0, width);
    final safeBarW = math.max(18.0, safeW - (compact ? 4.0 : 6.0));
    final safeBarH = math.max(8.0, barHeight);
    return pw.Container(
      color: PdfColors.white,
      padding: pw.EdgeInsets.symmetric(
        horizontal: compact ? 2.0 : 3.0,
        vertical: compact ? 0.8 : 1.5,
      ),
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.BarcodeWidget(
            barcode: resolveSafeBarcode(code),
            data: code,
            width: safeBarW,
            height: safeBarH,
            drawText: false,
            color: PdfColors.black,
          ),
          pw.SizedBox(height: verticalGap),
          pw.SizedBox(
            width: safeBarW,
            child: pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              alignment: pw.Alignment.center,
              child: pw.Text(
                code,
                maxLines: 1,
                style: pw.TextStyle(
                  font: font,
                  fontSize: fontSize,
                  color: inkColor,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Zero-clipping price block wrapped in `pw.FittedBox(BoxFit.scaleDown)`
  /// so leading/trailing digits never clip even on 5-digit prices (`12,450.00`).
  static pw.Widget _buildFittedPriceBlock({
    required String text,
    required pw.Font font,
    required double fontSize,
    required PdfColor color,
    double? maxWidth,
    pw.Alignment alignment = pw.Alignment.centerRight,
  }) {
    final fitted = pw.FittedBox(
      fit: pw.BoxFit.scaleDown,
      alignment: alignment,
      child: pw.Text(
        text,
        maxLines: 1,
        style: pw.TextStyle(
          font: font,
          fontSize: fontSize,
          color: color,
        ),
      ),
    );
    if (maxWidth != null) {
      return pw.SizedBox(width: maxWidth, child: fitted);
    }
    return fitted;
  }

  /// Retail-grade oversized integer + superscript decimals + currency unit
  /// wrapped cleanly inside `pw.FittedBox(BoxFit.scaleDown)` for signs.
  static pw.Widget _buildHeroSplitPriceBlock({
    required double price,
    required pw.Font boldFont,
    required double scale,
    required PdfColor priceColor,
    required PdfColor currencyColor,
    required PdfColor accentColor,
  }) {
    final formatted = WatadProduct.formatNumber(price);
    final dotIdx = formatted.lastIndexOf('.');
    final intPart = dotIdx >= 0 ? formatted.substring(0, dotIdx) : formatted;
    final decPart = dotIdx >= 0 ? formatted.substring(dotIdx) : '';

    return pw.FittedBox(
      fit: pw.BoxFit.scaleDown,
      alignment: pw.Alignment.center,
      child: pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            // Currency pill aligned vertically
            pw.Container(
              padding: pw.EdgeInsets.symmetric(
                horizontal: 5 * scale,
                vertical: 2 * scale,
              ),
              decoration: pw.BoxDecoration(
                color: accentColor,
                borderRadius: pw.BorderRadius.circular(3),
              ),
              child: pw.Text(
                'ج.م',
                style: pw.TextStyle(
                  font: boldFont,
                  fontSize: 9.5 * scale,
                  color: PdfColors.white,
                ),
              ),
            ),
            pw.SizedBox(width: 6 * scale),
            // Price digits in natural LTR numeral reading order
            pw.Directionality(
              textDirection: pw.TextDirection.ltr,
              child: pw.Row(
                mainAxisSize: pw.MainAxisSize.min,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    intPart,
                    style: pw.TextStyle(
                      font: boldFont,
                      fontSize: 33 * scale,
                      color: priceColor,
                      lineSpacing: 0,
                    ),
                  ),
                  if (decPart.isNotEmpty)
                    pw.Padding(
                      padding: pw.EdgeInsets.only(top: 3.5 * scale, left: 1.5 * scale),
                      child: pw.Text(
                        decPart,
                        style: pw.TextStyle(
                          font: boldFont,
                          fontSize: 15 * scale,
                          color: priceColor,
                        ),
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

  /// Renders `'السعر قبل العرض: '` cleanly WITHOUT strikethrough and ONLY the
  /// old price figure (`15.00 ج.م`) with `TextDecoration.lineThrough`.
  static pw.Widget _buildOldPriceLine({
    required double regularPrice,
    required pw.Font baseFont,
    required pw.Font boldFont,
    required double fontSize,
    String prefix = 'بدلاً من ',
    PdfColor color = PdfColors.grey700,
  }) {
    final priceStr = '${WatadProduct.formatNumber(regularPrice)} ج.م';
    return pw.FittedBox(
      fit: pw.BoxFit.scaleDown,
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: prefix,
              style: pw.TextStyle(
                font: baseFont,
                fontSize: fontSize,
                color: color,
                decoration: pw.TextDecoration.none,
              ),
            ),
            pw.TextSpan(
              text: priceStr,
              style: pw.TextStyle(
                font: boldFont,
                fontSize: fontSize,
                color: color,
                decoration: pw.TextDecoration.lineThrough,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Generates print-ready RTL Arabic vector PDF bytes for any of the 7 templates
  /// honoring `designStyle`, `colorTheme`, and `sketchPattern`.
  static Future<Uint8List> buildLabelsAndSignsPdf({
    required List<PrintQueueItem> items,
    required PrintTemplateType template,
    required PrintTemplateOptions options,
  }) async {
    final fonts = await loadArabicFonts();
    final theme = pw.ThemeData.withFont(
      base: fonts.base,
      bold: fonts.bold,
    );
    final effectiveStyle = PrintDesignStyle.compatibleForTemplate(
      options.designStyle,
      template,
    );
    final effectiveOptions = options.copyWith(designStyle: effectiveStyle);

    final doc = pw.Document(
      theme: theme,
      title: template.labelAr,
      author: effectiveOptions.storeDisplayName,
    );

    final expanded = _expandCopies(items);
    if (expanded.isEmpty) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (_) => pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Center(
              child: pw.Text(
                'لا توجد أصناف في قائمة الطباعة',
                style: pw.TextStyle(font: fonts.bold, fontSize: 16),
              ),
            ),
          ),
        ),
      );
      return doc.save();
    }

    if (template.isThermalRoll) {
      const marginMm = 1.2;
      final format = PdfPageFormat(
        template.widthMm * PdfPageFormat.mm,
        template.heightMm * PdfPageFormat.mm,
        marginAll: marginMm * PdfPageFormat.mm,
      );
      final innerW = (template.widthMm - marginMm * 2) * PdfPageFormat.mm;
      final innerH = (template.heightMm - marginMm * 2) * PdfPageFormat.mm;
      for (final item in expanded) {
        doc.addPage(
          pw.Page(
            pageFormat: format,
            build: (_) => pw.Directionality(
              textDirection: pw.TextDirection.rtl,
              child: pw.SizedBox(
                width: innerW,
                height: innerH,
                child: _buildBarcodeSticker(
                  item: item,
                  template: template,
                  options: effectiveOptions,
                  fonts: fonts,
                  width: innerW,
                  height: innerH,
                ),
              ),
            ),
          ),
        );
      }
      return doc.save();
    }

    // A4 Sheet templates (Shelf 21, Shelf 24, A6 4-up, A5 2-up, A4 1-up)
    const double marginH = 8 * PdfPageFormat.mm;
    const double marginV = 8.5 * PdfPageFormat.mm;
    const double gapH = 3 * PdfPageFormat.mm;
    const double gapV = 3 * PdfPageFormat.mm;
    final perPage = template.labelsPerSheet;

    final usableW = PdfPageFormat.a4.width - (marginH * 2);
    final usableH = PdfPageFormat.a4.height - (marginV * 2);
    final cellW = (usableW - gapH * (template.columns - 1)) / template.columns;
    final cellH = (usableH - gapV * (template.rows - 1)) / template.rows;

    for (var offset = 0; offset < expanded.length; offset += perPage) {
      final slice = expanded.sublist(
        offset,
        math.min(offset + perPage, expanded.length),
      );
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(
            horizontal: marginH,
            vertical: marginV,
          ),
          build: (_) => pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.SizedBox(
              width: usableW,
              height: usableH,
              child: pw.Stack(
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      for (var r = 0; r < template.rows; r++) ...[
                        if (r > 0) pw.SizedBox(height: gapV),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            for (var c = 0; c < template.columns; c++)
                              _buildA4Cell(
                                slice: slice,
                                slotIndex: r * template.columns + c,
                                width: cellW,
                                height: cellH,
                                template: template,
                                options: effectiveOptions,
                                fonts: fonts,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  if (effectiveOptions.showCutLines &&
                      (template.columns > 1 || template.rows > 1))
                    pw.Positioned.fill(
                      child: _buildSheetCutGuides(
                        usableW: usableW,
                        usableH: usableH,
                        cellW: cellW,
                        cellH: cellH,
                        gapH: gapH,
                        gapV: gapV,
                        columns: template.columns,
                        rows: template.rows,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return doc.save();
  }

  /// Draws crisp dashed guillotine cut lines (`#94A3B8`) along the exact grid
  /// gutters plus subtle corner crop ticks when `options.showCutLines == true`.
  static pw.Widget _buildSheetCutGuides({
    required double usableW,
    required double usableH,
    required double cellW,
    required double cellH,
    required double gapH,
    required double gapV,
    required int columns,
    required int rows,
  }) {
    return pw.CustomPaint(
      size: PdfPoint(usableW, usableH),
      painter: (canvas, size) {
        canvas
          ..saveContext()
          ..setStrokeColor(PdfColor.fromInt(0xFF94A3B8))
          ..setLineWidth(0.7)
          ..setLineDashPattern([3, 3]);

        // Vertical gutter cut lines
        for (var c = 1; c < columns; c++) {
          final x = c * cellW + (c - 0.5) * gapH;
          canvas
            ..moveTo(x, 0)
            ..lineTo(x, usableH)
            ..strokePath();
        }
        // Horizontal gutter cut lines
        for (var r = 1; r < rows; r++) {
          final y = r * cellH + (r - 0.5) * gapV;
          canvas
            ..moveTo(0, y)
            ..lineTo(usableW, y)
            ..strokePath();
        }

        // Solid outer sheet crop corner ticks
        const tick = 5.0;
        canvas.setLineDashPattern([]);
        for (final pt in [
          (0.0, 0.0, 1.0, 1.0),
          (usableW, 0.0, -1.0, 1.0),
          (0.0, usableH, 1.0, -1.0),
          (usableW, usableH, -1.0, -1.0),
        ]) {
          canvas
            ..moveTo(pt.$1, pt.$2)
            ..lineTo(pt.$1 + pt.$3 * tick, pt.$2)
            ..moveTo(pt.$1, pt.$2)
            ..lineTo(pt.$1, pt.$2 + pt.$4 * tick)
            ..strokePath();
        }
        canvas.restoreContext();
      },
    );
  }

  static pw.Widget _buildA4Cell({
    required List<PrintQueueItem> slice,
    required int slotIndex,
    required double width,
    required double height,
    required PrintTemplateType template,
    required PrintTemplateOptions options,
    required ({pw.Font base, pw.Font bold}) fonts,
  }) {
    if (slotIndex >= slice.length) {
      return pw.SizedBox(width: width, height: height);
    }
    final item = slice[slotIndex];

    final content = switch (template.sizeGroup) {
      PrintTemplateSizeGroup.shelfTicket => _buildShelfTicket(
          item: item,
          template: template,
          options: options,
          fonts: fonts,
          width: width,
          height: height,
        ),
      PrintTemplateSizeGroup.sign => _buildSignTalker(
          item: item,
          template: template,
          options: options,
          fonts: fonts,
          width: width,
          height: height,
        ),
      PrintTemplateSizeGroup.barcode => pw.SizedBox(),
    };

    return pw.Container(
      width: width,
      height: height,
      decoration: options.showCutLines
          ? pw.BoxDecoration(
              border: pw.Border.all(
                color: PdfColor.fromInt(0xFF94A3B8),
                width: 0.45,
                style: pw.BorderStyle.dashed,
              ),
            )
          : null,
      child: content,
    );
  }

  // ── Barcode Stickers (Millimeter-accurate 38x25 & 50x25 — zero price clip) ──
  static pw.Widget _buildBarcodeSticker({
    required PrintQueueItem item,
    required PrintTemplateType template,
    required PrintTemplateOptions options,
    required ({pw.Font base, pw.Font bold}) fonts,
    required double width,
    required double height,
  }) {
    final pal = options.colorTheme;
    final primary = PdfColor.fromInt(pal.primaryInt);
    final accent = PdfColor.fromInt(pal.accentInt);
    final onPrimary = PdfColor.fromInt(pal.inkOnPrimaryInt);
    final tintBg = PdfColor.fromInt(pal.tintSurfaceInt);
    final isWide = template == PrintTemplateType.barcode50x25;
    final code = _safeBarcodeValue(item);
    final headline = resolveBannerHeadline(item, options);

    pw.Widget priceFooter({bool pillBox = false}) {
      final priceFormatted = '${WatadProduct.formatNumber(item.effectivePrice)} ج.م';
      return pw.Container(
        height: isWide ? 14.5 : 13.0,
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Expanded(
              child: pw.Text(
                item.unitName,
                maxLines: 1,
                overflow: pw.TextOverflow.clip,
                style: pw.TextStyle(
                  font: fonts.base,
                  fontSize: isWide ? 5.2 : 4.8,
                  color: PdfColors.grey700,
                ),
              ),
            ),
            pw.SizedBox(width: 3),
            if (item.hasPromo && options.showOldPriceStrikethrough) ...[
              pw.Text(
                WatadProduct.formatNumber(item.regularPrice),
                maxLines: 1,
                style: pw.TextStyle(
                  font: fonts.base,
                  fontSize: isWide ? 5.2 : 4.8,
                  color: PdfColors.grey600,
                  decoration: pw.TextDecoration.lineThrough,
                ),
              ),
              pw.SizedBox(width: 2.5),
            ],
            if (pillBox)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 1,
                ),
                decoration: pw.BoxDecoration(
                  color: primary,
                  borderRadius: pw.BorderRadius.circular(2),
                ),
                child: _buildFittedPriceBlock(
                  text: priceFormatted,
                  font: fonts.bold,
                  fontSize: isWide ? 8.2 : 7.4,
                  color: onPrimary,
                  maxWidth: width * 0.48,
                  alignment: pw.Alignment.center,
                ),
              )
            else
              _buildFittedPriceBlock(
                text: priceFormatted,
                font: fonts.bold,
                fontSize: isWide ? 8.6 : 7.8,
                color: primary,
                maxWidth: width * 0.50,
                alignment: pw.Alignment.centerLeft,
              ),
          ],
        ),
      );
    }

    pw.Widget stickerBarcode(double barH) => options.showBarcode
        ? pw.Center(
            child: _buildSafeBarcodeBlock(
              code: code,
              width: width - 8,
              barHeight: barH,
              fontSize: isWide ? 4.8 : 4.4,
              verticalGap: 1.4,
              font: fonts.base,
              compact: true,
            ),
          )
        : pw.SizedBox();

    final barH = isWide ? 16.0 : 12.5;
    late final pw.Widget body;
    PdfColor paperBg = PdfColors.white;

    switch (options.designStyle) {
      case PrintDesignStyle.barcodeHeaderBand:
        body = pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              color: primary,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      headline,
                      maxLines: 1,
                      overflow: pw.TextOverflow.clip,
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: isWide ? 5.4 : 4.8,
                        color: onPrimary,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 2),
                  pw.Text(
                    item.productCode,
                    maxLines: 1,
                    style: pw.TextStyle(
                      font: fonts.base,
                      fontSize: isWide ? 5.0 : 4.4,
                      color: onPrimary,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 1.5),
            pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                item.productName,
                maxLines: 1,
                style: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: isWide ? 7.0 : 6.0,
                ),
              ),
            ),
            pw.Expanded(child: stickerBarcode(barH)),
            priceFooter(pillBox: true),
          ],
        );

      case PrintDesignStyle.barcodeFramedPill:
        body = pw.Container(
          padding: const pw.EdgeInsets.all(2),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: primary, width: 0.9),
            borderRadius: pw.BorderRadius.circular(3),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      item.productName,
                      maxLines: 1,
                      overflow: pw.TextOverflow.clip,
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: isWide ? 6.8 : 5.8,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 2),
                  pw.Text(
                    item.productCode,
                    maxLines: 1,
                    style: pw.TextStyle(
                      font: fonts.base,
                      fontSize: isWide ? 4.8 : 4.3,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
              pw.Expanded(child: stickerBarcode(barH)),
              priceFooter(pillBox: true),
            ],
          ),
        );

      case PrintDesignStyle.barcodePromoRibbon:
        paperBg = item.hasPromo ? tintBg : PdfColors.white;
        body = pw.Container(
          padding: const pw.EdgeInsets.all(2),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: accent, width: 0.8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      item.productName,
                      maxLines: 1,
                      overflow: pw.TextOverflow.clip,
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: isWide ? 6.8 : 5.8,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 2),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 2.5,
                      vertical: 0.5,
                    ),
                    color: accent,
                    child: pw.Text(
                      item.hasPromo ? 'عرض' : headline,
                      maxLines: 1,
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: isWide ? 4.8 : 4.4,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                ],
              ),
              pw.Expanded(child: stickerBarcode(barH)),
              priceFooter(pillBox: false),
            ],
          ),
        );

      case PrintDesignStyle.barcodeClassic:
      default:
        body = pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (options.showStoreHeader)
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      options.storeDisplayName,
                      maxLines: 1,
                      overflow: pw.TextOverflow.clip,
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: isWide ? 5.6 : 4.8,
                        color: PdfColors.grey800,
                      ),
                    ),
                  ),
                  pw.Text(
                    item.productCode,
                    maxLines: 1,
                    style: pw.TextStyle(
                      font: fonts.base,
                      fontSize: isWide ? 5.2 : 4.6,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
            pw.Text(
              item.productName,
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
              style: pw.TextStyle(
                font: fonts.bold,
                fontSize: isWide ? 7.0 : 6.0,
              ),
            ),
            pw.Expanded(child: stickerBarcode(barH)),
            priceFooter(pillBox: false),
          ],
        );
    }

    // Subtle corner sketch flourishes on 50x25; keep 38x25 crisp & unobstructed
    if (isWide && options.showBackgroundSketches) {
      return WatadPdfSketchPainter.decorateWithSketch(
        width: width,
        height: height,
        options: options,
        paperColor: paperBg,
        scale: 0.45,
        compactTile: true,
        foreground: body,
      );
    }
    return pw.Container(color: paperBg, child: body);
  }

  // ── Shelf Tickets (5 Distinct A4 Grid Styles — Strict Non-Overlapping Zones)
  static pw.Widget _buildShelfTicket({
    required PrintQueueItem item,
    required PrintTemplateType template,
    required PrintTemplateOptions options,
    required ({pw.Font base, pw.Font bold}) fonts,
    required double width,
    required double height,
  }) {
    final compact = template == PrintTemplateType.shelfTicketA4Grid24;
    final code = _safeBarcodeValue(item);
    final isPromo = item.hasPromo;
    final pal = options.colorTheme;
    final primary = PdfColor.fromInt(pal.primaryInt);
    final secondary = PdfColor.fromInt(pal.secondaryInt);
    final accent = PdfColor.fromInt(pal.accentInt);
    final tintBg = PdfColor.fromInt(pal.tintSurfaceInt);
    final onPrimary = PdfColor.fromInt(pal.inkOnPrimaryInt);

    final bannerText = resolveBannerHeadline(item, options);

    pw.Widget ticketBarcode({double? maxW}) => options.showBarcode
        ? _buildSafeBarcodeBlock(
            code: code,
            width: maxW ?? (width - 14),
            barHeight: (compact ? 4.4 : 5.4) * PdfPageFormat.mm,
            fontSize: 5.0,
            verticalGap: 1.5,
            font: fonts.base,
            compact: true,
          )
        : pw.SizedBox();

    pw.Widget priceCluster({
      PdfColor? priceColor,
      double? fontSize,
      required double maxW,
    }) =>
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            if (isPromo && options.showOldPriceStrikethrough)
              pw.SizedBox(
                width: maxW,
                child: pw.Align(
                  alignment: pw.Alignment.centerLeft,
                  child: _buildOldPriceLine(
                    regularPrice: item.regularPrice,
                    baseFont: fonts.base,
                    boldFont: fonts.bold,
                    fontSize: compact ? 5.6 : 6.2,
                    prefix: 'بدلاً من ',
                  ),
                ),
              ),
            _buildFittedPriceBlock(
              text: '${WatadProduct.formatNumber(item.effectivePrice)} ج.م',
              font: fonts.bold,
              fontSize: fontSize ?? (compact ? 11.4 : 12.6),
              color: priceColor ??
                  (isPromo ? primary : PdfColor.fromInt(0xFF0F172A)),
              maxWidth: maxW,
              alignment: pw.Alignment.centerLeft,
            ),
          ],
        );

    pw.Widget metaColumn({PdfColor? expiryColor}) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Text(
              'الوحدة: ${item.unitName} • ${item.productCode}',
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
              style: pw.TextStyle(
                font: fonts.base,
                fontSize: compact ? 5.2 : 5.6,
                color: PdfColors.grey700,
              ),
            ),
            if (isPromo && options.showExpiryDate && item.promoEndDate != null)
              pw.Text(
                'حتى ${_fmtDate(item.promoEndDate!)}',
                maxLines: 1,
                style: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: compact ? 5.1 : 5.5,
                  color: expiryColor ?? primary,
                ),
              ),
          ],
        );

    pw.Widget ticketHeaderStrip({
      required PdfColor bg,
      required PdfColor fg,
    }) =>
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          color: bg,
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Text(
                  bannerText,
                  maxLines: 1,
                  overflow: pw.TextOverflow.clip,
                  style: pw.TextStyle(
                    font: fonts.bold,
                    fontSize: compact ? 6.0 : 6.6,
                    color: fg,
                  ),
                ),
              ),
              if (isPromo && options.showSavingsBadge) ...[
                pw.SizedBox(width: 3),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 3.5,
                    vertical: 0.6,
                  ),
                  color: accent,
                  child: pw.Text(
                    'وفر ${item.savingsPercent.toStringAsFixed(0)}%',
                    maxLines: 1,
                    style: pw.TextStyle(
                      font: fonts.bold,
                      fontSize: compact ? 5.4 : 5.8,
                      color: PdfColors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );

    late final pw.Widget content;
    final PdfColor paperBg = PdfColors.white;

    switch (options.designStyle) {
      case PrintDesignStyle.ticketSplitDual:
        // Widen price zone to 44% with FittedBox so leading digits never clip
        final pricePaneW = width * 0.44;
        final infoPaneW = width - pricePaneW - 10;
        content = pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            ticketHeaderStrip(bg: secondary, fg: onPrimary),
            pw.Expanded(
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Expanded(
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.fromLTRB(4, 3, 4, 3),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            item.productName,
                            maxLines: 2,
                            overflow: pw.TextOverflow.clip,
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: compact ? 6.8 : 7.4,
                            ),
                          ),
                          metaColumn(),
                          ticketBarcode(maxW: infoPaneW),
                        ],
                      ),
                    ),
                  ),
                  pw.Container(
                    width: pricePaneW,
                    decoration: pw.BoxDecoration(
                      border: pw.Border(
                        right: pw.BorderSide(color: primary, width: 1.0),
                      ),
                    ),
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 3,
                    ),
                    child: pw.Center(
                      child: priceCluster(
                        priceColor: primary,
                        fontSize: compact ? 11.4 : 12.6,
                        maxW: pricePaneW - 8,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case PrintDesignStyle.ticketStarburstDeal:
        content = pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (options.showStoreHeader || isPromo)
                          pw.Text(
                            bannerText,
                            maxLines: 1,
                            overflow: pw.TextOverflow.clip,
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: 5.8,
                              color: primary,
                            ),
                          ),
                        pw.Text(
                          item.productName,
                          maxLines: 2,
                          overflow: pw.TextOverflow.clip,
                          style: pw.TextStyle(
                            font: fonts.bold,
                            fontSize: compact ? 7.0 : 7.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isPromo && options.showSavingsBadge) ...[
                    pw.SizedBox(width: 4),
                    WatadPdfSketchPainter.starburstBadge(
                      diameter: compact ? 22 : 25,
                      fillColor: accent,
                      borderColor: primary,
                      child: pw.FittedBox(
                        fit: pw.BoxFit.scaleDown,
                        child: pw.Text(
                          '-${item.savingsPercent.toStringAsFixed(0)}%',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            font: fonts.bold,
                            fontSize: 5.8,
                            color: PdfColors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Expanded(child: metaColumn()),
                  pw.SizedBox(width: 4),
                  priceCluster(priceColor: primary, maxW: width * 0.44),
                ],
              ),
              pw.Center(child: ticketBarcode()),
            ],
          ),
        );

      case PrintDesignStyle.ticketMinimalClean:
        content = pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(width: 3.5, color: primary),
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 3.5,
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            item.productName,
                            maxLines: 2,
                            overflow: pw.TextOverflow.clip,
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: compact ? 7.2 : 8.0,
                            ),
                          ),
                        ),
                        if (options.showStoreHeader) ...[
                          pw.SizedBox(width: 4),
                          pw.Text(
                            options.storeDisplayName,
                            maxLines: 1,
                            style: pw.TextStyle(
                              font: fonts.base,
                              fontSize: 5.4,
                              color: PdfColors.grey600,
                            ),
                          ),
                        ],
                      ],
                    ),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Expanded(child: metaColumn()),
                        pw.SizedBox(width: 4),
                        priceCluster(priceColor: primary, maxW: width * 0.44),
                      ],
                    ),
                    pw.Center(child: ticketBarcode(maxW: width - 22)),
                  ],
                ),
              ),
            ),
          ],
        );

      case PrintDesignStyle.ticketFestiveFrame:
        content = pw.Container(
          margin: const pw.EdgeInsets.all(2),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: primary, width: 1.1),
            borderRadius: pw.BorderRadius.circular(3),
          ),
          child: pw.Container(
            margin: const pw.EdgeInsets.all(1.5),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: accent, width: 0.5),
              borderRadius: pw.BorderRadius.circular(2),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                ticketHeaderStrip(bg: primary, fg: onPrimary),
                pw.Expanded(
                  child: pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2.5,
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          item.productName,
                          maxLines: 2,
                          overflow: pw.TextOverflow.clip,
                          style: pw.TextStyle(
                            font: fonts.bold,
                            fontSize: compact ? 6.9 : 7.6,
                          ),
                        ),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Expanded(child: metaColumn()),
                            pw.SizedBox(width: 4),
                            priceCluster(
                              priceColor: primary,
                              maxW: width * 0.42,
                            ),
                          ],
                        ),
                        pw.Center(child: ticketBarcode(maxW: width - 22)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

      case PrintDesignStyle.ticketHypermarketClassic:
      default:
        content = pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            ticketHeaderStrip(
              bg: isPromo ? primary : PdfColor.fromInt(0xFFE2E8F0),
              fg: isPromo ? onPrimary : PdfColor.fromInt(0xFF0F172A),
            ),
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 3,
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      item.productName,
                      maxLines: 2,
                      overflow: pw.TextOverflow.clip,
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: compact ? 7.2 : 8.0,
                      ),
                    ),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Expanded(child: metaColumn()),
                        pw.SizedBox(width: 4),
                        priceCluster(priceColor: primary, maxW: width * 0.44),
                      ],
                    ),
                    pw.Center(child: ticketBarcode()),
                  ],
                ),
              ),
            ),
          ],
        );
    }

    return WatadPdfSketchPainter.decorateWithSketch(
      width: width,
      height: height,
      options: options,
      paperColor: isPromo && options.designStyle == PrintDesignStyle.ticketSplitDual
          ? tintBg
          : paperBg,
      scale: compact ? 0.65 : 0.78,
      compactTile: true,
      foreground: content,
    );
  }

  // ── Large Talker Signs (5 Hypermarket Poster Styles: A6 / A5 / A4) ──────────
  static pw.Widget _buildSignTalker({
    required PrintQueueItem item,
    required PrintTemplateType template,
    required PrintTemplateOptions options,
    required ({pw.Font base, pw.Font bold}) fonts,
    required double width,
    required double height,
  }) {
    final scale = switch (template) {
      PrintTemplateType.signA4 => 1.85,
      PrintTemplateType.signA5 => 1.35,
      _ => 1.0,
    };
    final code = _safeBarcodeValue(item);
    final isPromo = item.hasPromo;
    final pal = options.colorTheme;
    final primary = PdfColor.fromInt(pal.primaryInt);
    final secondary = PdfColor.fromInt(pal.secondaryInt);
    final accent = PdfColor.fromInt(pal.accentInt);
    final tintBg = PdfColor.fromInt(pal.tintSurfaceInt);
    final onPrimary = PdfColor.fromInt(pal.inkOnPrimaryInt);

    final bannerHeadline = resolveBannerHeadline(item, options);

    pw.Widget barcodeFooter({double? maxW}) => pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            if (isPromo && options.showExpiryDate && item.promoEndDate != null)
              pw.Container(
                margin: pw.EdgeInsets.only(bottom: 3.5 * scale),
                padding: pw.EdgeInsets.symmetric(
                  horizontal: 8 * scale,
                  vertical: 2 * scale,
                ),
                decoration: pw.BoxDecoration(
                  color: tintBg,
                  borderRadius: pw.BorderRadius.circular(3),
                  border: pw.Border.all(color: primary, width: 0.5),
                ),
                child: pw.Text(
                  formatPromoExpiryText(item.promoEndDate!),
                  maxLines: 1,
                  style: pw.TextStyle(
                    font: fonts.base,
                    fontSize: 7.0 * scale,
                    wordSpacing: 2.0 * scale,
                    color: primary,
                  ),
                ),
              ),
            if (options.showBarcode)
              pw.Center(
                child: _buildSafeBarcodeBlock(
                  code: code,
                  width: math.min(maxW ?? (width - 24), 56 * scale * PdfPageFormat.mm),
                  barHeight: 9.0 * scale * PdfPageFormat.mm,
                  fontSize: 7.0 * scale,
                  verticalGap: 2.5,
                  font: fonts.base,
                ),
              ),
          ],
        );

    pw.Widget priceCard({
      bool darkBorder = true,
      bool includeCornerStarburst = false,
      double widthFactor = 0.84,
    }) {
      pw.Widget buildCardContent() => pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (isPromo && options.showOldPriceStrikethrough) ...[
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: [
                    _buildOldPriceLine(
                      regularPrice: item.regularPrice,
                      baseFont: fonts.base,
                      boldFont: fonts.bold,
                      fontSize: 9.8 * scale,
                      prefix: 'السعر قبل العرض: ',
                    ),
                  ],
                ),
                pw.SizedBox(height: 5 * scale),
              ],
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  _buildHeroSplitPriceBlock(
                    price: item.effectivePrice,
                    boldFont: fonts.bold,
                    scale: scale,
                    priceColor: primary,
                    currencyColor: PdfColors.grey800,
                    accentColor: accent,
                  ),
                ],
              ),
              if (isPromo && options.showSavingsBadge) ...[
                pw.SizedBox(height: 6 * scale),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: [
                    pw.Container(
                      padding: pw.EdgeInsets.symmetric(
                        horizontal: 10 * scale,
                        vertical: 2.8 * scale,
                      ),
                      decoration: pw.BoxDecoration(
                        color: accent,
                        borderRadius: pw.BorderRadius.circular(3),
                      ),
                      child: pw.Text(
                        'وفر ${WatadProduct.formatNumber(item.savingsAmount)} ج.م (${item.savingsPercent.toStringAsFixed(0)}%)',
                        maxLines: 1,
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: 8.8 * scale,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );

      return pw.LayoutBuilder(
        builder: (ctx, constraints) {
          final double availW = constraints?.maxWidth ?? (width - 24 * scale);
          final double cardWidth = availW * widthFactor;
          final double sideMargin = (availW - cardWidth) / 2.0;

          if (!includeCornerStarburst || !isPromo || !options.showSavingsBadge) {
            return pw.Padding(
              padding: pw.EdgeInsets.only(left: sideMargin, right: sideMargin),
              child: pw.Container(
                width: cardWidth,
                alignment: pw.Alignment.center,
                padding: pw.EdgeInsets.symmetric(
                  horizontal: 12 * scale,
                  vertical: 11 * scale,
                ),
                decoration: pw.BoxDecoration(
                  color: isPromo ? tintBg : PdfColor.fromInt(0xFFF8FAFC),
                  border: pw.Border.all(
                    color: darkBorder ? primary : accent,
                    width: 1.6,
                  ),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: buildCardContent(),
              ),
            );
          }

          // Deterministic LayoutBuilder Stack centering: explicit availW bounds,
          // identical left == right == sideMargin around cardWidth, and badgeLeft
          // anchored cleanly over the outer top-left corner with generous inner clearance.
          final double starburstSize = 40 * scale;
          final double badgeTopOffset = starburstSize * 0.36;
          final double badgeLeft = (sideMargin - starburstSize * 0.30).clamp(
            0.0,
            math.max(0.0, availW - starburstSize),
          );
          final double innerTopPad = starburstSize * 0.30 + (10 * scale);

          return pw.SizedBox(
            width: availW,
            child: pw.Stack(
              overflow: pw.Overflow.visible,
              children: [
                pw.Padding(
                  padding: pw.EdgeInsets.only(
                    left: sideMargin,
                    right: sideMargin,
                    top: badgeTopOffset,
                  ),
                  child: pw.Container(
                    width: cardWidth,
                    alignment: pw.Alignment.center,
                    padding: pw.EdgeInsets.fromLTRB(
                      14 * scale,
                      innerTopPad,
                      14 * scale,
                      11 * scale,
                    ),
                    decoration: pw.BoxDecoration(
                      color: isPromo ? tintBg : PdfColor.fromInt(0xFFF8FAFC),
                      border: pw.Border.all(
                        color: darkBorder ? primary : accent,
                        width: 1.6,
                      ),
                      borderRadius: pw.BorderRadius.circular(5),
                    ),
                    child: buildCardContent(),
                  ),
                ),
                pw.Positioned(
                  top: 0,
                  left: badgeLeft,
                  child: WatadPdfSketchPainter.starburstBadge(
                    diameter: starburstSize,
                    fillColor: accent,
                    borderColor: secondary,
                    child: pw.FittedBox(
                      fit: pw.BoxFit.scaleDown,
                      child: pw.Column(
                        mainAxisSize: pw.MainAxisSize.min,
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text(
                            'وفر',
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: 6.8 * scale,
                              color: PdfColors.white,
                            ),
                          ),
                          pw.Text(
                            '${item.savingsPercent.toStringAsFixed(0)}%',
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(
                              font: fonts.bold,
                              fontSize: 10.2 * scale,
                              color: PdfColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    pw.Widget productTitleBlock({double? maxW}) => pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              child: pw.ConstrainedBox(
                constraints: pw.BoxConstraints(maxWidth: maxW ?? (width - 24)),
                child: pw.Text(
                  item.productName,
                  textAlign: pw.TextAlign.center,
                  maxLines: 2,
                  style: pw.TextStyle(
                    font: fonts.bold,
                    fontSize: 14.5 * scale,
                    color: PdfColor.fromInt(0xFF0F172A),
                  ),
                ),
              ),
            ),
            pw.SizedBox(height: 3 * scale),
            pw.Text(
              'الوحدة: ${item.unitName}  •  كود ${item.productCode}',
              maxLines: 1,
              style: pw.TextStyle(
                font: fonts.base,
                fontSize: 8.2 * scale,
                color: PdfColors.grey700,
              ),
            ),
          ],
        );

    late final pw.Widget body;
    switch (options.designStyle) {
      case PrintDesignStyle.signStarburstPoster:
        final innerWidth = width - (26 * scale) - 4.4;
        body = pw.Container(
          padding: pw.EdgeInsets.all(7 * scale),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: primary, width: 2.2),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                padding: pw.EdgeInsets.symmetric(
                  horizontal: 9 * scale,
                  vertical: 6 * scale,
                ),
                color: primary,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        bannerHeadline,
                        maxLines: 1,
                        overflow: pw.TextOverflow.clip,
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: 12 * scale,
                          color: onPrimary,
                        ),
                      ),
                    ),
                    if (options.showStoreHeader)
                      pw.Text(
                        options.storeDisplayName,
                        style: pw.TextStyle(
                          font: fonts.base,
                          fontSize: 8.5 * scale,
                          color: onPrimary,
                        ),
                      ),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Padding(
                  padding: pw.EdgeInsets.symmetric(
                    horizontal: 6 * scale,
                    vertical: 6 * scale,
                  ),
                  child: pw.Column(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      productTitleBlock(maxW: innerWidth),
                      priceCard(
                        darkBorder: true,
                        includeCornerStarburst: true,
                        widthFactor: 0.84,
                      ),
                      barcodeFooter(maxW: innerWidth),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

      case PrintDesignStyle.signRibbonLuxury:
        final ribbonInnerW = width - (29 * scale) - 5.0;
        body = pw.Container(
          margin: pw.EdgeInsets.all(4 * scale),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: primary, width: 1.6),
          ),
          child: pw.Container(
            margin: pw.EdgeInsets.all(2.5 * scale),
            padding: pw.EdgeInsets.all(8 * scale),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: accent, width: 0.9),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Center(
                  child: pw.Container(
                    padding: pw.EdgeInsets.symmetric(
                      horizontal: 14 * scale,
                      vertical: 5 * scale,
                    ),
                    decoration: pw.BoxDecoration(
                      color: primary,
                      border: pw.Border.all(color: accent, width: 1.1),
                      borderRadius: pw.BorderRadius.circular(2),
                    ),
                    child: pw.Text(
                      options.showStoreHeader && isPromo
                          ? '${options.storeDisplayName}  •  $bannerHeadline'
                          : bannerHeadline,
                      maxLines: 1,
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: 10.5 * scale,
                        color: onPrimary,
                      ),
                    ),
                  ),
                ),
                productTitleBlock(maxW: ribbonInnerW),
                priceCard(
                  darkBorder: true,
                  widthFactor: 0.84,
                ),
                barcodeFooter(maxW: ribbonInnerW),
              ],
            ),
          ),
        );

      case PrintDesignStyle.signModernSplit:
        final sideW = width * 0.34;
        final splitInnerW = width - sideW - (18 * scale);
        body = pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              width: sideW,
              color: primary,
              padding: pw.EdgeInsets.all(8 * scale),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (options.showStoreHeader)
                        pw.Text(
                          options.storeDisplayName,
                          maxLines: 1,
                          style: pw.TextStyle(
                            font: fonts.bold,
                            fontSize: 9 * scale,
                            color: onPrimary,
                          ),
                        ),
                      pw.SizedBox(height: 6 * scale),
                      pw.Text(
                        bannerHeadline,
                        maxLines: 2,
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: 12 * scale,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  if (isPromo && options.showSavingsBadge)
                    pw.Container(
                      padding: pw.EdgeInsets.symmetric(
                        horizontal: 7 * scale,
                        vertical: 3.5 * scale,
                      ),
                      color: accent,
                      child: pw.Text(
                        'خصم ${item.savingsPercent.toStringAsFixed(0)}%',
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: 9.8 * scale,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                  pw.Text(
                    'الوحدة: ${item.unitName}\nكود ${item.productCode}',
                    style: pw.TextStyle(
                      font: fonts.base,
                      fontSize: 7.4 * scale,
                      color: onPrimary,
                    ),
                  ),
                ],
              ),
            ),
            pw.Expanded(
              child: pw.Padding(
                padding: pw.EdgeInsets.all(9 * scale),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    productTitleBlock(maxW: splitInnerW),
                    priceCard(
                      darkBorder: true,
                      widthFactor: 0.88,
                    ),
                    barcodeFooter(maxW: splitInnerW),
                  ],
                ),
              ),
            ),
          ],
        );

      case PrintDesignStyle.signFestiveCelebration:
        final festiveInnerW = width - (29 * scale) - 5.0;
        body = pw.Container(
          margin: pw.EdgeInsets.all(3.5 * scale),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: secondary, width: 1.8),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Container(
            margin: pw.EdgeInsets.all(2 * scale),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: accent, width: 0.7),
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Container(
                  padding: pw.EdgeInsets.symmetric(
                    horizontal: 10 * scale,
                    vertical: 6 * scale,
                  ),
                  color: primary,
                  child: pw.Column(
                    children: [
                      if (options.showStoreHeader)
                        pw.Text(
                          options.storeDisplayName,
                          style: pw.TextStyle(
                            font: fonts.bold,
                            fontSize: 8.5 * scale,
                            color: accent,
                          ),
                        ),
                      pw.Text(
                        bannerHeadline,
                        textAlign: pw.TextAlign.center,
                        maxLines: 1,
                        style: pw.TextStyle(
                          font: fonts.bold,
                          fontSize: 13 * scale,
                          color: onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Padding(
                    padding: pw.EdgeInsets.all(9 * scale),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        productTitleBlock(maxW: festiveInnerW),
                        priceCard(
                          darkBorder: false,
                          widthFactor: 0.84,
                        ),
                        barcodeFooter(maxW: festiveInnerW),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

      case PrintDesignStyle.signMegaBanner:
      default:
        final megaInnerW = width - (20 * scale);
        body = pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              padding: pw.EdgeInsets.symmetric(
                horizontal: 10 * scale,
                vertical: 6.5 * scale,
              ),
              color: primary,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      bannerHeadline,
                      maxLines: 1,
                      overflow: pw.TextOverflow.clip,
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: 12.5 * scale,
                        color: onPrimary,
                      ),
                    ),
                  ),
                  if (options.showStoreHeader)
                    pw.Text(
                      options.storeDisplayName,
                      style: pw.TextStyle(
                        font: fonts.bold,
                        fontSize: 9.5 * scale,
                        color: onPrimary,
                      ),
                    ),
                ],
              ),
            ),
            pw.Expanded(
              child: pw.Padding(
                padding: pw.EdgeInsets.all(10 * scale),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    productTitleBlock(maxW: megaInnerW),
                    priceCard(
                      darkBorder: true,
                      widthFactor: 0.84,
                    ),
                    barcodeFooter(maxW: megaInnerW),
                  ],
                ),
              ),
            ),
          ],
        );
    }

    return WatadPdfSketchPainter.decorateWithSketch(
      width: width,
      height: height,
      options: options,
      paperColor: PdfColors.white,
      scale: scale,
      compactTile: false,
      foreground: body,
    );
  }

  /// Generates a real 80mm roll Arabic RTL thermal receipt PDF for POS checkouts.
  static Future<Uint8List> buildPosThermalReceiptPdf({
    required PosTransaction tx,
    String? shiftCode,
    String storeName = 'مول البركة — قويسنا',
  }) async {
    final fonts = await loadArabicFonts();
    final theme = pw.ThemeData.withFont(
      base: fonts.base,
      bold: fonts.bold,
    );
    final isSale = tx.mode == PosMode.sale;

    final doc = pw.Document(
      theme: theme,
      title: tx.code,
      author: storeName,
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.symmetric(
          horizontal: 3 * PdfPageFormat.mm,
          vertical: 4 * PdfPageFormat.mm,
        ),
        build: (_) => pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                storeName,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(font: fonts.bold, fontSize: 12),
              ),
              pw.SizedBox(height: 2),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 2),
                color: isSale
                    ? PdfColor.fromInt(0xFFF1F5F9)
                    : PdfColor.fromInt(0xFFFEE2E2),
                child: pw.Text(
                  isSale
                      ? 'فاتورة مبيعات ضريبية مبسطة'
                      : 'إيصال مرتجع مبيعات',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    font: fonts.bold,
                    fontSize: 9.5,
                    color: isSale
                        ? PdfColor.fromInt(0xFF0F172A)
                        : PdfColor.fromInt(0xFFB91C1C),
                  ),
                ),
              ),
              pw.SizedBox(height: 5),
              _receiptKv('رقم الإيصال:', tx.code, fonts),
              _receiptKv('التاريخ:', _fmtDateTime(tx.timestamp), fonts),
              if (shiftCode != null) _receiptKv('الوردية:', shiftCode, fonts),
              _receiptKv('الكاشير:', tx.cashierName, fonts),
              _receiptKv('العميل:', tx.customerName, fonts),
              if (tx.linkedSaleReceiptCode != null)
                _receiptKv(
                  'مربوط بالفاتورة:',
                  tx.linkedSaleReceiptCode!,
                  fonts,
                ),
              pw.Divider(thickness: 0.6),

              pw.Row(
                children: [
                  pw.Expanded(
                    flex: 5,
                    child: pw.Text(
                      'الصنف',
                      style: pw.TextStyle(font: fonts.bold, fontSize: 8),
                    ),
                  ),
                  pw.SizedBox(
                    width: 52,
                    child: pw.Text(
                      'كمية×سعر',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(font: fonts.bold, fontSize: 8),
                    ),
                  ),
                  pw.SizedBox(
                    width: 46,
                    child: pw.Text(
                      'الإجمالي',
                      textAlign: pw.TextAlign.end,
                      style: pw.TextStyle(font: fonts.bold, fontSize: 8),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 3),
              for (final line in tx.lines) ...[
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(
                        flex: 5,
                        child: pw.Text(
                          '${line.flavorLabel != null ? "${line.productName} (${line.flavorLabel})" : line.productName}${line.isPromoApplied ? " [عرض]" : ""}',
                          style: pw.TextStyle(font: fonts.bold, fontSize: 8),
                        ),
                      ),
                      pw.SizedBox(
                        width: 52,
                        child: pw.Text(
                          '${line.qty % 1 == 0 ? line.qty.toInt() : line.qty.toStringAsFixed(2)}×${WatadProduct.formatNumber(line.unitPrice)}',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(font: fonts.base, fontSize: 7.5),
                        ),
                      ),
                      pw.SizedBox(
                        width: 46,
                        child: pw.Text(
                          WatadProduct.formatNumber(line.netLineTotal),
                          textAlign: pw.TextAlign.end,
                          style: pw.TextStyle(font: fonts.bold, fontSize: 8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              pw.Divider(thickness: 0.6),

              _receiptKv(
                'الإجمالي الفرعي:',
                '${WatadProduct.formatNumber(tx.subtotal)} ج.م',
                fonts,
              ),
              if (tx.discountAmount > 0)
                _receiptKv(
                  'الخصم:',
                  '-${WatadProduct.formatNumber(tx.discountAmount)} ج.م',
                  fonts,
                ),
              if (tx.totalPromoSavings > 0)
                _receiptKv(
                  'وفّرت من العروض:',
                  '${WatadProduct.formatNumber(tx.totalPromoSavings)} ج.م',
                  fonts,
                ),
              pw.SizedBox(height: 3),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    isSale ? 'الإجمالي الصافي:' : 'إجمالي المرتجع:',
                    style: pw.TextStyle(font: fonts.bold, fontSize: 10),
                  ),
                  pw.Text(
                    '${WatadProduct.formatNumber(tx.netTotal)} ج.م',
                    style: pw.TextStyle(
                      font: fonts.bold,
                      fontSize: 11,
                      color: isSale
                          ? PdfColor.fromInt(0xFF0F172A)
                          : PdfColor.fromInt(0xFFB91C1C),
                    ),
                  ),
                ],
              ),
              pw.Divider(thickness: 0.6),
              _receiptKv('طريقة السداد:', tx.paymentMethod.labelAr, fonts),
              if (tx.paymentMethod == PosPaymentMethod.mixed) ...[
                _receiptKv(
                  '• نقدي:',
                  '${WatadProduct.formatNumber(tx.cashAmount)} ج.م',
                  fonts,
                ),
                _receiptKv(
                  '• فيزا / بطاقة:',
                  '${WatadProduct.formatNumber(tx.cardAmount)} ج.م',
                  fonts,
                ),
              ],
              if (isSale && tx.amountTendered > 0) ...[
                _receiptKv(
                  'المدفوع:',
                  '${WatadProduct.formatNumber(tx.amountTendered)} ج.م',
                  fonts,
                ),
                _receiptKv(
                  'الباقي للعميل:',
                  '${WatadProduct.formatNumber(tx.changeGiven)} ج.م',
                  fonts,
                ),
              ],
              if (tx.returnReason != null && tx.returnReason!.isNotEmpty)
                _receiptKv('سبب الإرجاع:', tx.returnReason!, fonts),
              pw.SizedBox(height: 6),
              pw.Center(
                child: _buildSafeBarcodeBlock(
                  code: tx.code,
                  width: 54 * PdfPageFormat.mm,
                  barHeight: 7.5 * PdfPageFormat.mm,
                  fontSize: 7,
                  verticalGap: 2.0,
                  font: fonts.base,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'شكراً لتسوقكم معنا — نظام وتد ERP',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  font: fonts.base,
                  fontSize: 7.5,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return doc.save();
  }

  static pw.Widget _receiptKv(
    String label,
    String value,
    ({pw.Font base, pw.Font bold}) fonts,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              font: fonts.base,
              fontSize: 8,
              color: PdfColors.grey700,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(font: fonts.bold, fontSize: 8.5),
          ),
        ],
      ),
    );
  }
}
