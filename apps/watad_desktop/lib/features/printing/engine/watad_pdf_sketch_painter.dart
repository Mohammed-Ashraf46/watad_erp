import 'dart:math' as math;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/print_models.dart';

/// Pure vector, 100%-offline background watermark & motif painter using
/// `PdfGraphics` with calibrated print-safe pastel blends and layered Z-order:
/// base paper fill -> vector sketch lines -> transparent foreground layout.
abstract final class WatadPdfSketchPainter {
  /// Blends an ARGB color toward pure white by [blendFactor] (0..1).
  static PdfColor pastelBlend(int argbInt, double blendFactor) {
    final t = blendFactor.clamp(0.05, 0.95);
    final r = ((argbInt >> 16) & 0xFF) / 255.0;
    final g = ((argbInt >> 8) & 0xFF) / 255.0;
    final b = (argbInt & 0xFF) / 255.0;
    return PdfColor(
      1.0 - (1.0 - r) * t,
      1.0 - (1.0 - g) * t,
      1.0 - (1.0 - b) * t,
    );
  }

  /// Wraps [foreground] inside a `pw.Stack` with an optional [paperColor] base
  /// underneath the vector sketch layer and above nothing so foreground containers
  /// stay transparent and sketches remain unmistakably visible across margins.
  static pw.Widget decorateWithSketch({
    required double width,
    required double height,
    required PrintTemplateOptions options,
    required pw.Widget foreground,
    PdfColor paperColor = PdfColors.white,
    double scale = 1.0,
    bool compactTile = false,
  }) {
    final pattern = options.effectiveSketchPattern;
    if (pattern == PrintSketchPattern.none) {
      return pw.Container(
        color: paperColor,
        child: foreground,
      );
    }

    final intensity = options.sketchIntensity.blendFactor;
    final strokeColor = pastelBlend(options.colorTheme.sketchTintInt, intensity);
    final accentStroke = pastelBlend(
      options.colorTheme.accentInt,
      (intensity * 1.05).clamp(0.10, 0.55),
    );
    final secondaryStroke = pastelBlend(
      options.colorTheme.primaryInt,
      (intensity * 0.95).clamp(0.10, 0.50),
    );

    return pw.Stack(
      children: [
        pw.Positioned.fill(
          child: pw.Container(color: paperColor),
        ),
        pw.Positioned.fill(
          child: pw.CustomPaint(
            size: PdfPoint(width, height),
            painter: (canvas, size) {
              paintPattern(
                canvas: canvas,
                size: size,
                pattern: pattern,
                primaryStroke: strokeColor,
                secondaryStroke: secondaryStroke,
                accentStroke: accentStroke,
                scale: scale,
                compactTile: compactTile,
              );
            },
          ),
        ),
        pw.Positioned.fill(child: foreground),
      ],
    );
  }

  /// Paints rich vector line-art motifs onto [canvas] around borders, corners,
  /// and open canvas regions while leaving center price figures clean.
  static void paintPattern({
    required PdfGraphics canvas,
    required PdfPoint size,
    required PrintSketchPattern pattern,
    required PdfColor primaryStroke,
    PdfColor? secondaryStroke,
    required PdfColor accentStroke,
    double scale = 1.0,
    bool compactTile = false,
  }) {
    final baseStroke = secondaryStroke ?? primaryStroke;
    canvas
      ..saveContext()
      ..setStrokeColor(primaryStroke)
      ..setLineWidth((compactTile ? 0.65 * scale : 0.95 * scale).clamp(0.55, 2.2));

    switch (pattern) {
      case PrintSketchPattern.christmas:
        _paintChristmas(
          canvas,
          size,
          primaryStroke,
          baseStroke,
          accentStroke,
          compactTile: compactTile,
        );
      case PrintSketchPattern.ramadan:
        _paintRamadan(
          canvas,
          size,
          primaryStroke,
          baseStroke,
          accentStroke,
          compactTile: compactTile,
        );
      case PrintSketchPattern.supermarket:
        _paintSupermarket(
          canvas,
          size,
          primaryStroke,
          accentStroke,
          compactTile: compactTile,
        );
      case PrintSketchPattern.freshBotanical:
        _paintBotanical(
          canvas,
          size,
          primaryStroke,
          accentStroke,
          compactTile: compactTile,
        );
      case PrintSketchPattern.saleEnergy:
        _paintSaleEnergy(
          canvas,
          size,
          primaryStroke,
          accentStroke,
          compactTile: compactTile,
        );
      case PrintSketchPattern.geometricPattern:
        _paintGeometric(
          canvas,
          size,
          primaryStroke,
          accentStroke,
          compactTile: compactTile,
        );
      case PrintSketchPattern.auto:
      case PrintSketchPattern.none:
        break;
    }

    canvas.restoreContext();
  }

