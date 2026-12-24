import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/capture/capture_src.dart';

/// Interactive drawing canvas & toolbar for annotating a captured screenshot.
class AnnotationCanvasStep extends StatelessWidget {
  const AnnotationCanvasStep({
    super.key,
    required this.image,
    required this.strokes,
    required this.activeStroke,
    required this.selectedTool,
    required this.selectedColor,
    required this.onSelectTool,
    required this.onSelectColor,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
    required this.onUndo,
    required this.onClear,
    required this.onSkipScreenshot,
    required this.onContinue,
  });

  final ui.Image image;
  final List<AnnotationStroke> strokes;
  final AnnotationStroke? activeStroke;
  final AnnotationTool selectedTool;
  final Color selectedColor;
  final ValueChanged<AnnotationTool> onSelectTool;
  final ValueChanged<Color> onSelectColor;
  final ValueChanged<Offset> onPanStart;
  final ValueChanged<Offset> onPanUpdate;
  final VoidCallback onPanEnd;
  final VoidCallback onUndo;
  final VoidCallback onClear;
  final VoidCallback onSkipScreenshot;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final double aspect = image.width / image.height;
    final List<AnnotationStroke> allStrokes = <AnnotationStroke>[
      ...strokes,
      if (activeStroke != null) activeStroke!,
    ];

    return Column(
      children: <Widget>[
        Expanded(
          child: Container(
            color: const Color(0xFF111827),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(8),
            child: AspectRatio(
              aspectRatio: aspect,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  Offset normalize(Offset local) => Offset(
                        (local.dx / box.maxWidth).clamp(0.0, 1.0),
                        (local.dy / box.maxHeight).clamp(0.0, 1.0),
                      );
                  return GestureDetector(
                    onPanStart: (DragStartDetails d) =>
                        onPanStart(normalize(d.localPosition)),
                    onPanUpdate: (DragUpdateDetails d) =>
                        onPanUpdate(normalize(d.localPosition)),
                    onPanEnd: (_) => onPanEnd(),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CustomPaint(
                        painter: _AnnotatedImagePainter(
                          image: image,
                          strokes: allStrokes,
                        ),
                        size: Size(box.maxWidth, box.maxHeight),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        Material(
          elevation: 4,
          color: Colors.white,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (final AnnotationTool t in AnnotationTool.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(t.labelVi),
                              selected: selectedTool == t,
                              onSelected: (_) => onSelectTool(t),
                            ),
                          ),
                        const SizedBox(width: 6),
                        for (final Color c in const <Color>[
                          Color(0xFFDF0000),
                          Color(0xFFF59E0B),
                          Color(0xFF2563EB),
                        ])
                          GestureDetector(
                            onTap: () => onSelectColor(c),
                            child: Container(
                              margin: const EdgeInsets.only(right: 6),
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selectedColor == c
                                      ? Colors.black
                                      : Colors.black12,
                                  width: selectedColor == c ? 2.5 : 1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints rowBox) {
                      final bool narrow = rowBox.maxWidth < 370;
                      return Row(
                        children: <Widget>[
                          IconButton(
                            tooltip: 'Hoàn tác nét vẽ',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            icon: const Icon(Icons.undo_rounded, size: 21),
                            onPressed: strokes.isEmpty ? null : onUndo,
                          ),
                          IconButton(
                            tooltip: 'Xóa hết nét vẽ',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 21,
                            ),
                            onPressed: strokes.isEmpty ? null : onClear,
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: const Size(0, 36),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: onSkipScreenshot,
                            child: const Text(
                              'Bỏ ảnh',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: narrow ? 12 : 16,
                                    vertical: 10,
                                  ),
                                ),
                                onPressed: onContinue,
                                icon: const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  narrow ? 'Mô tả lỗi' : 'Viết mô tả lỗi',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AnnotatedImagePainter extends CustomPainter {
  const _AnnotatedImagePainter({
    required this.image,
    required this.strokes,
  });

  final ui.Image image;
  final List<AnnotationStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final Rect dst = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawImageRect(image, src, dst, Paint());
    AutoTestScreenCapture.paintAnnotations(
      canvas: canvas,
      size: size,
      strokes: strokes,
    );
  }

  @override
  bool shouldRepaint(covariant _AnnotatedImagePainter oldDelegate) => true;
}
