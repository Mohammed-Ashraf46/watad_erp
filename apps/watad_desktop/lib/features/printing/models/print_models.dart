import 'package:flutter/foundation.dart';

/// Printer target category mapped in [PrinterPreferences].
enum PrintPrinterCategory {
  barcodeThermal('طابعة استيكرات الباركود'),
  a4Laser('طابعة ليزر / ألوان A4'),
  posReceipt80mm('طابعة كاشير 80mm');

  const PrintPrinterCategory(this.labelAr);
  final String labelAr;
}

/// Logical size group used to filter compatible [PrintDesignStyle] variants.
enum PrintTemplateSizeGroup {
  barcode,
  shelfTicket,
  sign,
}

/// Supported label, shelf ticket, and promotional signage templates.
enum PrintTemplateType {
  barcode38x25(
    labelAr: 'استيكر باركود 38×25 مم',
    groupAr: 'استيكرات الباركود',
    sizeGroup: PrintTemplateSizeGroup.barcode,
    category: PrintPrinterCategory.barcodeThermal,
    widthMm: 38.0,
    heightMm: 25.0,
    columns: 1,
    rows: 1,
    isThermalRoll: true,
  ),
  barcode50x25(
    labelAr: 'استيكر باركود 50×25 مم',
    groupAr: 'استيكرات الباركود',
    sizeGroup: PrintTemplateSizeGroup.barcode,
    category: PrintPrinterCategory.barcodeThermal,
    widthMm: 50.0,
    heightMm: 25.0,
    columns: 1,
    rows: 1,
    isThermalRoll: true,
  ),
  shelfTicketA4Grid21(
    labelAr: 'تيكت رفوف A4 — 21 تيكت (3×7)',
    groupAr: 'تيكت الرفوف (A4)',
    sizeGroup: PrintTemplateSizeGroup.shelfTicket,
    category: PrintPrinterCategory.a4Laser,
    widthMm: 210.0,
    heightMm: 297.0,
    columns: 3,
    rows: 7,
    isThermalRoll: false,
  ),
  shelfTicketA4Grid24(
    labelAr: 'تيكت رفوف A4 — 24 تيكت (3×8)',
    groupAr: 'تيكت الرفوف (A4)',
    sizeGroup: PrintTemplateSizeGroup.shelfTicket,
    category: PrintPrinterCategory.a4Laser,
    widthMm: 210.0,
    heightMm: 297.0,
    columns: 3,
    rows: 8,
    isThermalRoll: false,
  ),
  signA6(
    labelAr: 'ساين عرض A6 — 4 في الورقة',
    groupAr: 'الساينات الكبيرة (A4 / A5 / A6)',
    sizeGroup: PrintTemplateSizeGroup.sign,
    category: PrintPrinterCategory.a4Laser,
    widthMm: 210.0,
    heightMm: 297.0,
    columns: 2,
    rows: 2,
    isThermalRoll: false,
  ),
  signA5(
    labelAr: 'ساين عرض A5 — 2 في الورقة',
    groupAr: 'الساينات الكبيرة (A4 / A5 / A6)',
    sizeGroup: PrintTemplateSizeGroup.sign,
    category: PrintPrinterCategory.a4Laser,
    widthMm: 210.0,
    heightMm: 297.0,
    columns: 1,
    rows: 2,
    isThermalRoll: false,
  ),
  signA4(
    labelAr: 'ساين عرض A4 — صفحة كاملة',
    groupAr: 'الساينات الكبيرة (A4 / A5 / A6)',
    sizeGroup: PrintTemplateSizeGroup.sign,
    category: PrintPrinterCategory.a4Laser,
    widthMm: 210.0,
    heightMm: 297.0,
    columns: 1,
    rows: 1,
    isThermalRoll: false,
  );

