import 'dart:typed_data';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'custom_webhook_reporter.dart';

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

/// Orchestrates sending an [AutoTestReportBundle] across configured reporters.
///
/// Order of execution:
/// 1. Local disk backup (always runs first so nothing is lost on network error)
/// 2. Issue trackers (e.g. Jira) — if an issue key/URL is returned, it is
///    automatically attached to the bundle for downstream chat notifications
/// 3. Chat / webhook channels (e.g. Discord) + any custom `extraReporters`
class AutoTestReporterHub {
  AutoTestReporterHub({
    required this.localReporter,
    required this.jiraReporter,
    required this.discordReporter,
    this.extraReporters = const <AutoTestReporter>[],
  });

  final AutoTestReporter localReporter;
  final AutoTestReporter jiraReporter;
  final AutoTestReporter discordReporter;
  final List<AutoTestReporter> extraReporters;

  Future<List<AutoTestReportResult>> dispatch({
    required AutoTestReportBundle bundle,
    bool sendLocal = true,
    bool sendJira = false,
    bool sendDiscord = true,
  }) async {
    final List<AutoTestReportResult> results = <AutoTestReportResult>[];
    AutoTestReportBundle working = bundle;

    if (sendLocal) {
      results.add(await _safeSend(localReporter, working));
    }

    if (sendJira && jiraReporter.isConfigured(working.settings)) {
      final AutoTestReportResult jiraRes = await _safeSend(jiraReporter, working);
      results.add(jiraRes);
      if (jiraRes.success && jiraRes.referenceUrl.isNotEmpty) {
        working = working.copyWith(
          externalIssueUrl: jiraRes.referenceUrl,
          externalIssueKey: jiraRes.referenceKey,
        );
      }
    }

    if (sendDiscord && discordReporter.isConfigured(working.settings)) {
      results.add(await _safeSend(discordReporter, working));
    }

    for (final AutoTestReporter custom in extraReporters) {
      if (custom.isConfigured(working.settings)) {
        results.add(await _safeSend(custom, working));
      }
    }

    return results;
  }

  /// Dispatches [bundle] to a specific set of user-bound [ReportChannelModel]s
  /// (Discord, Jira Automation, Jira REST, Slack/Lark/Custom Webhook, etc.).
  ///
  /// Jira channels execute before chat/webhook channels so any created issue
  /// key/link is automatically included in downstream notifications.
  Future<List<AutoTestReportResult>> dispatchToChannels({
    required AutoTestReportBundle bundle,
    required List<ReportChannelModel> channels,
    bool sendLocal = true,
  }) async {
    final List<AutoTestReportResult> results = <AutoTestReportResult>[];
    AutoTestReportBundle working = bundle;

    if (sendLocal) {
      results.add(await _safeSend(localReporter, working));
    }

    final List<ReportChannelModel> issueChannels = channels
        .where(
          (ReportChannelModel c) =>
              c.kind == ReportChannelKind.jiraAutomation ||
              c.kind == ReportChannelKind.jiraRest,
        )
        .toList();
    final List<ReportChannelModel> notifyChannels = channels
        .where(
          (ReportChannelModel c) =>
              c.kind != ReportChannelKind.jiraAutomation &&
              c.kind != ReportChannelKind.jiraRest,
        )
        .toList();

    for (final ReportChannelModel ch in issueChannels) {
      final AutoTestRuntimeSettings scopedSettings =
          _settingsForChannel(working.settings, ch);
      final AutoTestReportBundle scoped = AutoTestReportBundle(
        kind: working.kind,
        session: working.session,
        draftYaml: working.draftYaml,
        settings: scopedSettings,
        bug: working.bug,
        annotatedScreenshotPng: working.annotatedScreenshotPng,
        attachedApis: working.attachedApis,
        externalIssueKey: working.externalIssueKey,
        externalIssueUrl: working.externalIssueUrl,
      );
      final AutoTestReportResult res = await _safeSend(jiraReporter, scoped);
      results.add(
        AutoTestReportResult(
          reporterId: ch.name,
          success: res.success,
          message: res.message,
          referenceKey: res.referenceKey,
          referenceUrl: res.referenceUrl,
          localPath: res.localPath,
        ),
      );
      if (res.success && res.referenceUrl.isNotEmpty) {
        working = working.copyWith(
          externalIssueKey: res.referenceKey,
          externalIssueUrl: res.referenceUrl,
        );
      }
    }

    for (final ReportChannelModel ch in notifyChannels) {
      if (ch.kind == ReportChannelKind.discord) {
        final AutoTestRuntimeSettings scopedSettings =
            _settingsForChannel(working.settings, ch);
        final AutoTestReportBundle scoped = AutoTestReportBundle(
          kind: working.kind,
          session: working.session,
          draftYaml: working.draftYaml,
          settings: scopedSettings,
          bug: working.bug,
          annotatedScreenshotPng: working.annotatedScreenshotPng,
          attachedApis: working.attachedApis,
          externalIssueKey: working.externalIssueKey,
          externalIssueUrl: working.externalIssueUrl,
          discordThreadId: ch.threadId.isNotEmpty
              ? ch.threadId
              : working.discordThreadId,
          discordThreadName: ch.threadName.isNotEmpty
              ? ch.threadName
              : working.discordThreadName,
        );
        final AutoTestReportResult res =
            await _safeSend(discordReporter, scoped);
        results.add(
          AutoTestReportResult(
            reporterId: ch.name,
            success: res.success,
            message: res.message,
            referenceKey: res.referenceKey,
            referenceUrl: res.referenceUrl,
          ),
        );
      } else {
        final CustomWebhookReporter webhook = CustomWebhookReporter(channel: ch);
        results.add(await _safeSend(webhook, working));
      }
    }

    for (final AutoTestReporter custom in extraReporters) {
      if (custom.isConfigured(working.settings)) {
        results.add(await _safeSend(custom, working));
      }
    }

    return results;
  }

  AutoTestRuntimeSettings _settingsForChannel(
    AutoTestRuntimeSettings base,
    ReportChannelModel ch,
  ) {
    switch (ch.kind) {
      case ReportChannelKind.discord:
        return base.copyWith(
          discordChannelName: ch.name,
          discordWebhookUrl: ch.url,
        );
      case ReportChannelKind.jiraAutomation:
        return base.copyWith(
          jiraAutomationWebhookUrl: ch.url,
          jiraBaseUrl: '',
          jiraProjectKey: '',
          jiraEmail: '',
          jiraApiToken: '',
        );
      case ReportChannelKind.jiraRest:
        return base.copyWith(
          jiraAutomationWebhookUrl: '',
          jiraBaseUrl: ch.url,
          jiraProjectKey: ch.projectKey,
          jiraIssueType: ch.issueType,
          jiraEmail: ch.email,
          jiraApiToken: ch.apiToken,
        );
      case ReportChannelKind.customWebhook:
        return base;
    }
  }

  Future<AutoTestReportResult> _safeSend(
    AutoTestReporter reporter,
    AutoTestReportBundle bundle,
  ) async {
    try {
      return await reporter.send(bundle);
    } on Object catch (err) {
      return AutoTestReportResult(
        reporterId: reporter.id,
        success: false,
        message: 'Lỗi ${reporter.displayName}: $err',
      );
    }
  }
}
