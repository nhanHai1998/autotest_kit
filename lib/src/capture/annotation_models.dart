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

/// Normalized system inset zones (Status Bar / Notch / Nav Bar) painted onto
/// the Markup canvas & exported PNG when toggled ON so Dev can clearly see
/// where Android/iOS system bars overlap the app UI.
class SafeAreaOverlaySpec {
  const SafeAreaOverlaySpec({
    required this.topFraction,
    required this.bottomFraction,
    required this.topDp,
    required this.bottomDp,
  });

  factory SafeAreaOverlaySpec.fromInsets({
    required EdgeInsets viewPadding,
    required Size screenSize,
  }) {
    final double h = screenSize.height > 0 ? screenSize.height : 1.0;
    return SafeAreaOverlaySpec(
      topFraction: (viewPadding.top / h).clamp(0.0, 0.25),
      bottomFraction: (viewPadding.bottom / h).clamp(0.0, 0.25),
      topDp: viewPadding.top.round(),
      bottomDp: viewPadding.bottom.round(),
    );
  }

  final double topFraction;
  final double bottomFraction;
  final int topDp;
  final int bottomDp;

  bool get hasAny => topFraction > 0 || bottomFraction > 0;
}