  const PrintTemplateType({
    required this.labelAr,
    required this.groupAr,
    required this.sizeGroup,
    required this.category,
    required this.widthMm,
    required this.heightMm,
    required this.columns,
    required this.rows,
    required this.isThermalRoll,
  });

  final String labelAr;
  final String groupAr;
  final PrintTemplateSizeGroup sizeGroup;
  final PrintPrinterCategory category;
  final double widthMm;
  final double heightMm;
  final int columns;
  final int rows;
  final bool isThermalRoll;

  int get labelsPerSheet => columns * rows;

  String get dimensionsSummary => isThermalRoll
      ? '${widthMm.toInt()}×${heightMm.toInt()} مم (رول حراري)'
      : '${widthMm.toInt()}×${heightMm.toInt()} مم • $labelsPerSheet في الورقة';
}

/// Visual layout styles available per template category.
enum PrintDesignStyle {
  // Barcode Sticker Styles
  barcodeClassic(
    'كلاسيك نظيف',
    'عنوان أعلى نظيف، باركود في المنتصف وسعر بارز أسفله',
    PrintTemplateSizeGroup.barcode,
  ),
  barcodeHeaderBand(
    'شريط علوي باسم المكان',
    'شريط علوي ملون باسم المتجر وكبسولة سعر بارزة',
    PrintTemplateSizeGroup.barcode,
  ),
  barcodeFramedPill(
    'إطار كامل وكبسولة سعر',
    'إطار مستدير يجمع الكود مع كبسولة سعر بارزة',
    PrintTemplateSizeGroup.barcode,
  ),
  barcodePromoRibbon(
    'شارة عرض جانبية',
    'شارة عرض بارزة مع شطب السعر القديم وتأكيد السعر الجديد',
    PrintTemplateSizeGroup.barcode,
  ),

  // Shelf Ticket Styles
  ticketHypermarketClassic(
    'هايبر ماركت كلاسيك',
    'شريط عرض علوي بارز، سعر ضخم، وشطب السعر القديم مع الباركود',
    PrintTemplateSizeGroup.shelfTicket,
  ),
  ticketSplitDual(
    'تقسيم لوني عصري',
    'تقسيم واضح يفصل بيانات الصنف عن كتلة السعر الملونة',
    PrintTemplateSizeGroup.shelfTicket,
  ),
  ticketStarburstDeal(
    'نجمة التوفير البارزة',
    'نجمة فيكتور تبرز نسبة التوفير بجانب السعر الفعّال',
    PrintTemplateSizeGroup.shelfTicket,
  ),
  ticketMinimalClean(
    'مينيمال أنيق',
    'تصميم هادئ بإطار رفيع وشريط جانبي أنيق ووضوح فائق',
    PrintTemplateSizeGroup.shelfTicket,
  ),
  ticketFestiveFrame(
    'إطار موسمي مزخرف',
    'إطار مزدوج بزخارف زوايا ورسومات خفيفة مناسبة للمواسم',
    PrintTemplateSizeGroup.shelfTicket,
  ),

  // Large Talker Sign Styles
  signMegaBanner(
    'بانر عروض عريض',
    'بانر علوي عريض، مربع سعر مركزي ضخم، وشارة توفير وتاريخ الصلاحية',
    PrintTemplateSizeGroup.sign,
  ),
  signStarburstPoster(
    'بوستر نجمة التخفيض',
    'نجمة فيكتور كبيرة لنسبة الخصم مع بطاقة سعر محاطة بإطار قوي',
    PrintTemplateSizeGroup.sign,
  ),
  signRibbonLuxury(
    'شريط ريبون وإطار فاخر',
    'شريط ريبون علوي مزخرف وإطار مزدوج متوازن لتسعير المنتجات المميزة',
    PrintTemplateSizeGroup.sign,
  ),
  signModernSplit(
    'بوستر عصري مقسم',
    'تقسيم معماري حديث لممرات الهايبر ماركت مع كتلة سعر واضحة',
    PrintTemplateSizeGroup.sign,
  ),
  signFestiveCelebration(
    'بوستر احتفالي ومناسبات',
    'رأس احتفالي وزخارف زوايا وبطاقة سعر بارزة مع سكيتش خلفية',
    PrintTemplateSizeGroup.sign,
  );

