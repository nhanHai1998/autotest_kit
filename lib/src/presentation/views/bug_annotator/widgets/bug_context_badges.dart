import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/controllers/bug_annotator_controller.dart';
import 'annotation_canvas_step.dart';

/// Full-screen dark canvas step scaffold for circling bugs on the screenshot.
class BugAnnotationCanvasScaffold extends StatelessWidget {
  const BugAnnotationCanvasScaffold({
    super.key,
    required this.image,
    required this.controller,
  });

  final ui.Image image;
  final BugAnnotatorController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AutoTestColors.darkGlass,
      appBar: AppBar(
        backgroundColor: AutoTestColors.darkGlass,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Khoanh vùng lỗi trên ảnh',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: AnnotationCanvasStep(
        image: image,
        strokes: controller.strokes,
        activeStroke: controller.activeStroke,
        selectedTool: controller.tool,
        selectedColor: controller.color,
        onSelectTool: controller.selectTool,
        onSelectColor: controller.selectColor,
        onPanStart: controller.startStroke,
        onPanUpdate: controller.updateStroke,
        onPanEnd: controller.endStroke,
        onUndo: controller.undoStroke,
        onClear: controller.clearStrokes,
        onSkipScreenshot: () =>
            controller.proceedToForm(includeScreenshot: false),
        onContinue: () => controller.proceedToForm(includeScreenshot: true),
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
