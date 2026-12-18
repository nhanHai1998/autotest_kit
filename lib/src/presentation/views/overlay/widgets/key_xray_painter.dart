import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Paints green (keyed) & red dashed (missing-key) bounding boxes and
/// collision-avoided tag pills over the live host screen for Key X-Ray mode.
class KeyXrayPainter extends CustomPainter {
  const KeyXrayPainter({
    required this.items,
    required this.selected,
    required this.topSafeInset,
  });

  final List<VisualKeyItem> items;
  final VisualKeyItem? selected;
  final double topSafeInset;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Colors.black.withValues(alpha: 0.14),
    );

    final List<Rect> placedTags = <Rect>[];

    for (final VisualKeyItem item in items) {
      if (item == selected) continue;
      _paintBox(canvas: canvas, item: item, isSelected: false);
    }
    if (selected != null && items.contains(selected)) {
      _paintBox(canvas: canvas, item: selected!, isSelected: true);
    }

    if (selected != null && items.contains(selected)) {
      _paintTag(
        canvas: canvas,
        size: size,
        item: selected!,
        placedTags: placedTags,
        forceDraw: true,
        isSelected: true,
      );
    }
    for (final VisualKeyItem item in items) {
      if (item == selected) continue;
      _paintTag(
        canvas: canvas,
        size: size,
        item: item,
        placedTags: placedTags,
        forceDraw: false,
        isSelected: false,
      );
    }
  }

  void _paintBox({
    required Canvas canvas,
    required VisualKeyItem item,
    required bool isSelected,
  }) {
    final Rect r = item.rect;
    final RRect rr = RRect.fromRectAndRadius(r, const Radius.circular(6));
    final Color color =
        item.hasKey ? AutoTestColors.success : AutoTestColors.danger;

    final Paint fillPaint = Paint()
      ..color = color.withValues(
        alpha: isSelected
            ? 0.26
            : (item.hasKey ? 0.10 : (item.isInteractive ? 0.13 : 0.07)),
      )
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rr, fillPaint);

    if (item.hasKey || isSelected) {
      final Paint strokePaint = Paint()
        ..color = isSelected ? const Color(0xFF0A84FF) : color
        ..strokeWidth = isSelected ? 2.6 : 1.6
        ..style = PaintingStyle.stroke;
      canvas.drawRRect(rr, strokePaint);
    } else {
      _drawDashedRRect(
        canvas: canvas,
        rrect: rr,
        paint: Paint()
          ..color = color
          ..strokeWidth = (item.isInteractive || item.isDynamicValue) ? 1.8 : 1.3
          ..style = PaintingStyle.stroke,
      );
    }
  }

  void _drawDashedRRect({
    required Canvas canvas,
    required RRect rrect,
    required Paint paint,
  }) {
    final Path path = Path()..addRRect(rrect);
    const double dashLen = 5.0;
    const double gapLen = 3.5;
    for (final ui.PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final double next = math.min(distance + dashLen, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLen + gapLen;
      }
    }
  }

  void _paintTag({
    required Canvas canvas,
    required Size size,
    required VisualKeyItem item,
    required List<Rect> placedTags,
    required bool forceDraw,
    required bool isSelected,
  }) {
    final String rawTag = item.hasKey
        ? _shortenId(item.identifier)
        : (item.isTextField
            ? 'Thiếu Key · Ô nhập'
            : (item.isInteractive
                ? 'Thiếu Key'
                : (item.isDynamicValue
                    ? 'Thiếu Key · Kết quả'
                    : 'Chưa có Key')));

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: rawTag,
        style: TextStyle(
          color: Colors.white,
          fontSize: isSelected ? 10.5 : 9.2,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: math.min(size.width * 0.65, 220));

    const double padH = 5.0;
    const double padV = 2.0;
    final double tagW = tp.width + padH * 2;
    final double tagH = tp.height + padV * 2;

    final double left =
        item.rect.left.clamp(4.0, math.max(4.0, size.width - tagW - 4));
    double top = item.rect.top - tagH + 2;
    if (top < topSafeInset) {
      top = item.rect.top + 2;
    }
    top = top.clamp(4.0, math.max(4.0, size.height - tagH - 4));

    Rect candidate = Rect.fromLTWH(left, top, tagW, tagH);
    if (!forceDraw) {
      final bool overlaps = placedTags.any(
        (Rect other) => other.inflate(1.5).overlaps(candidate),
      );
      if (overlaps) {
        final double altTop = (item.rect.bottom - tagH - 2).clamp(
          4.0,
          math.max(4.0, size.height - tagH - 4),
        );
        final Rect alt = Rect.fromLTWH(left, altTop, tagW, tagH);
        if (placedTags.any((Rect other) => other.inflate(1.5).overlaps(alt))) {
          return;
        }
        candidate = alt;
      }
    }

    placedTags.add(candidate);
    final Color bg = isSelected
        ? AutoTestColors.primary
        : (item.hasKey
            ? const Color(0xFF1E8E3E)
            : const Color(0xFFD93025));

    canvas.drawRRect(
      RRect.fromRectAndRadius(candidate, const Radius.circular(5)),
      Paint()..color = bg.withValues(alpha: 0.94),
    );
    tp.paint(canvas, Offset(candidate.left + padH, candidate.top + padV));
  }

  String _shortenId(String id) {
    if (id.length <= 22) return id;
    return '…${id.substring(id.length - 20)}';
  }

  @override
  bool shouldRepaint(covariant KeyXrayPainter oldDelegate) {
    return oldDelegate.items != items || oldDelegate.selected != selected;
  }
}