  const PrintDesignStyle(this.labelAr, this.descriptionAr, this.sizeGroup);
  final String labelAr;
  final String descriptionAr;
  final PrintTemplateSizeGroup sizeGroup;

  static List<PrintDesignStyle> stylesForTemplate(PrintTemplateType template) =>
      [
        for (final s in PrintDesignStyle.values)
          if (s.sizeGroup == template.sizeGroup) s,
      ];

  static PrintDesignStyle defaultForTemplate(PrintTemplateType template) =>
      switch (template.sizeGroup) {
        PrintTemplateSizeGroup.barcode => PrintDesignStyle.barcodeClassic,
        PrintTemplateSizeGroup.shelfTicket =>
          PrintDesignStyle.ticketHypermarketClassic,
        PrintTemplateSizeGroup.sign => PrintDesignStyle.signMegaBanner,
      };

  static PrintDesignStyle compatibleForTemplate(
    PrintDesignStyle current,
    PrintTemplateType template,
  ) {
    if (current.sizeGroup == template.sizeGroup) return current;
    return defaultForTemplate(template);
  }
}

/// Curated print-safe background sketch pattern families.
enum PrintSketchPattern {
  auto('تلقائي حسب الثيم'),
  none('بدون رسومات خلفية'),
  christmas('سكيتش كريسماس — ثلج، شجرة، نجوم، زينة'),
  ramadan('سكيتش رمضان — فوانيس، هلال، نجوم إسلامية'),
  supermarket('سكيتش سوبر ماركت — عربة تسوق، شنطة، تيكت'),
  freshBotanical('سكيتش طازج — أوراق شجر وسنابل'),
  saleEnergy('سكيتش عروض — خطوط إشعاع، %، نجوم'),
  geometricPattern('زخرفة هندسية ناعمة');

  const PrintSketchPattern(this.labelAr);
  final String labelAr;

  PrintSketchPattern resolveEffective(PrintColorTheme theme) {
    if (this != PrintSketchPattern.auto) return this;
    return theme.defaultSketchPattern;
  }
}

/// Opacity/tint strength applied when blending sketch lines toward white.
enum PrintSketchIntensity {
  subtle('خفيف جداً (14%)', 0.14),
  medium('متوسط (24%)', 0.24),
  visible('واضح (36%)', 0.36);

  const PrintSketchIntensity(this.labelAr, this.blendFactor);
  final String labelAr;

  /// Blend factor toward primary tint (0.0 = pure white, 1.0 = full ink).
  final double blendFactor;
}

