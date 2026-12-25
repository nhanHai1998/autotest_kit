import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'annotation_models.dart';

export 'annotation_models.dart';

part 'screen_capture_xray.dart';

/// Captures a clean screenshot of the underlying app via [RepaintBoundary]
/// (excluding the floating overlay bubble) and merges vector annotations into
/// an output PNG using pure `dart:ui`.
class AutoTestScreenCapture {
  AutoTestScreenCapture._();

  static final GlobalKey boundaryKey = GlobalKey(
    debugLabel: 'autotest_kit_capture_boundary',
  );

  /// Captures the app content beneath the overlay as a `ui.Image`.
  /// Returns `null` (never throws) if the boundary is unavailable or mid-paint.
  static Future<ui.Image?> captureImage({double pixelRatio = 2.0}) async {
    try {
      final RenderObject? ro = boundaryKey.currentContext?.findRenderObject();
      if (ro is! RenderRepaintBoundary) return null;
      // Never read `ro.debugNeedsPaint` in Release/Profile: Flutter's getter
      // relies on `assert(...)` and throws `LateInitializationError` in Release.
      if (kDebugMode && ro.debugNeedsPaint) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      if (!ro.attached || ro.size.isEmpty) return null;
      try {
        return await ro.toImage(pixelRatio: pixelRatio);
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        if (!ro.attached || ro.size.isEmpty) return null;
        return await ro.toImage(pixelRatio: pixelRatio);
      }
    } catch (e) {
      debugPrint('[AUTOTEST] captureImage failed: $e');
      return null;
    }
  }

  /// Renders [baseImage] plus all [strokes] onto a single PNG byte array.
  static Future<Uint8List?> renderAnnotatedPng({
    required ui.Image baseImage,
    required List<AnnotationStroke> strokes,
    SafeAreaOverlaySpec? safeAreaOverlay,
  }) async {
    final int width = baseImage.width;
    final int height = baseImage.height;
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);

    canvas.drawImage(baseImage, Offset.zero, Paint());
    paintAnnotations(
      canvas: canvas,
      size: Size(width.toDouble(), height.toDouble()),
      strokes: strokes,
      scaleStroke: math.max(1.0, width / 400.0),
      safeAreaOverlay: safeAreaOverlay,
    );

