import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Drawing tools available on the screenshot Bug Annotator canvas.
enum AnnotationTool {
  rectangle('Khung'),
  freehand('Vẽ tự do'),
  arrow('Mũi tên'),
  redact('Che mờ');

  const AnnotationTool(this.labelVi);

  final String labelVi;
}

/// One vector mark drawn by QA over the captured screenshot.
class AnnotationStroke {
  const AnnotationStroke({
    required this.tool,
    required this.points,
    required this.color,
    this.strokeWidth = 4.0,
  });

  final AnnotationTool tool;

  /// Normalized coordinates `[0.0 .. 1.0]` relative to image width/height so
  /// strokes render identically on screen and on full-resolution PNG export.
  final List<Offset> points;
  final Color color;
  final double strokeWidth;
}

/// Captures a clean screenshot of the underlying app via [RepaintBoundary]
/// (excluding the floating overlay bubble) and merges vector annotations into
/// an output PNG using pure `dart:ui`.
class AutoTestScreenCapture {
  AutoTestScreenCapture._();

  static final GlobalKey boundaryKey = GlobalKey(
    debugLabel: 'autotest_kit_capture_boundary',
  );

  /// Captures the app content beneath the overlay as a `ui.Image`.
  static Future<ui.Image?> captureImage({double pixelRatio = 2.0}) async {
    final RenderObject? ro = boundaryKey.currentContext?.findRenderObject();
    if (ro is! RenderRepaintBoundary) return null;
    if (ro.debugNeedsPaint) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    return ro.toImage(pixelRatio: pixelRatio);
  }

  /// Renders [baseImage] plus all [strokes] onto a single PNG byte array.
  static Future<Uint8List?> renderAnnotatedPng({
    required ui.Image baseImage,
    required List<AnnotationStroke> strokes,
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
    );

    final ui.Picture picture = recorder.endRecording();
    final ui.Image merged = await picture.toImage(width, height);
    final ByteData? byteData =
        await merged.toByteData(format: ui.ImageByteFormat.png);
    merged.dispose();
    picture.dispose();
    return byteData?.buffer.asUint8List();
  }

  /// Shared vector painter used by both the live interactive canvas and final
  /// PNG export so drawings look pixel-identical.
  static void paintAnnotations({
    required Canvas canvas,
    required Size size,
    required List<AnnotationStroke> strokes,
    double scaleStroke = 1.0,
  }) {
    Offset toPx(Offset norm) => Offset(norm.dx * size.width, norm.dy * size.height);

    for (final AnnotationStroke s in strokes) {
      if (s.points.isEmpty) continue;
      final double sw = s.strokeWidth * scaleStroke;

      switch (s.tool) {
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
}