/// Curated, high-contrast print-safe palettes for tickets, barcodes & signs.
enum PrintColorTheme {
  watadEmerald(
    labelAr: 'زمردي وتد — أخضر عصري',
    primaryInt: 0xFF047857,
    secondaryInt: 0xFF0F766E,
    accentInt: 0xFFD97706,
    tintSurfaceInt: 0xFFECFDF5,
    inkOnPrimaryInt: 0xFFFFFFFF,
    sketchTintInt: 0xFF059669,
    defaultSketchPattern: PrintSketchPattern.supermarket,
  ),
  hypermarketRedGold(
    labelAr: 'هايبر كلاسيك — أحمر وذهبي',
    primaryInt: 0xFFB91C1C,
    secondaryInt: 0xFF991B1B,
    accentInt: 0xFFF59E0B,
    tintSurfaceInt: 0xFFFEF2F2,
    inkOnPrimaryInt: 0xFFFFFFFF,
    sketchTintInt: 0xFFDC2626,
    defaultSketchPattern: PrintSketchPattern.saleEnergy,
  ),
  christmasFestive(
    labelAr: 'كريسماس ورأس السنة — أخضر وأحمر وذهبي',
    primaryInt: 0xFF166534,
    secondaryInt: 0xFFB91C1C,
    accentInt: 0xFFD97706,
    tintSurfaceInt: 0xFFF0FDF4,
    inkOnPrimaryInt: 0xFFFFFFFF,
    sketchTintInt: 0xFF15803D,
    defaultSketchPattern: PrintSketchPattern.christmas,
  ),
  ramadanKareem(
    labelAr: 'رمضان والعيد — كحلي ملكي وذهبي',
    primaryInt: 0xFF1E3A8A,
    secondaryInt: 0xFF312E81,
    accentInt: 0xFFD97706,
    tintSurfaceInt: 0xFFEFF6FF,
    inkOnPrimaryInt: 0xFFFFFFFF,
    sketchTintInt: 0xFF1D4ED8,
    defaultSketchPattern: PrintSketchPattern.ramadan,
  ),
  flashSaleBlackYellow(
    labelAr: 'حرق أسعار / بلاك فرايداي — أسود وأصفر',
    primaryInt: 0xFF111827,
    secondaryInt: 0xFF1F2937,
    accentInt: 0xFFEAB308,
    tintSurfaceInt: 0xFFFEFCE8,
    inkOnPrimaryInt: 0xFFFEF08A,
    sketchTintInt: 0xFF374151,
    defaultSketchPattern: PrintSketchPattern.saleEnergy,
  ),
  freshMarketGreen(
    labelAr: 'طازج وخضروات — أخضر زراعي',
    primaryInt: 0xFF15803D,
    secondaryInt: 0xFF3F6212,
    accentInt: 0xFFEA580C,
    tintSurfaceInt: 0xFFF7FEE7,
    inkOnPrimaryInt: 0xFFFFFFFF,
    sketchTintInt: 0xFF4D7C0F,
    defaultSketchPattern: PrintSketchPattern.freshBotanical,
  ),
  royalBlueDeal(
    labelAr: 'عروض مميزة — أزرق ومرجاني',
    primaryInt: 0xFF1D4ED8,
    secondaryInt: 0xFF0369A1,
    accentInt: 0xFFF43F5E,
    tintSurfaceInt: 0xFFEFF6FF,
    inkOnPrimaryInt: 0xFFFFFFFF,
    sketchTintInt: 0xFF2563EB,
    defaultSketchPattern: PrintSketchPattern.geometricPattern,
  ),
  ecoMonochrome(
    labelAr: 'اقتصادي أبيض وأسود — ليزر وحراري',
    primaryInt: 0xFF0F172A,
    secondaryInt: 0xFF334155,
    accentInt: 0xFF475569,
    tintSurfaceInt: 0xFFF8FAFC,
    inkOnPrimaryInt: 0xFFFFFFFF,
    sketchTintInt: 0xFF64748B,
    defaultSketchPattern: PrintSketchPattern.none,
  );

  const PrintColorTheme({
    required this.labelAr,
    required this.primaryInt,
    required this.secondaryInt,
    required this.accentInt,
    required this.tintSurfaceInt,
    required this.inkOnPrimaryInt,
    required this.sketchTintInt,
    required this.defaultSketchPattern,
  });

  final String labelAr;
  final int primaryInt;
  final int secondaryInt;
  final int accentInt;
  final int tintSurfaceInt;
  final int inkOnPrimaryInt;
  final int sketchTintInt;
  final PrintSketchPattern defaultSketchPattern;
}

/// 1-click seasonal/popular styling preset bundle.
@immutable
class PrintStylePreset {
  const PrintStylePreset({
    required this.id,
    required this.labelAr,
    required this.colorTheme,
    required this.sketchPattern,
    required this.customBannerTitle,
    required this.barcodeStyle,
    required this.ticketStyle,
    required this.signStyle,
    this.showBackgroundSketches = true,
  });

