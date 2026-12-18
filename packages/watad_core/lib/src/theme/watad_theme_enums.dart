import 'package:flutter/material.dart';

/// Supported enterprise theme modes for Watad ERP.
enum WatadThemeMode {
  enterpriseDark(
    labelAr: 'داكن مؤسسي',
    labelEn: 'Enterprise Dark',
    brightness: Brightness.dark,
  ),
  enterpriseLight(
    labelAr: 'فاتح مؤسسي',
    labelEn: 'Enterprise Light',
    brightness: Brightness.light,
  ),
  highContrastPos(
    labelAr: 'تباين عالي (نقطة البيع)',
    labelEn: 'High Contrast POS',
    brightness: Brightness.dark,
  );

  const WatadThemeMode({
    required this.labelAr,
    required this.labelEn,
    required this.brightness,
  });

  final String labelAr;
  final String labelEn;
  final Brightness brightness;

  /// Cycles to the next theme mode in order.
  WatadThemeMode get next {
    final values = WatadThemeMode.values;
    return values[(index + 1) % values.length];
  }
}

/// Corporate accent presets for Watad ERP.
enum WatadAccent {
  corporateBlue(
    labelAr: 'أزرق مؤسسي',
    labelEn: 'Corporate Blue',
    primary: Color(0xFF2563EB),
    hover: Color(0xFF1D4ED8),
  ),
  emerald(
    labelAr: 'زمردي',
    labelEn: 'Emerald',
    primary: Color(0xFF059669),
    hover: Color(0xFF047857),
  ),
  slateIndigo(
    labelAr: 'نيلي داكن',
    labelEn: 'Slate Indigo',
    primary: Color(0xFF4F46E5),
    hover: Color(0xFF4338CA),
  ),
  amber(
    labelAr: 'كهرماني',
    labelEn: 'Amber',
    primary: Color(0xFFD97706),
    hover: Color(0xFFB45309),
  );

  const WatadAccent({
    required this.labelAr,
    required this.labelEn,
    required this.primary,
    required this.hover,
  });

  final String labelAr;
  final String labelEn;
  final Color primary;
  final Color hover;
}

/// UI density presets tailored to accountants, standard desktop, and POS touchscreens.
enum WatadDensity {
  compact(
    labelAr: 'مضغوط (محاسبة)',
    labelEn: 'Compact',
  ),
  balanced(
    labelAr: 'متوازن (افتراضي)',
    labelEn: 'Balanced',
  ),
  touch(
    labelAr: 'لمسي (نقطة البيع)',
    labelEn: 'Touch POS',
  );

  const WatadDensity({
    required this.labelAr,
    required this.labelEn,
  });

  final String labelAr;
  final String labelEn;

  /// Cycles to the next density preset in order.
  WatadDensity get next {
    final values = WatadDensity.values;
    return values[(index + 1) % values.length];
  }
}
