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
  List<RecordedStepModel> contextSteps = const <RecordedStepModel>[],
}) {
  final Map<String, String> screens = KeyNamingRule.inferScreens(
    contextSteps.isEmpty ? steps : contextSteps,
  );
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
    desc
      ..writeln('#${s.stepIndex} [$kind] "$label"')
      ..writeln(
        '   → Gợi ý Key: `${KeyNamingRule.suggestForStep(s, screens: screens)}` (màn ${s.route})',
      );
  }

  desc
    ..writeln()
    ..writeln('Quy tắc đặt Key:')
    ..writeln(KeyNamingRule.ruleText);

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

/// Opens the Bug Reporter pre-filled with ANY selected [steps] from Case Studio
/// or Session Review (e.g. redundant steps, wrong action, broken step) so QA
/// can send them straight to Dev / Discord without re-typing step details.
Future<void> openSelectedStepsBugReport(
  BuildContext context, {
  required List<RecordedStepModel> steps,
  String caseTitle = '',
  String caseCode = '',
}) {
  if (steps.isEmpty) return Future<void>.value();
  final Set<String> routes = steps
      .map((RecordedStepModel s) => s.route)
      .where((String r) => r.isNotEmpty)
      .toSet();
  final String route = routes.isEmpty ? '/' : routes.first;

  final StringBuffer desc = StringBuffer();
  if (caseCode.isNotEmpty || caseTitle.isNotEmpty) {
    desc.writeln(
      'Case: ${caseCode.isNotEmpty ? '[$caseCode] ' : ''}$caseTitle'.trim(),
    );
  }
  desc
    ..writeln('Màn hình: ${routes.isEmpty ? route : routes.join(', ')}')
    ..writeln('Các bước được chọn báo lỗi (${steps.length} bước):')
    ..writeln();
  for (final RecordedStepModel s in steps) {
    final String keyInfo =
        s.semanticsId.isNotEmpty ? 'Key: `${s.semanticsId}`' : 'Không có Key';
    final String valInfo =
        s.textValue.isNotEmpty ? ' · Giá trị: "${s.textValue}"' : '';
    desc
      ..writeln('#${s.stepIndex} [${s.actionType.value}] ${s.humanAction}')
      ..writeln('   → $keyInfo · Màn: ${s.route}$valInfo');
    if (s.note.isNotEmpty) {
      desc.writeln('   → Ghi chú: ${s.note}');
    }
  }

  final String subject = caseCode.isNotEmpty
      ? caseCode
      : (caseTitle.isNotEmpty ? caseTitle : route);
  final String title = steps.length == 1
      ? '[Lỗi bước #${steps.first.stepIndex}] $subject'
      : '[Lỗi ${steps.length} bước] $subject';

  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => BugAnnotatorPage(
        capturedImage: null,
        route: route,
        deviceSummary: OverlayReportHelpers.deviceSummary(context),
        initialCategory: BugCategory.other,
        initialSeverity: BugSeverity.medium,
        initialTitle: title,
        initialDescription: desc.toString().trimRight(),
        initialExpectedBehavior:
            'Ghi nhận / chạy lại đúng thao tác người dùng, không phát sinh bước thừa hoặc lỗi.',
      ),
    ),
  );
}