  final String id;
  final String labelAr;
  final PrintColorTheme colorTheme;
  final PrintSketchPattern sketchPattern;
  final String customBannerTitle;
  final PrintDesignStyle barcodeStyle;
  final PrintDesignStyle ticketStyle;
  final PrintDesignStyle signStyle;
  final bool showBackgroundSketches;

  PrintDesignStyle recommendedStyleFor(PrintTemplateType template) =>
      switch (template.sizeGroup) {
        PrintTemplateSizeGroup.barcode => barcodeStyle,
        PrintTemplateSizeGroup.shelfTicket => ticketStyle,
        PrintTemplateSizeGroup.sign => signStyle,
      };
}

/// Built-in 1-click presets for seasonal & hypermarket campaigns.
abstract final class PrintStylePresets {
  static const List<PrintStylePreset> all = [
    PrintStylePreset(
      id: 'christmas',
      labelAr: 'كريسماس',
      colorTheme: PrintColorTheme.christmasFestive,
      sketchPattern: PrintSketchPattern.christmas,
      customBannerTitle: 'عروض الكريسماس ورأس السنة',
      barcodeStyle: PrintDesignStyle.barcodePromoRibbon,
      ticketStyle: PrintDesignStyle.ticketFestiveFrame,
      signStyle: PrintDesignStyle.signFestiveCelebration,
    ),
    PrintStylePreset(
      id: 'ramadan',
      labelAr: 'رمضان',
      colorTheme: PrintColorTheme.ramadanKareem,
      sketchPattern: PrintSketchPattern.ramadan,
      customBannerTitle: 'عروض شهر رمضان المبارك',
      barcodeStyle: PrintDesignStyle.barcodePromoRibbon,
      ticketStyle: PrintDesignStyle.ticketFestiveFrame,
      signStyle: PrintDesignStyle.signRibbonLuxury,
    ),
    PrintStylePreset(
      id: 'classic',
      labelAr: 'كلاسيك',
      colorTheme: PrintColorTheme.hypermarketRedGold,
      sketchPattern: PrintSketchPattern.saleEnergy,
      customBannerTitle: 'عرض سوبر توفير',
      barcodeStyle: PrintDesignStyle.barcodePromoRibbon,
      ticketStyle: PrintDesignStyle.ticketHypermarketClassic,
      signStyle: PrintDesignStyle.signMegaBanner,
    ),
    PrintStylePreset(
      id: 'flash',
      labelAr: 'بلاك فرايداي',
      colorTheme: PrintColorTheme.flashSaleBlackYellow,
      sketchPattern: PrintSketchPattern.saleEnergy,
      customBannerTitle: 'حرق أسعار',
      barcodeStyle: PrintDesignStyle.barcodeHeaderBand,
      ticketStyle: PrintDesignStyle.ticketStarburstDeal,
      signStyle: PrintDesignStyle.signStarburstPoster,
    ),
    PrintStylePreset(
      id: 'fresh',
      labelAr: 'طازج',
      colorTheme: PrintColorTheme.freshMarketGreen,
      sketchPattern: PrintSketchPattern.freshBotanical,
      customBannerTitle: 'طازج يومياً',
      barcodeStyle: PrintDesignStyle.barcodeClassic,
      ticketStyle: PrintDesignStyle.ticketSplitDual,
      signStyle: PrintDesignStyle.signModernSplit,
    ),
    PrintStylePreset(
      id: 'minimal',
      labelAr: 'مينيمال',
      colorTheme: PrintColorTheme.watadEmerald,
      sketchPattern: PrintSketchPattern.geometricPattern,
      customBannerTitle: 'عرض خاص',
      barcodeStyle: PrintDesignStyle.barcodeFramedPill,
      ticketStyle: PrintDesignStyle.ticketMinimalClean,
      signStyle: PrintDesignStyle.signModernSplit,
    ),
    PrintStylePreset(
      id: 'eco_bw',
      labelAr: 'أبيض وأسود',
      colorTheme: PrintColorTheme.ecoMonochrome,
      sketchPattern: PrintSketchPattern.none,
      customBannerTitle: 'سعر موفر',
      barcodeStyle: PrintDesignStyle.barcodeClassic,
      ticketStyle: PrintDesignStyle.ticketMinimalClean,
      signStyle: PrintDesignStyle.signModernSplit,
      showBackgroundSketches: false,
    ),
  ];
}