    final ui.Picture picture = recorder.endRecording();
    final ui.Image merged = await picture.toImage(width, height);
    final ByteData? byteData =
        await merged.toByteData(format: ui.ImageByteFormat.png);
    merged.dispose();
    picture.dispose();
    return byteData?.buffer.asUint8List();
  }

  /// Composites numbered red dashed boxes (`#1`, `#2`, ...) for missing-key
  /// widgets (and subtle green outlines for keyed widgets) directly onto
  /// [baseImage], returning a crisp `ui.Image` ready for Bug Annotator / Discord
  /// / Jira reporting so Dev sees exact missing-key locations on the UI.
  static Future<ui.Image> renderKeyXrayImage({
    required ui.Image baseImage,
    required Size logicalScreenSize,
    required List<VisualKeyItem> missingItems,
    List<VisualKeyItem> keyedItems = const <VisualKeyItem>[],
  }) {
    return _renderKeyXrayImage(
      baseImage: baseImage,
      logicalScreenSize: logicalScreenSize,
      missingItems: missingItems,
      keyedItems: keyedItems,
    );
  }

  /// Shared vector painter used by both the live interactive canvas and final
  /// PNG export so drawings look pixel-identical.
  static void paintAnnotations({
    required Canvas canvas,
    required Size size,
    required List<AnnotationStroke> strokes,
    double scaleStroke = 1.0,
    SafeAreaOverlaySpec? safeAreaOverlay,
  }) {
    if (safeAreaOverlay != null && safeAreaOverlay.hasAny) {
      _paintSafeAreaOverlay(
        canvas: canvas,
        size: size,
        spec: safeAreaOverlay,
        scale: scaleStroke,
      );
    }
    Offset toPx(Offset norm) =>
        Offset(norm.dx * size.width, norm.dy * size.height);

    for (final AnnotationStroke s in strokes) {
      if (s.points.isEmpty) continue;
      final double sw = s.strokeWidth * scaleStroke;

      switch (s.tool) {
        case AnnotationTool.textNote:
          if (s.text.trim().isEmpty) continue;
          final Offset anchor = toPx(s.points.first);
          final double fontSize = 13.5 * scaleStroke;
          final double padH = 8.0 * scaleStroke;
          final double padV = 4.5 * scaleStroke;
          final TextPainter tp = TextPainter(
            text: TextSpan(
              text: s.text.trim(),
              style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 3,
          )..layout(maxWidth: math.max(80.0, size.width * 0.65));
          final double boxW = tp.width + padH * 2;
          final double boxH = tp.height + padV * 2;
          final double left = (anchor.dx - boxW / 2)
              .clamp(4.0, math.max(4.0, size.width - boxW - 4.0));
          final double top = (anchor.dy - boxH / 2)
              .clamp(4.0, math.max(4.0, size.height - boxH - 4.0));
          final RRect pill = RRect.fromRectAndRadius(
            Rect.fromLTWH(left, top, boxW, boxH),
            Radius.circular(7.0 * scaleStroke),
          );
          canvas.drawRRect(
            pill,
            Paint()..color = s.color.withValues(alpha: 0.92),
          );
          canvas.drawRRect(
            pill,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.85)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5 * scaleStroke,
          );
          tp.paint(canvas, Offset(left + padH, top + padV));

        case AnnotationTool.rectangle:
          if (s.points.length < 2) continue;
          final Rect rect = Rect.fromPoints(
            toPx(s.points.first),
            toPx(s.points.last),
          );
          final Paint fill = Paint()
            ..color = s.color.withValues(alpha: 0.10)
            ..style = PaintingStyle.fill;
          final Paint border = Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = sw
            ..strokeJoin = StrokeJoin.round;
          canvas
            ..drawRect(rect, fill)
            ..drawRect(rect, border);

        case AnnotationTool.redact:
          if (s.points.length < 2) continue;
          final Rect rect = Rect.fromPoints(
            toPx(s.points.first),
            toPx(s.points.last),
          );
          final Paint black = Paint()
            ..color = const Color(0xFF111827)
            ..style = PaintingStyle.fill;
          canvas.drawRect(rect, black);

        case AnnotationTool.freehand:
          final Paint paint = Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = sw
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round;
          final Path path = Path();
          final Offset first = toPx(s.points.first);
          path.moveTo(first.dx, first.dy);
          for (var i = 1; i < s.points.length; i++) {
            final Offset pt = toPx(s.points[i]);
            path.lineTo(pt.dx, pt.dy);
          }
          canvas.drawPath(path, paint);

        case AnnotationTool.arrow:
          if (s.points.length < 2) continue;
          final Offset start = toPx(s.points.first);
          final Offset end = toPx(s.points.last);
          final Paint paint = Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = sw
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(start, end, paint);

          final double angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
          final double headLen = 14.0 * scaleStroke;
          const double spread = 0.5;
          final Offset p1 = Offset(
            end.dx - headLen * math.cos(angle - spread),
            end.dy - headLen * math.sin(angle - spread),
          );
          final Offset p2 = Offset(
            end.dx - headLen * math.cos(angle + spread),
            end.dy - headLen * math.sin(angle + spread),
          );
          canvas
            ..drawLine(end, p1, paint)
            ..drawLine(end, p2, paint);
      }
    }
  }

  static void _paintSafeAreaOverlay({
    required Canvas canvas,
    required Size size,
    required SafeAreaOverlaySpec spec,
    required double scale,
  }) {
    final Paint tint = Paint()..color = const Color(0x55EF4444);
    final Paint dash = Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = 1.6 * scale;
    void drawBand(Rect r, double lineY, String label) {
      canvas.drawRect(r, tint);
      final double step = 8.0 * scale;
      for (double x = 0; x < size.width; x += step * 2) {
        canvas.drawLine(
          Offset(x, lineY),
          Offset(math.min(x + step, size.width), lineY),
          dash,
        );
      }
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: Colors.white,
            fontSize: 10.5 * scale,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width - 16 * scale);
      final double px = 6 * scale;
      final double py = 2 * scale;
      final RRect pill = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          (size.width - tp.width) / 2 - px,
          r.top + math.max(2 * scale, (r.height - tp.height) / 2) - py,
          tp.width + px * 2,
          tp.height + py * 2,
        ),
        Radius.circular(4 * scale),
      );
      canvas.drawRRect(pill, Paint()..color = const Color(0xDDDC2626));
      tp.paint(canvas, Offset(pill.left + px, pill.top + py));
    }

    if (spec.topFraction > 0) {
      final double h = size.height * spec.topFraction;
      drawBand(Rect.fromLTWH(0, 0, size.width, h), h, 'Status Bar / Pin (${spec.topDp}dp)');
    }
    if (spec.bottomFraction > 0) {
      final double h = size.height * spec.bottomFraction;
      final double y = size.height - h;
      drawBand(Rect.fromLTWH(0, y, size.width, h), y, 'Nav / Home Bar (${spec.bottomDp}dp)');
    }
  }
}
