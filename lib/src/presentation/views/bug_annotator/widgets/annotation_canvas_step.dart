import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/widgets/bug_context_badges.dart';

/// Interactive drawing canvas & toolbar for annotating a captured screenshot.
class AnnotationCanvasStep extends StatelessWidget {
  const AnnotationCanvasStep({
    super.key,
    required this.image,
    required this.strokes,
    required this.activeStroke,
    required this.selectedTool,
    required this.selectedColor,
    required this.submitting,
    required this.onSelectTool,
    required this.onSelectColor,
    required this.onAddTextNote,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
    required this.onUndo,
    required this.onClear,
    required this.onSkipScreenshot,
    required this.onQuickSend,
    required this.onContinue,
  });

  final ui.Image image;
  final List<AnnotationStroke> strokes;
  final AnnotationStroke? activeStroke;
  final AnnotationTool selectedTool;
  final Color selectedColor;
  final bool submitting;
  final ValueChanged<AnnotationTool> onSelectTool;
  final ValueChanged<Color> onSelectColor;
  final void Function(Offset norm, String text) onAddTextNote;
  final ValueChanged<Offset> onPanStart;
  final ValueChanged<Offset> onPanUpdate;
  final VoidCallback onPanEnd;
  final VoidCallback onUndo;
  final VoidCallback onClear;
  final VoidCallback onSkipScreenshot;
  final VoidCallback onQuickSend;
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
                  final bool isTextMode =
                      selectedTool == AnnotationTool.textNote;
                  return GestureDetector(
                    onTapUp: isTextMode
                        ? (TapUpDetails d) async {
                            final Offset norm = normalize(d.localPosition);
                            final String? note =
                                await showCanvasTextNoteDialog(context);
                            if (note != null) onAddTextNote(norm, note);
                          }
                        : null,
                    onPanStart: isTextMode
                        ? null
                        : (DragStartDetails d) =>
                            onPanStart(normalize(d.localPosition)),
                    onPanUpdate: isTextMode
                        ? null
                        : (DragUpdateDetails d) =>
                            onPanUpdate(normalize(d.localPosition)),
                    onPanEnd: isTextMode ? null : (_) => onPanEnd(),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CustomPaint(
                        painter: AnnotatedScreenshotPainter(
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
                      final bool narrow = rowBox.maxWidth < 410;
                      return Row(
                        children: <Widget>[
                          IconButton(
                            tooltip: 'Hoàn tác nét vẽ',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 34,
                            ),
                            icon: const Icon(Icons.undo_rounded, size: 20),
                            onPressed: strokes.isEmpty ? null : onUndo,
                          ),
                          IconButton(
                            tooltip: 'Xóa hết nét vẽ',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 34,
                            ),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                            ),
                            onPressed: strokes.isEmpty ? null : onClear,
                          ),
                          if (narrow)
                            IconButton(
                              tooltip: 'Bỏ ảnh',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 34,
                              ),
                              icon: const Icon(
                                Icons.hide_image_outlined,
                                size: 20,
                              ),
                              onPressed: submitting ? null : onSkipScreenshot,
                            )
                          else
                            TextButton(
                              style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                minimumSize: const Size(0, 36),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: submitting ? null : onSkipScreenshot,
                              child: const Text('Bỏ ảnh', maxLines: 1),
                            ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(
                                  horizontal: narrow ? 6 : 12,
                                  vertical: 9,
                                ),
                                minimumSize: const Size(0, 36),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: submitting ? null : onContinue,
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                              ),
                              label: Text(
                                narrow ? 'Mô tả' : 'Viết mô tả',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A),
                                padding: EdgeInsets.symmetric(
                                  horizontal: narrow ? 6 : 12,
                                  vertical: 9,
                                ),
                                minimumSize: const Size(0, 36),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: submitting ? null : onQuickSend,
                              icon: submitting
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.bolt_rounded, size: 16),
                              label: Text(
                                submitting ? 'Đang gửi...' : 'Gửi nhanh',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