/// Single product entry queued inside the Unified Print & Signage Studio.
@immutable
class PrintQueueItem {
  const PrintQueueItem({
    required this.id,
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.barcode,
    required this.unitName,
    required this.regularPrice,
    this.promoPrice,
    this.promoEndDate,
    this.promoTitle,
    this.copies = 1,
    this.sourceTag = 'يدوي',
  });

  final String id;
  final String productId;
  final String productCode;
  final String productName;
  final String barcode;
  final String unitName;
  final double regularPrice;
  final double? promoPrice;
  final DateTime? promoEndDate;
  final String? promoTitle;
  final int copies;
  final String sourceTag;

  bool get hasPromo => promoPrice != null && promoPrice! < regularPrice - 0.001;

  double get effectivePrice => hasPromo ? promoPrice! : regularPrice;

  double get savingsAmount => hasPromo ? regularPrice - promoPrice! : 0.0;

  double get savingsPercent => (!hasPromo || regularPrice <= 0)
      ? 0.0
      : ((regularPrice - promoPrice!) / regularPrice) * 100.0;

  PrintQueueItem copyWith({
    String? id,
    String? productId,
    String? productCode,
    String? productName,
    String? barcode,
    String? unitName,
    double? regularPrice,
    double? promoPrice,
    bool clearPromoPrice = false,
    DateTime? promoEndDate,
    bool clearPromoEndDate = false,
    String? promoTitle,
    bool clearPromoTitle = false,
    int? copies,
    String? sourceTag,
  }) {
    return PrintQueueItem(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      barcode: barcode ?? this.barcode,
      unitName: unitName ?? this.unitName,
      regularPrice: regularPrice ?? this.regularPrice,
      promoPrice: clearPromoPrice ? null : (promoPrice ?? this.promoPrice),
      promoEndDate:
          clearPromoEndDate ? null : (promoEndDate ?? this.promoEndDate),
      promoTitle: clearPromoTitle ? null : (promoTitle ?? this.promoTitle),
      copies: copies ?? this.copies,
      sourceTag: sourceTag ?? this.sourceTag,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'productId': productId,
        'productCode': productCode,
        'productName': productName,
        'barcode': barcode,
        'unitName': unitName,
        'regularPrice': regularPrice,
        'promoPrice': promoPrice,
        'promoEndDate': promoEndDate?.toIso8601String(),
        'promoTitle': promoTitle,
        'copies': copies,
        'sourceTag': sourceTag,
      };

  factory PrintQueueItem.fromJson(Map<String, dynamic> json) => PrintQueueItem(
        id: json['id'] as String,
        productId: json['productId'] as String,
        productCode: json['productCode'] as String,
        productName: json['productName'] as String,
        barcode: json['barcode'] as String? ?? '',
        unitName: json['unitName'] as String? ?? 'قطعة',
        regularPrice: (json['regularPrice'] as num).toDouble(),
        promoPrice: (json['promoPrice'] as num?)?.toDouble(),
        promoEndDate: json['promoEndDate'] != null
            ? DateTime.parse(json['promoEndDate'] as String)
            : null,
        promoTitle: json['promoTitle'] as String?,
        copies: (json['copies'] as int?) ?? 1,
        sourceTag: json['sourceTag'] as String? ?? 'يدوي',
      );
}

/// Visual layout, theme, and watermark toggles applied during PDF generation
/// and Live Review.
@immutable
class PrintTemplateOptions {
  const PrintTemplateOptions({
    this.showOldPriceStrikethrough = true,
    this.showSavingsBadge = true,
    this.showExpiryDate = true,
    this.showBarcode = true,
    this.showStoreHeader = true,
    this.showCutLines = true,
    this.customBannerTitle = 'عرض خاص',
    this.storeDisplayName = 'مول البركة',
    this.designStyle = PrintDesignStyle.ticketHypermarketClassic,
    this.colorTheme = PrintColorTheme.watadEmerald,
    this.sketchPattern = PrintSketchPattern.auto,
    this.sketchIntensity = PrintSketchIntensity.medium,
    this.showBackgroundSketches = true,
  });

