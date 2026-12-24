part of 'screen_capture_service.dart';

Future<ui.Image> _renderKeyXrayImage({
  required ui.Image baseImage,
  required Size logicalScreenSize,
  required List<VisualKeyItem> missingItems,
  List<VisualKeyItem> keyedItems = const <VisualKeyItem>[],
}) async {
  final int width = baseImage.width;
  final int height = baseImage.height;
  final double sx = logicalScreenSize.width > 0
      ? width / logicalScreenSize.width
      : 1.0;
  final double sy = logicalScreenSize.height > 0
      ? height / logicalScreenSize.height
      : 1.0;
  final double scale = math.max(1.0, (sx + sy) / 2.0);

  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  canvas.drawImage(baseImage, Offset.zero, Paint());

  Rect scaleRect(Rect r) => Rect.fromLTRB(
        r.left * sx,
        r.top * sy,
        r.right * sx,
        r.bottom * sy,
      );

  // Subtle green frames for already-keyed widgets for visual reference.
  final Paint greenFill = Paint()
    ..color = const Color(0xFF34C759).withValues(alpha: 0.08)
    ..style = PaintingStyle.fill;
  final Paint greenStroke = Paint()
    ..color = const Color(0xFF34C759).withValues(alpha: 0.72)
    ..strokeWidth = 1.4 * scale
    ..style = PaintingStyle.stroke;
  for (final VisualKeyItem item in keyedItems) {
    final RRect rr = RRect.fromRectAndRadius(
      scaleRect(item.rect),
      Radius.circular(5 * scale),
    );
    canvas
      ..drawRRect(rr, greenFill)
      ..drawRRect(rr, greenStroke);
  }

  // Prominent red frames + numbered #1, #2, ... badges for missing keys.
  final Paint redFill = Paint()
    ..color = const Color(0xFFFF3B30).withValues(alpha: 0.14)
    ..style = PaintingStyle.fill;
  final Paint redStroke = Paint()
    ..color = const Color(0xFFFF3B30)
    ..strokeWidth = 2.2 * scale
    ..style = PaintingStyle.stroke;

  for (var i = 0; i < missingItems.length; i++) {
    final VisualKeyItem item = missingItems[i];
    final Rect r = scaleRect(item.rect);
    final RRect rr = RRect.fromRectAndRadius(r, Radius.circular(5 * scale));
    canvas.drawRRect(rr, redFill);
    _drawDashedRRect(canvas, rr, redStroke, scale: scale);

    final String badgeText = '#${i + 1}';
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: badgeText,
        style: TextStyle(
          color: Colors.white,
          fontSize: 10.5 * scale,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final double padH = 5.0 * scale;
    final double padV = 2.0 * scale;
    final double bw = tp.width + padH * 2;
    final double bh = tp.height + padV * 2;
    final double left = r.left.clamp(
      4.0 * scale,
      math.max(4.0 * scale, width - bw - 4.0 * scale),
    );
    double top = r.top - bh + 2 * scale;
    if (top < 4.0 * scale) top = r.top + 2 * scale;
    top = top.clamp(
      4.0 * scale,
      math.max(4.0 * scale, height - bh - 4.0 * scale),
    );

    final RRect badgeRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, bw, bh),
      Radius.circular(5 * scale),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()..color = const Color(0xFFD93025),
    );
    tp.paint(canvas, Offset(left + padH, top + padV));
  }

  final ui.Picture picture = recorder.endRecording();
  final ui.Image merged = await picture.toImage(width, height);
  picture.dispose();
  return merged;
}

void _drawDashedRRect(
  Canvas canvas,
  RRect rrect,
  Paint paint, {
  required double scale,
}) {
  final Path path = Path()..addRRect(rrect);
  final double dashLen = 6.0 * scale;
  final double gapLen = 4.0 * scale;
  for (final ui.PathMetric metric in path.computeMetrics()) {
    var distance = 0.0;
    while (distance < metric.length) {
      final double next = math.min(distance + dashLen, metric.length);
      canvas.drawPath(metric.extractPath(distance, next), paint);
      distance += dashLen + gapLen;
    }
  }
}