  /// Paints a multi-point vector starburst seal badge (ideal for `وفر X%`).
  static pw.Widget starburstBadge({
    required double diameter,
    required PdfColor fillColor,
    required PdfColor borderColor,
    required pw.Widget child,
    int points = 16,
  }) {
    return pw.SizedBox(
      width: diameter,
      height: diameter,
      child: pw.Stack(
        alignment: pw.Alignment.center,
        children: [
          pw.CustomPaint(
            size: PdfPoint(diameter, diameter),
            painter: (canvas, size) {
              final cx = size.x / 2;
              final cy = size.y / 2;
              final outerR = math.min(cx, cy) * 0.96;
              final innerR = outerR * 0.77;
              final step = math.pi / points;
              canvas.saveContext();
              for (var i = 0; i < points * 2; i++) {
                final angle = i * step - math.pi / 2;
                final r = i.isEven ? outerR : innerR;
                final px = cx + math.cos(angle) * r;
                final py = cy + math.sin(angle) * r;
                if (i == 0) {
                  canvas.moveTo(px, py);
                } else {
                  canvas.lineTo(px, py);
                }
              }
              canvas
                ..closePath()
                ..setFillColor(fillColor)
                ..fillPath();

              for (var i = 0; i < points * 2; i++) {
                final angle = i * step - math.pi / 2;
                final r = i.isEven ? outerR : innerR;
                final px = cx + math.cos(angle) * r;
                final py = cy + math.sin(angle) * r;
                if (i == 0) {
                  canvas.moveTo(px, py);
                } else {
                  canvas.lineTo(px, py);
                }
              }
              canvas
                ..closePath()
                ..setStrokeColor(borderColor)
                ..setLineWidth(1.1)
                ..strokePath()
                ..restoreContext();
            },
          ),
          child,
        ],
      ),
    );
  }