  final bool showOldPriceStrikethrough;
  final bool showSavingsBadge;
  final bool showExpiryDate;
  final bool showBarcode;
  final bool showStoreHeader;
  final bool showCutLines;
  final String customBannerTitle;
  final String storeDisplayName;
  final PrintDesignStyle designStyle;
  final PrintColorTheme colorTheme;
  final PrintSketchPattern sketchPattern;
  final PrintSketchIntensity sketchIntensity;
  final bool showBackgroundSketches;

  PrintSketchPattern get effectiveSketchPattern => showBackgroundSketches
      ? sketchPattern.resolveEffective(colorTheme)
      : PrintSketchPattern.none;

  PrintTemplateOptions copyWith({
    bool? showOldPriceStrikethrough,
    bool? showSavingsBadge,
    bool? showExpiryDate,
    bool? showBarcode,
    bool? showStoreHeader,
    bool? showCutLines,
    String? customBannerTitle,
    String? storeDisplayName,
    PrintDesignStyle? designStyle,
    PrintColorTheme? colorTheme,
    PrintSketchPattern? sketchPattern,
    PrintSketchIntensity? sketchIntensity,
    bool? showBackgroundSketches,
  }) {
    return PrintTemplateOptions(
      showOldPriceStrikethrough:
          showOldPriceStrikethrough ?? this.showOldPriceStrikethrough,
      showSavingsBadge: showSavingsBadge ?? this.showSavingsBadge,
      showExpiryDate: showExpiryDate ?? this.showExpiryDate,
      showBarcode: showBarcode ?? this.showBarcode,
      showStoreHeader: showStoreHeader ?? this.showStoreHeader,
      showCutLines: showCutLines ?? this.showCutLines,
      customBannerTitle: customBannerTitle ?? this.customBannerTitle,
      storeDisplayName: storeDisplayName ?? this.storeDisplayName,
      designStyle: designStyle ?? this.designStyle,
      colorTheme: colorTheme ?? this.colorTheme,
      sketchPattern: sketchPattern ?? this.sketchPattern,
      sketchIntensity: sketchIntensity ?? this.sketchIntensity,
      showBackgroundSketches:
          showBackgroundSketches ?? this.showBackgroundSketches,
    );
  }

  Map<String, dynamic> toJson() => {
        'showOldPriceStrikethrough': showOldPriceStrikethrough,
        'showSavingsBadge': showSavingsBadge,
        'showExpiryDate': showExpiryDate,
        'showBarcode': showBarcode,
        'showStoreHeader': showStoreHeader,
        'showCutLines': showCutLines,
        'customBannerTitle': customBannerTitle,
        'storeDisplayName': storeDisplayName,
        'designStyle': designStyle.name,
        'colorTheme': colorTheme.name,
        'sketchPattern': sketchPattern.name,
        'sketchIntensity': sketchIntensity.name,
        'showBackgroundSketches': showBackgroundSketches,
      };

