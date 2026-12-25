import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Sends a notification + updated artifacts (`.json`, `.yaml`, `.csv`, `.md`)
/// to all enabled remote channels (e.g. Discord) whenever QA edits an existing
/// test case (local or pre-bundled/Git) so Dev knows to update the repo YAML.
Future<String> notifyDevCaseUpdated({
  required SavedTestCaseModel updated,
  required SavedTestCaseModel original,
  String deviceSummary = '',
}) async {
  final AutoTestRuntimeSettings settings = AutoTestKit.settings;
  final List<ReportChannelModel> channels = settings.channels
      .where((ReportChannelModel c) => c.isValid && c.enabledByDefault)
      .toList();
  if (channels.isEmpty) {
    return '⚠️ Đã lưu trên máy, nhưng chưa bật kênh Discord nào trong Kết nối để báo Dev cập nhật.';
  }

  final String nowIso = DateTime.now().toIso8601String();
  final String originLabel = (original.isFromGit || original.isBundled)
      ? 'Case có sẵn (Git / Bundled: ${original.sourcePath.isNotEmpty ? original.sourcePath : original.groupName})'
      : 'Case trên máy';
  final List<String> changes = <String>[
    '🔄 CẬP NHẬT TEST CASE — Dev vui lòng cập nhật lại YAML trên repo:',
    '- Nguồn gốc: $originLabel',
    if (original.title != updated.title)
      '- Đổi tên: "${original.title}" → "${updated.title}"',
    if (original.caseCode != updated.caseCode)
      '- Đổi mã TC: "${original.caseCode}" → "${updated.caseCode}"',
    if (original.groupName != updated.groupName)
      '- Đổi nhóm: "${original.groupName}" → "${updated.groupName}"',
    if (original.expectedResult != updated.expectedResult)
      '- Đổi kết quả mong đợi: "${original.expectedResult}" → "${updated.expectedResult}"',
    '- Số bước: ${original.steps.length} → ${updated.steps.length} bước',
    ..._summarizeStepDiff(original.steps, updated.steps),
  ];

  final RecordedSessionModel session = RecordedSessionModel(
    caseCode: updated.caseCode.isNotEmpty ? updated.caseCode : updated.id,
    suiteName: updated.groupName.isNotEmpty ? updated.groupName : 'updated_case',
    expectedResult: updated.expectedResult,
    isBaseline: false,
    sessionName: '[Cập nhật] ${updated.title}',
    appId: AutoTestKit.config.appId,
    appName: AutoTestKit.config.appName,
    environment: AutoTestKit.config.environment,
    startedAtIso: nowIso,
    endedAtIso: nowIso,
    testerName: settings.testerName.isNotEmpty ? settings.testerName : 'QA',
    appVersion: AutoTestKit.config.appVersion,
    deviceSummary: deviceSummary.isNotEmpty ? deviceSummary : 'In-App Case Studio',
    notes: changes.join('\n'),
    steps: updated.steps,
  );

  final String draftYaml = DraftYamlBuilder.build(
    appId: AutoTestKit.config.appId,
    steps: updated.steps,
  );
  final AutoTestReportBundle bundle = AutoTestReportBundle(
    kind: AutoTestReportKind.recordedFlow,
    session: session,
    draftYaml: draftYaml,
    excelStepsCsv: SessionArtifactsBuilder.buildExcelCsv(session),
    aiPromptMarkdown: SessionArtifactsBuilder.buildAiPrompt(
      session,
      examples: AutoTestKit.config.aiPromptExamples,
    ),
    screenMapsJson: SessionArtifactsBuilder.buildScreenMapsJson(session),
    settings: settings,
  );

  final List<AutoTestReportResult> results =
      await AutoTestKit.reporterHub.dispatchToChannels(
    bundle: bundle,
    channels: channels,
    sendLocal: false,
  );
  final int okCount = results.where((AutoTestReportResult r) => r.success).length;
  if (okCount > 0) {
    return '📨 Đã gửi bản cập nhật lên $okCount kênh Discord để Dev đồng bộ YAML!';
  }
  final String err = results.isNotEmpty ? results.first.message : 'Lỗi kết nối';
  return '⚠️ Đã lưu trên máy, nhưng gửi báo Dev thất bại: $err';
}

List<String> _summarizeStepDiff(
  List<RecordedStepModel> before,
  List<RecordedStepModel> after,
) {
  final List<String> lines = <String>[];
  final int maxLen = before.length > after.length ? before.length : after.length;
  for (var i = 0; i < maxLen && lines.length < 10; i++) {
    if (i >= before.length) {
      lines.add('  + Thêm bước #${i + 1}: ${after[i].humanAction}');
    } else if (i >= after.length) {
      lines.add('  - Xoá bước #${i + 1}: ${before[i].humanAction}');
    } else if (before[i].actionType != after[i].actionType ||
        before[i].semanticsId != after[i].semanticsId ||
        before[i].textValue != after[i].textValue ||
        before[i].expectedValue != after[i].expectedValue) {
      lines.add(
        '  ~ Sửa bước #${i + 1}: ${before[i].humanAction} → ${after[i].humanAction}',
      );
    }
  }
  return lines;
}
