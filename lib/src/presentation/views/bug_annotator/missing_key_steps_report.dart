import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/views/overlay/overlay_report_helpers.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'bug_annotator_page.dart';

/// Helpers to pick recorded steps that lack a Semantics Key and send exactly
/// those to the Dev as a pre-filled "Thiếu Key" bug report.
extension MissingKeySteps on List<RecordedStepModel> {
  /// Indices of steps that should carry a Key but do not.
  Set<int> get missingKeyIndices => <int>{
        for (var i = 0; i < length; i++)
          if (this[i].expectsWidgetKey && !this[i].hasKey) i,
      };
}

/// Opens the Bug Reporter pre-filled with the Key-less [steps] (one line per
/// step with a suggested Key) so the Dev knows exactly which widgets to wrap.
Future<void> openMissingKeyReport(
  BuildContext context, {
  required List<RecordedStepModel> steps,
  String caseTitle = '',
}) {
  final List<RecordedStepModel> missing = steps
      .where((RecordedStepModel s) => s.expectsWidgetKey && !s.hasKey)
      .toList();
  final Set<String> routes = missing
      .map((RecordedStepModel s) => s.route)
      .where((String r) => r.isNotEmpty)
      .toSet();
  final String route = routes.isEmpty ? '/' : routes.first;

  final StringBuffer desc = StringBuffer();
  if (caseTitle.isNotEmpty) desc.writeln('Case: $caseTitle');
  desc
    ..writeln('Màn hình: ${routes.isEmpty ? route : routes.join(', ')}')
    ..writeln('${missing.length} bước thao tác trên phần tử THIẾU KEY:')
    ..writeln();
  for (final RecordedStepModel s in missing) {
    final String kind = switch (s.actionType) {
      RecordedActionType.input => 'Ô nhập',
      RecordedActionType.tap => 'Nút bấm',
      _ => 'Phần tử',
    };
    final String label = s.fallbackLabel.isNotEmpty
        ? s.fallbackLabel
        : (s.textValue.isNotEmpty ? s.textValue : '(không có chữ)');
    final String head = VisualKeyItem.slugify(s.route);
    final String prefix = s.actionType == RecordedActionType.input
        ? 'input'
        : (s.actionType == RecordedActionType.tap ? 'tap' : 'text');
    final String tail = VisualKeyItem.slugify(label);
    desc
      ..writeln('#${s.stepIndex} [$kind] "$label"')
      ..writeln(
        '   → Gợi ý Key: `${head.isEmpty ? 'screen' : head}_${prefix}_'
        '${tail.isEmpty ? 'item' : tail}` (màn ${s.route})',
      );
  }

  final String title = missing.length == 1
      ? '[Thiếu Key] $route — "${missing.first.fallbackLabel}"'
      : '[Thiếu Key] $route thiếu ${missing.length} Key UI';

  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => BugAnnotatorPage(
        capturedImage: null,
        route: route,
        deviceSummary: OverlayReportHelpers.deviceSummary(context),
        initialCategory: BugCategory.missingTestId,
        initialSeverity: BugSeverity.medium,
        initialTitle: title,
        initialDescription: desc.toString().trimRight(),
        initialExpectedBehavior:
            'Gắn Semantics / AutoTestKey cho các phần tử trên để autotest nhận diện chính xác.',
      ),
    ),
  );
}