  factory PrintTemplateOptions.fromJson(Map<String, dynamic> json) =>
      PrintTemplateOptions(
        showOldPriceStrikethrough:
            json['showOldPriceStrikethrough'] as bool? ?? true,
        showSavingsBadge: json['showSavingsBadge'] as bool? ?? true,
        showExpiryDate: json['showExpiryDate'] as bool? ?? true,
        showBarcode: json['showBarcode'] as bool? ?? true,
        showStoreHeader: json['showStoreHeader'] as bool? ?? true,
        showCutLines: json['showCutLines'] as bool? ?? true,
        customBannerTitle: json['customBannerTitle'] as String? ?? 'عرض خاص',
        storeDisplayName:
            json['storeDisplayName'] as String? ?? 'مول البركة',
        designStyle: PrintDesignStyle.values.firstWhere(
          (e) => e.name == json['designStyle'],
          orElse: () => PrintDesignStyle.ticketHypermarketClassic,
        ),
        colorTheme: PrintColorTheme.values.firstWhere(
          (e) => e.name == json['colorTheme'],
          orElse: () => PrintColorTheme.watadEmerald,
        ),
        sketchPattern: PrintSketchPattern.values.firstWhere(
          (e) => e.name == json['sketchPattern'],
          orElse: () => PrintSketchPattern.auto,
        ),
        sketchIntensity: PrintSketchIntensity.values.firstWhere(
          (e) => e.name == json['sketchIntensity'],
          orElse: () => PrintSketchIntensity.medium,
        ),
        showBackgroundSketches:
            json['showBackgroundSketches'] as bool? ?? true,
      );
}

/// System printer preferences mapped cleanly to Watad ERP printer categories.
@immutable
class PrinterPreferences {
  const PrinterPreferences({
    this.a4LaserPrinterName,
    this.barcodeThermalPrinterName,
    this.posReceipt80mmPrinterName,
  });

  final String? a4LaserPrinterName;
  final String? barcodeThermalPrinterName;
  final String? posReceipt80mmPrinterName;

  String? printerForCategory(PrintPrinterCategory category) {
    return switch (category) {
      PrintPrinterCategory.barcodeThermal => barcodeThermalPrinterName,
      PrintPrinterCategory.a4Laser => a4LaserPrinterName,
      PrintPrinterCategory.posReceipt80mm => posReceipt80mmPrinterName,
    };
  }

  PrinterPreferences copyWith({
    String? a4LaserPrinterName,
    bool clearA4 = false,
    String? barcodeThermalPrinterName,
    bool clearBarcode = false,
    String? posReceipt80mmPrinterName,
    bool clearPos80 = false,
  }) {
    return PrinterPreferences(
      a4LaserPrinterName:
          clearA4 ? null : (a4LaserPrinterName ?? this.a4LaserPrinterName),
      barcodeThermalPrinterName: clearBarcode
          ? null
          : (barcodeThermalPrinterName ?? this.barcodeThermalPrinterName),
      posReceipt80mmPrinterName: clearPos80
          ? null
          : (posReceipt80mmPrinterName ?? this.posReceipt80mmPrinterName),
    );
  }

  Map<String, dynamic> toJson() => {
        'a4LaserPrinterName': a4LaserPrinterName,
        'barcodeThermalPrinterName': barcodeThermalPrinterName,
        'posReceipt80mmPrinterName': posReceipt80mmPrinterName,
      };

  factory PrinterPreferences.fromJson(Map<String, dynamic> json) =>
      PrinterPreferences(
        a4LaserPrinterName: json['a4LaserPrinterName'] as String?,
        barcodeThermalPrinterName: json['barcodeThermalPrinterName'] as String?,
        posReceipt80mmPrinterName: json['posReceipt80mmPrinterName'] as String?,
      );
}

/// Summary metrics of a print batch for footer & studio KPIs.
@immutable
class PrintBatchEstimate {
  const PrintBatchEstimate({
    required this.totalLabels,
    required this.estimatedPages,
  });

  final int totalLabels;
  final int estimatedPages;
}
