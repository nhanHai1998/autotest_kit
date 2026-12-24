import 'dart:typed_data';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'custom_webhook_reporter.dart';

part 'autotest_reporter_hub.dart';

/// Distinguishes a bug report submission from a passing recorded test flow.
enum AutoTestReportKind {
  bugReport('bug_report'),
  recordedFlow('recorded_flow');

  const AutoTestReportKind(this.value);

  final String value;
}

/// Unified, reporter-agnostic payload created once and dispatched to any number
/// of [AutoTestReporter] plug-ins (Local, Discord, Jira, custom).
class AutoTestReportBundle {
  const AutoTestReportBundle({
    required this.kind,
    required this.session,
    required this.draftYaml,
    required this.settings,
    this.excelStepsCsv = '',
    this.aiPromptMarkdown = '',
    this.screenMapsJson = '',
    this.bug,
    this.annotatedScreenshotPng,
    this.attachedApis = const <RecordedApiEntryModel>[],
    this.externalIssueUrl = '',
    this.externalIssueKey = '',
    this.discordThreadId = '',
    this.discordThreadName = '',
  });

  final AutoTestReportKind kind;
  final RecordedSessionModel session;
  final String draftYaml;
  final AutoTestRuntimeSettings settings;
  final String excelStepsCsv;
  final String aiPromptMarkdown;
  final String screenMapsJson;
  final RecordedBugModel? bug;
  final Uint8List? annotatedScreenshotPng;
  final List<RecordedApiEntryModel> attachedApis;
  final String externalIssueUrl;
  final String externalIssueKey;
  final String discordThreadId;
  final String discordThreadName;

  AutoTestReportBundle copyWith({
    String? externalIssueUrl,
    String? externalIssueKey,
    String? discordThreadId,
    String? discordThreadName,
  }) {
    return AutoTestReportBundle(
      kind: kind,
      session: session,
      draftYaml: draftYaml,
      settings: settings,
      excelStepsCsv: excelStepsCsv,
      aiPromptMarkdown: aiPromptMarkdown,
      screenMapsJson: screenMapsJson,
      bug: bug,
      annotatedScreenshotPng: annotatedScreenshotPng,
      attachedApis: attachedApis,
      externalIssueUrl: externalIssueUrl ?? this.externalIssueUrl,
      externalIssueKey: externalIssueKey ?? this.externalIssueKey,
      discordThreadId: discordThreadId ?? this.discordThreadId,
      discordThreadName: discordThreadName ?? this.discordThreadName,
    );
  }
}

/// Outcome returned by one [AutoTestReporter].
class AutoTestReportResult {
  const AutoTestReportResult({
    required this.reporterId,
    required this.success,
    required this.message,
    this.referenceUrl = '',
    this.referenceKey = '',
    this.localPath = '',
  });

  final String reporterId;
  final bool success;
  final String message;
  final String referenceUrl;
  final String referenceKey;
  final String localPath;
}

/// Plug-in contract for any reporting destination (Local disk, Discord, Jira,
/// Slack, Google Sheet, Git PR, etc.).
abstract interface class AutoTestReporter {
  String get id;
  String get displayName;

  bool isConfigured(AutoTestRuntimeSettings settings);

  Future<AutoTestReportResult> send(AutoTestReportBundle bundle);
}
