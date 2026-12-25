import 'dart:ui' as ui;

import 'package:autotest_kit/src/capture/annotation_models.dart';
import 'package:autotest_kit/src/models/recorded_bug_model.dart';

/// In-memory unsent bug report draft preserved when QA/Dev exits
/// `BugAnnotatorPage` (e.g. to inspect APIs or re-check the app screen)
/// and reopens it before submitting.
class BugReportDraftModel {
  const BugReportDraftModel({
    required this.route,
    required this.title,
    required this.description,
    required this.expectedBehavior,
    required this.category,
    required this.severity,
    required this.capturedImage,
    required this.includeScreenshot,
    required this.strokes,
    required this.selectedApiSeqs,
    required this.highlightedFields,
    required this.step,
  });

  final String route;
  final String title;
  final String description;
  final String expectedBehavior;
  final BugCategory category;
  final BugSeverity severity;
  final ui.Image? capturedImage;
  final bool includeScreenshot;
  final List<AnnotationStroke> strokes;
  final Set<int> selectedApiSeqs;
  final List<HighlightedFieldModel> highlightedFields;
  final int step;

  /// True when the user has entered or drawn anything worth preserving.
  bool get hasContent =>
      title.trim().isNotEmpty ||
      description.trim().isNotEmpty ||
      expectedBehavior.trim().isNotEmpty ||
      strokes.isNotEmpty ||
      selectedApiSeqs.isNotEmpty ||
      highlightedFields.isNotEmpty;
}
