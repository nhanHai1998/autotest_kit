import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/widgets/annotation_canvas_controls.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/widgets/bug_context_badges.dart';

/// iOS-style full-screen dark screenshot Markup canvas with minimal top bar
/// and bottom thumb-level tool dock + action buttons (`Mô tả` & `Gửi nhanh`).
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
    this.onClose,
    this.safeAreaOverlay,
    this.hasSafeArea = false,
    this.showSafeArea = false,
    this.onToggleSafeArea,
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
  final VoidCallback? onClose;
  final SafeAreaOverlaySpec? safeAreaOverlay;
  final bool hasSafeArea;
  final bool showSafeArea;
  final VoidCallback? onToggleSafeArea;

  @override
  Widget build(BuildContext context) {
    final double aspect = image.width / image.height;
    final List<AnnotationStroke> allStrokes = <AnnotationStroke>[
      ...strokes,
      if (activeStroke != null) activeStroke!,
    ];

    return Container(
      color: const Color(0xFF090C12),
      child: Column(
        children: <Widget>[
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: Row(
                children: <Widget>[
                  DarkCircleIconButton(
                    tooltip: 'Đóng',
                    icon: Icons.close_rounded,
                    onPressed: submitting
                        ? null
                        : (onClose ?? () => Navigator.of(context).maybePop()),
                  ),
                  const Spacer(),
                  DarkCircleIconButton(
                    tooltip: 'Hoàn tác',
                    icon: Icons.undo_rounded,
                    onPressed: submitting || strokes.isEmpty ? null : onUndo,
                  ),
                  const SizedBox(width: 6),
                  DarkCircleIconButton(
                    tooltip: 'Xóa hết nét vẽ',
                    icon: Icons.delete_outline_rounded,
                    onPressed: submitting || strokes.isEmpty ? null : onClear,
                  ),
                  const SizedBox(width: 6),
                  DarkCircleIconButton(
                    tooltip: 'Bỏ ảnh',
                    icon: Icons.hide_image_outlined,
                    onPressed: submitting ? null : onSkipScreenshot,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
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
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white12),
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Colors.black54,
                                blurRadius: 20,
                                offset: Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: CustomPaint(
                              painter: AnnotatedScreenshotPainter(
                                image: image,
                                strokes: allStrokes,
                                safeAreaOverlay: safeAreaOverlay,
                              ),
                              size: Size(box.maxWidth, box.maxHeight),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (BuildContext ctx, BoxConstraints box) {
                final bool wide = box.maxWidth >= 820;
                final Widget dock = IosMarkupToolDock(
                  selectedTool: selectedTool,
                  selectedColor: selectedColor,
                  onSelectTool: onSelectTool,
                  onSelectColor: onSelectColor,
                  hasSafeArea: hasSafeArea,
                  showSafeArea: showSafeArea,
                  onToggleSafeArea: onToggleSafeArea,
                );
                if (wide) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                    child: Row(
                      children: <Widget>[
                        Expanded(child: Align(alignment: Alignment.centerLeft, child: dock)),
                        const SizedBox(width: 12),
                        IosMarkupActionButtons(
                          submitting: submitting,
                          expandButtons: false,
                          onContinue: onContinue,
                          onQuickSend: onQuickSend,
                        ),
                      ],
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      dock,
                      const SizedBox(height: 8),
                      IosMarkupActionButtons(
                        submitting: submitting,
                        expandButtons: true,
                        onContinue: onContinue,
                        onQuickSend: onQuickSend,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