  static void _paintChristmas(
    PdfGraphics canvas,
    PdfPoint size,
    PdfColor primary,
    PdfColor secondary,
    PdfColor accent, {
    required bool compactTile,
  }) {
    final w = size.x;
    final h = size.y;
    final r = math.min(w, h);

    // 1. Branched 6-arm snowflakes at upper & side margins
    canvas.setStrokeColor(primary);
    _drawBranchedSnowflake(canvas, w * 0.11, h * 0.80, r * 0.085);
    _drawBranchedSnowflake(canvas, w * 0.89, h * 0.78, r * 0.072);
    _drawBranchedSnowflake(canvas, w * 0.13, h * 0.21, r * 0.062);
    if (!compactTile) {
      _drawBranchedSnowflake(canvas, w * 0.86, h * 0.50, r * 0.050);
      _drawBranchedSnowflake(canvas, w * 0.14, h * 0.52, r * 0.045);
    }

    // 2. Layered Pine Tree outline in bottom-right corner
    canvas.setStrokeColor(secondary);
    final tx = w * 0.88;
    final ty = h * 0.10;
    final th = r * (compactTile ? 0.22 : 0.25);
    final tw = th * 0.68;
    canvas
      ..moveTo(tx, ty + th)
      ..lineTo(tx - tw * 0.28, ty + th * 0.65)
      ..lineTo(tx - tw * 0.12, ty + th * 0.65)
      ..lineTo(tx - tw * 0.42, ty + th * 0.36)
      ..lineTo(tx - tw * 0.20, ty + th * 0.36)
      ..lineTo(tx - tw * 0.52, ty + th * 0.12)
      ..lineTo(tx + tw * 0.52, ty + th * 0.12)
      ..lineTo(tx + tw * 0.20, ty + th * 0.36)
      ..lineTo(tx + tw * 0.42, ty + th * 0.36)
      ..lineTo(tx + tw * 0.12, ty + th * 0.65)
      ..lineTo(tx + tw * 0.28, ty + th * 0.65)
      ..closePath()
      ..strokePath()
      ..moveTo(tx - tw * 0.08, ty + th * 0.12)
      ..lineTo(tx - tw * 0.08, ty)
      ..lineTo(tx + tw * 0.08, ty)
      ..lineTo(tx + tw * 0.08, ty + th * 0.12)
      ..strokePath();

    // 3. Hanging Bauble ornaments from top edge
    canvas.setStrokeColor(accent);
    for (final cfg in [
      (w * 0.23, h * 0.84, r * 0.048),
      if (!compactTile) (w * 0.76, h * 0.86, r * 0.040),
    ]) {
      final ox = cfg.$1;
      final oy = cfg.$2;
      final or = cfg.$3;
      canvas
        ..moveTo(ox, h * 0.97)
        ..lineTo(ox, oy + or)
        ..strokePath()
        ..drawEllipse(ox, oy, or, or)
        ..strokePath()
        ..moveTo(ox - or * 0.85, oy)
        ..lineTo(ox + or * 0.85, oy)
        ..strokePath();
    }

    // 4. Festive holly leaves + 4-point sparkles
    canvas.setStrokeColor(primary);
    _drawLeaf(canvas, w * 0.78, h * 0.16, r * 0.065, 0.5);
    _drawLeaf(canvas, w * 0.81, h * 0.12, r * 0.065, -0.4);
    canvas.setStrokeColor(accent);
    _drawSparkle(canvas, w * 0.76, h * 0.76, r * 0.040);
    _drawSparkle(canvas, w * 0.24, h * 0.17, r * 0.036);
  }

  static void _paintRamadan(
    PdfGraphics canvas,
    PdfPoint size,
    PdfColor primary,
    PdfColor secondary,
    PdfColor accent, {
    required bool compactTile,
  }) {
    final w = size.x;
    final h = size.y;
    final r = math.min(w, h);

    // 1. Hanging Moroccan Fanous Lanterns (left & right corners)
    canvas.setStrokeColor(primary);
    _drawFanous(canvas, w * 0.11, h * 0.76, h * 0.97, r * 0.19);
    if (!compactTile) {
      _drawFanous(canvas, w * 0.90, h * 0.78, h * 0.97, r * 0.14);
    }

    // 2. Double-arc Crescent Moon (upper corner)
    canvas.setStrokeColor(accent);
    final cx = w * 0.84;
    final cy = h * 0.82;
    final cr = r * (compactTile ? 0.085 : 0.10);
    canvas
      ..moveTo(cx + cr * 0.22, cy + cr)
      ..curveTo(
        cx - cr * 0.95,
        cy + cr * 0.65,
        cx - cr * 0.95,
        cy - cr * 0.65,
        cx + cr * 0.22,
        cy - cr,
      )
      ..curveTo(
        cx - cr * 0.32,
        cy - cr * 0.48,
        cx - cr * 0.32,
        cy + cr * 0.48,
        cx + cr * 0.22,
        cy + cr,
      )
      ..strokePath();

    // 3. Crisp 8-point Islamic Geometric Stars
    canvas.setStrokeColor(secondary);
    _drawEightPointStar(canvas, w * 0.71, h * 0.84, r * 0.044);
    _drawEightPointStar(canvas, w * 0.14, h * 0.16, r * 0.056);
    _drawEightPointStar(canvas, w * 0.87, h * 0.16, r * 0.046);
    if (!compactTile) {
      _drawEightPointStar(canvas, w * 0.26, h * 0.85, r * 0.032);
    }

    // 4. Subtle Islamic corner arch corner filigree
    canvas.setStrokeColor(primary);
    final archR = r * 0.11;
    canvas
      ..moveTo(w * 0.04, h * 0.04 + archR)
      ..curveTo(w * 0.04, h * 0.04, w * 0.04, h * 0.04, w * 0.04 + archR, h * 0.04)
      ..strokePath()
      ..moveTo(w * 0.96 - archR, h * 0.04)
      ..curveTo(w * 0.96, h * 0.04, w * 0.96, h * 0.04, w * 0.96, h * 0.04 + archR)
      ..strokePath();
  }

