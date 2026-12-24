import 'package:flutter/material.dart';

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
