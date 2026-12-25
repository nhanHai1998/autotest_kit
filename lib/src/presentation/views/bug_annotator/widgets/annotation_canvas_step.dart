import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/widgets/annotation_canvas_controls.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/widgets/bug_context_badges.dart';

/// iOS-style full-screen dark screenshot Markup canvas with compact top
/// action bar and centered floating dark-glass tool & color dock at bottom.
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
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
              child: LayoutBuilder(
                builder: (BuildContext ctx, BoxConstraints box) {
                  final bool compact = box.maxWidth < 430;
                  return Row(
                    children: <Widget>[
                      DarkCircleIconButton(
                        tooltip: 'Đóng',
                        icon: Icons.close_rounded,
                        onPressed: submitting
                            ? null
                            : (onClose ?? () => Navigator.of(ctx).maybePop()),
                      ),
                      const SizedBox(width: 4),
                      DarkCircleIconButton(
                        tooltip: 'Hoàn tác',
                        icon: Icons.undo_rounded,
                        onPressed:
                            submitting || strokes.isEmpty ? null : onUndo,
                      ),
                      if (!compact) ...<Widget>[
                        const SizedBox(width: 4),
                        DarkCircleIconButton(
                          tooltip: 'Xóa hết nét vẽ',
                          icon: Icons.delete_outline_rounded,
                          onPressed:
                              submitting || strokes.isEmpty ? null : onClear,
                        ),
                        const SizedBox(width: 4),
                        DarkCircleIconButton(
                          tooltip: 'Bỏ ảnh',
                          icon: Icons.hide_image_outlined,
                          onPressed: submitting ? null : onSkipScreenshot,
                        ),
                      ],
                      const Spacer(),
                      Flexible(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: const Color(0xFF1C1C1E),
                            side: const BorderSide(color: Colors.white24),
                            shape: const StadiumBorder(),
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 8 : 14,
                              vertical: 7,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: submitting ? null : onContinue,
                          icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                          label: const Text(
                            'Mô tả',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF30D158),
                            foregroundColor: const Color(0xFF052E16),
                            shape: const StadiumBorder(),
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 8 : 16,
                              vertical: 7,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: submitting ? null : onQuickSend,
                          icon: submitting
                              ? const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF052E16),
                                  ),
                                )
                              : const Icon(Icons.bolt_rounded, size: 15),
                          label: Text(
                            submitting ? 'Gửi...' : 'Gửi nhanh',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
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
          IosMarkupToolDock(
            selectedTool: selectedTool,
            selectedColor: selectedColor,
            onSelectTool: onSelectTool,
            onSelectColor: onSelectColor,
            hasSafeArea: hasSafeArea,
            showSafeArea: showSafeArea,
            onToggleSafeArea: onToggleSafeArea,
          ),
        ],
      ),
    );
  }
}