  static void _paintSupermarket(
    PdfGraphics canvas,
    PdfPoint size,
    PdfColor primary,
    PdfColor accent, {
    required bool compactTile,
  }) {
    final w = size.x;
    final h = size.y;
    final r = math.min(w, h);

    // 1. Shopping Cart outline (bottom-left)
    canvas.setStrokeColor(primary);
    final cx = w * 0.14;
    final cy = h * 0.14;
    final cw = r * 0.19;
    final ch = cw * 0.72;
    canvas
      ..moveTo(cx - cw * 0.65, cy + ch * 0.9)
      ..lineTo(cx - cw * 0.45, cy + ch * 0.9)
      ..lineTo(cx - cw * 0.25, cy + ch * 0.16)
      ..lineTo(cx + cw * 0.56, cy + ch * 0.16)
      ..lineTo(cx + cw * 0.68, cy + ch * 0.76)
      ..lineTo(cx - cw * 0.38, cy + ch * 0.76)
      ..strokePath()
      ..drawEllipse(cx - cw * 0.14, cy, cw * 0.1, cw * 0.1)
      ..strokePath()
      ..drawEllipse(cx + cw * 0.42, cy, cw * 0.1, cw * 0.1)
      ..strokePath();

    // 2. Grocery Tote Bag (bottom-right)
    if (!compactTile) {
      final bx = w * 0.87;
      final by = h * 0.14;
      final bw = r * 0.12;
      final bh = bw * 1.1;
      canvas
        ..moveTo(bx - bw * 0.5, by)
        ..lineTo(bx + bw * 0.5, by)
        ..lineTo(bx + bw * 0.56, by + bh * 0.8)
        ..lineTo(bx - bw * 0.56, by + bh * 0.8)
        ..closePath()
        ..strokePath()
        ..moveTo(bx - bw * 0.25, by + bh * 0.8)
        ..curveTo(
          bx - bw * 0.25,
          by + bh * 1.18,
          bx + bw * 0.25,
          by + bh * 1.18,
          bx + bw * 0.25,
          by + bh * 0.8,
        )
        ..strokePath();
    }

    // 3. Angled Price Tag outline (top-right)
    canvas.setStrokeColor(accent);
    final tx = w * 0.86;
    final ty = h * 0.80;
    final tw = r * 0.12;
    canvas
      ..moveTo(tx - tw * 0.6, ty)
      ..lineTo(tx, ty + tw * 0.55)
      ..lineTo(tx + tw * 0.55, ty + tw * 0.55)
      ..lineTo(tx + tw * 0.55, ty)
      ..lineTo(tx - tw * 0.05, ty - tw * 0.55)
      ..closePath()
      ..strokePath()
      ..drawEllipse(tx + tw * 0.30, ty + tw * 0.30, tw * 0.09, tw * 0.09)
      ..strokePath();

    canvas.setStrokeColor(primary);
    _drawSparkle(canvas, w * 0.13, h * 0.82, r * 0.042);
    _drawSparkle(canvas, w * 0.88, h * 0.52, r * 0.032);
  }

