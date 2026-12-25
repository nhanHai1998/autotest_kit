import 'package:flutter/material.dart';

/// Drawing tools available on the screenshot Bug Annotator canvas.
enum AnnotationTool {
  freehand('Vẽ tay'),
  textNote('Viết chữ'),
  rectangle('Khung'),
  arrow('Mũi tên'),
  redact('Che mờ');

  const AnnotationTool(this.labelVi);

  final String labelVi;
}

/// One vector mark or text note drawn by QA/Dev over the captured screenshot.
class AnnotationStroke {
  const AnnotationStroke({
    required this.tool,
    required this.points,
    required this.color,
    this.strokeWidth = 4.0,
    this.text = '',
  });

  final AnnotationTool tool;

  /// Normalized coordinates `[0.0 .. 1.0]` relative to image width/height so
  /// strokes render identically on screen and on full-resolution PNG export.
  final List<Offset> points;
  final Color color;
  final double strokeWidth;

  /// Non-empty for [AnnotationTool.textNote] callouts placed on the image.
  final String text;
}
