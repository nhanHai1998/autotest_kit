import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/controllers/bug_annotator_controller.dart';
import 'annotation_canvas_step.dart';

/// Full-screen iOS-style dark screenshot markup scaffold (no heavy Material
/// AppBar — top capsule controls + floating bottom tool dock live inside
/// [AnnotationCanvasStep]).
class BugAnnotationCanvasScaffold extends StatelessWidget {
  const BugAnnotationCanvasScaffold({
    super.key,
    required this.image,
    required this.controller,
    required this.onQuickSend,
  });

  final ui.Image image;
  final BugAnnotatorController controller;
  final VoidCallback onQuickSend;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF090C12),
        body: AnnotationCanvasStep(
          image: image,
          strokes: controller.strokes,
          activeStroke: controller.activeStroke,
          selectedTool: controller.tool,
          selectedColor: controller.color,
          submitting: controller.submitting,
          onClose: () => Navigator.of(context).pop(false),
          onSelectTool: controller.selectTool,
          onSelectColor: controller.selectColor,
          onAddTextNote: (Offset norm, String text) =>
              controller.addTextNote(norm: norm, text: text),
          onPanStart: controller.startStroke,
          onPanUpdate: controller.updateStroke,
          onPanEnd: controller.endStroke,
          onUndo: controller.undoStroke,
          onClear: controller.clearStrokes,
          onSkipScreenshot: () =>
              controller.proceedToForm(includeScreenshot: false),
          onQuickSend: onQuickSend,
          onContinue: () => controller.proceedToForm(includeScreenshot: true),
          safeAreaOverlay: controller.activeSafeAreaOverlay,
          hasSafeArea: controller.safeAreaOverlay?.hasAny ?? false,
          showSafeArea: controller.showSafeAreaOverlay,
          onToggleSafeArea: controller.toggleSafeAreaOverlay,
        ),
      ),
    );
  }
}

/// Summary badges showing route, recorded step count, screenshot strokes & errors.
class BugContextBadgesRow extends StatelessWidget {
  const BugContextBadgesRow({
    super.key,
    required this.route,
    required this.recordedStepCount,
    required this.hasScreenshot,
    required this.strokeCount,
    required this.flutterErrorCount,
  });

  final String route;
  final int recordedStepCount;
  final bool hasScreenshot;
  final int strokeCount;
  final int flutterErrorCount;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        AutoTestBadge(
          label: route,
          color: AutoTestColors.primary,
          backgroundColor: AutoTestColors.primarySoft,
          icon: Icons.route_rounded,
        ),
        AutoTestBadge(
          label: '$recordedStepCount bước tái hiện',
          color: AutoTestColors.inkSecondary,
          backgroundColor: AutoTestColors.surface,
          icon: Icons.touch_app_rounded,
        ),
        if (hasScreenshot)
          AutoTestBadge(
            label: 'Ảnh khoanh ($strokeCount nét)',
            color: AutoTestColors.success,
            backgroundColor: AutoTestColors.successSoft,
            icon: Icons.image_rounded,
          ),
        if (flutterErrorCount > 0)
          AutoTestBadge(
            label: '$flutterErrorCount lỗi Flutter UI',
            color: AutoTestColors.danger,
            backgroundColor: AutoTestColors.dangerSoft,
            icon: Icons.warning_amber_rounded,
          ),
      ],
    );
  }
}

/// Compact modal dialog asking QA/Dev for a short text note to stamp directly
/// onto the annotated screenshot at the tapped position.
Future<String?> showCanvasTextNoteDialog(BuildContext context) async {
  final TextEditingController ctrl = TextEditingController();
  final String? text = await showDialog<String>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: const Text(
        'Viết ghi chú lên ảnh',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLines: 2,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          hintText: 'VD: Lệch nút lưu, sai tổng tiền...',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        onSubmitted: (String v) => Navigator.of(ctx).pop(v.trim()),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          child: const Text('Gắn lên ảnh'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (text == null || text.isEmpty) return null;
  return text;
}

/// Paints the captured screenshot and all vector/text annotations on top.
class AnnotatedScreenshotPainter extends CustomPainter {
  const AnnotatedScreenshotPainter({
    required this.image,
    required this.strokes,
    this.safeAreaOverlay,
  });

  final ui.Image image;
  final List<AnnotationStroke> strokes;
  final SafeAreaOverlaySpec? safeAreaOverlay;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.drawImageRect(
      image,
      src,
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint(),
    );
    AutoTestScreenCapture.paintAnnotations(
      canvas: canvas,
      size: size,
      strokes: strokes,
      safeAreaOverlay: safeAreaOverlay,
    );
  }

  @override
  bool shouldRepaint(covariant AnnotatedScreenshotPainter oldDelegate) => true;
}

/// Compact banner shown at top of BugAnnotatorPage when an unsent draft was
/// restored after exiting to inspect APIs or re-check the screen.
class BugDraftRestoredBanner extends StatelessWidget {
  const BugDraftRestoredBanner({super.key, required this.onDiscard});

  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AutoTestColors.primarySoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AutoTestColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.restore_rounded, size: 17, color: AutoTestColors.primary),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Đã giữ lại nháp báo lỗi trước đó (và gộp API vừa ghim).',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AutoTestColors.ink),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: onDiscard,
            child: const Text('Xóa nháp', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