  static void _paintBotanical(
    PdfGraphics canvas,
    PdfPoint size,
    PdfColor primary,
    PdfColor accent, {
    required bool compactTile,
  }) {
    final w = size.x;
    final h = size.y;
    final r = math.min(w, h);

    // Flowing organic leaf branches along opposite corners
    canvas.setStrokeColor(primary);
    canvas
      ..moveTo(w * 0.94, h * 0.92)
      ..curveTo(w * 0.86, h * 0.88, w * 0.78, h * 0.80, w * 0.74, h * 0.72)
      ..strokePath();
    _drawLeaf(canvas, w * 0.89, h * 0.86, r * 0.12, -0.5);
    _drawLeaf(canvas, w * 0.81, h * 0.81, r * 0.09, -1.2);
    _drawLeaf(canvas, w * 0.85, h * 0.73, r * 0.08, -0.2);

    canvas.setStrokeColor(accent);
    canvas
      ..moveTo(w * 0.06, h * 0.08)
      ..curveTo(w * 0.14, h * 0.14, w * 0.21, h * 0.21, w * 0.26, h * 0.28)
      ..strokePath();
    _drawLeaf(canvas, w * 0.12, h * 0.15, r * 0.12, 2.5);
    _drawLeaf(canvas, w * 0.19, h * 0.21, r * 0.09, 1.8);
    if (!compactTile) {
      // Wheat stalk arc at bottom-right
      canvas.setStrokeColor(primary);
      _drawLeaf(canvas, w * 0.88, h * 0.16, r * 0.09, 2.2);
      _drawLeaf(canvas, w * 0.83, h * 0.12, r * 0.07, 2.7);
    }
  }

  static void _paintSaleEnergy(
    PdfGraphics canvas,
    PdfPoint size,
    PdfColor primary,
    PdfColor accent, {
    required bool compactTile,
  }) {
    final w = size.x;
    final h = size.y;
    final r = math.min(w, h);

    // Dynamic radial speed rays from corners
    canvas.setStrokeColor(accent);
    for (var i = 0; i < 5; i++) {
      final angle = -0.18 - i * 0.28;
      final sx = w * 0.04;
      final sy = h * 0.94;
      canvas
        ..moveTo(sx + math.cos(angle) * r * 0.05, sy + math.sin(angle) * r * 0.05)
        ..lineTo(sx + math.cos(angle) * r * 0.20, sy + math.sin(angle) * r * 0.20)
        ..strokePath();
    }

    // Tilted '%' outlines + sparkles
    canvas.setStrokeColor(primary);
    final px = w * 0.87;
    final py = h * 0.17;
    final pr = r * 0.085;
    canvas
      ..moveTo(px - pr * 0.65, py - pr * 0.65)
      ..lineTo(px + pr * 0.65, py + pr * 0.65)
      ..strokePath()
      ..drawEllipse(px - pr * 0.48, py + pr * 0.45, pr * 0.25, pr * 0.25)
      ..strokePath()
      ..drawEllipse(px + pr * 0.48, py - pr * 0.45, pr * 0.25, pr * 0.25)
      ..strokePath();

    // Mini tag chevrons on left margin
    if (!compactTile) {
      final cy = h * 0.46;
      final cw = r * 0.05;
      canvas
        ..moveTo(w * 0.05, cy + cw)
        ..lineTo(w * 0.05 + cw, cy)
        ..lineTo(w * 0.05, cy - cw)
        ..strokePath();
    }

    _drawSparkle(canvas, w * 0.88, h * 0.82, r * 0.052);
    _drawSparkle(canvas, w * 0.12, h * 0.18, r * 0.046);
  }

  static void _paintGeometric(
    PdfGraphics canvas,
    PdfPoint size,
    PdfColor primary,
    PdfColor accent, {
    required bool compactTile,
  }) {
    final w = size.x;
    final h = size.y;
    final r = math.min(w, h);

    canvas.setStrokeColor(primary);
    final d = r * 0.065;
    for (final pt in [
      (w * 0.10, h * 0.85),
      (w * 0.90, h * 0.85),
      (w * 0.10, h * 0.15),
      (w * 0.90, h * 0.15),
      if (!compactTile) (w * 0.50, h * 0.12),
    ]) {
      final x = pt.$1;
      final y = pt.$2;
      canvas
        ..moveTo(x, y + d)
        ..lineTo(x + d, y)
        ..lineTo(x, y - d)
        ..lineTo(x - d, y)
        ..closePath()
        ..strokePath();
    }

    canvas.setStrokeColor(accent);
    for (var i = 0; i < 6; i++) {
      final cx = w * (0.14 + i * 0.032);
      canvas
        ..drawEllipse(cx, h * 0.075, r * 0.011, r * 0.011)
        ..strokePath();
    }
  }

  static void _drawFanous(
    PdfGraphics canvas,
    double lx,
    double ly,
    double topAnchorY,
    double lh,
  ) {
    final lw = lh * 0.54;
    canvas
      ..moveTo(lx, topAnchorY)
      ..lineTo(lx, ly + lh * 0.55)
      ..strokePath()
      ..moveTo(lx, ly + lh * 0.55)
      ..lineTo(lx - lw * 0.5, ly + lh * 0.25)
      ..lineTo(lx - lw * 0.36, ly - lh * 0.35)
      ..lineTo(lx + lw * 0.36, ly - lh * 0.35)
      ..lineTo(lx + lw * 0.5, ly + lh * 0.25)
      ..closePath()
      ..strokePath()
      ..moveTo(lx - lw * 0.22, ly - lh * 0.35)
      ..lineTo(lx - lw * 0.35, ly - lh * 0.52)
      ..lineTo(lx + lw * 0.35, ly - lh * 0.52)
      ..lineTo(lx + lw * 0.22, ly - lh * 0.35)
      ..strokePath()
      ..moveTo(lx, ly + lh * 0.22)
      ..lineTo(lx, ly - lh * 0.32)
      ..strokePath();
  }

  static void _drawBranchedSnowflake(
    PdfGraphics canvas,
    double cx,
    double cy,
    double r,
  ) {
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final ca = math.cos(a);
      final sa = math.sin(a);
      final ex = cx + ca * r;
      final ey = cy + sa * r;
      canvas
        ..moveTo(cx, cy)
        ..lineTo(ex, ey)
        ..strokePath();
      // Small side branches on each arm
      final bx = cx + ca * r * 0.58;
      final by = cy + sa * r * 0.58;
      final bLen = r * 0.28;
      for (final offset in [-0.65, 0.65]) {
        canvas
          ..moveTo(bx, by)
          ..lineTo(
            bx + math.cos(a + offset) * bLen,
            by + math.sin(a + offset) * bLen,
          )
          ..strokePath();
      }
    }
  }

  static void _drawSparkle(
    PdfGraphics canvas,
    double cx,
    double cy,
    double r,
  ) {
    canvas
      ..moveTo(cx, cy + r)
      ..lineTo(cx + r * 0.25, cy + r * 0.25)
      ..lineTo(cx + r, cy)
      ..lineTo(cx + r * 0.25, cy - r * 0.25)
      ..lineTo(cx, cy - r)
      ..lineTo(cx - r * 0.25, cy - r * 0.25)
      ..lineTo(cx - r, cy)
      ..lineTo(cx - r * 0.25, cy + r * 0.25)
      ..closePath()
      ..strokePath();
  }

  static void _drawEightPointStar(
    PdfGraphics canvas,
    double cx,
    double cy,
    double r,
  ) {
    final s = r * 0.72;
    canvas
      ..moveTo(cx - s, cy - s)
      ..lineTo(cx + s, cy - s)
      ..lineTo(cx + s, cy + s)
      ..lineTo(cx - s, cy + s)
      ..closePath()
      ..strokePath()
      ..moveTo(cx, cy + r)
      ..lineTo(cx + r, cy)
      ..lineTo(cx, cy - r)
      ..lineTo(cx - r, cy)
      ..closePath()
      ..strokePath();
  }

  static void _drawLeaf(
    PdfGraphics canvas,
    double cx,
    double cy,
    double r,
    double angle,
  ) {
    final tipX = cx + math.cos(angle) * r;
    final tipY = cy + math.sin(angle) * r;
    final perpX = -math.sin(angle) * r * 0.45;
    final perpY = math.cos(angle) * r * 0.45;
    final midX = cx + math.cos(angle) * r * 0.5;
    final midY = cy + math.sin(angle) * r * 0.5;
    canvas
      ..moveTo(cx, cy)
      ..curveTo(midX + perpX, midY + perpY, tipX, tipY, tipX, tipY)
      ..curveTo(midX - perpX, midY - perpY, cx, cy, cx, cy)
      ..moveTo(cx, cy)
      ..lineTo(tipX, tipY)
      ..strokePath();
  }
}
