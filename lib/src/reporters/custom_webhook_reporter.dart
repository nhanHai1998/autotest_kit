import 'dart:convert';
import 'dart:io';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'autotest_reporter.dart';

/// Generic HTTP JSON webhook reporter supporting Slack, Lark, Microsoft Teams,
/// Mattermost, or any internal bug/autotest ingestion API.
class CustomWebhookReporter implements AutoTestReporter {
  const CustomWebhookReporter({this.channel});

  final ReportChannelModel? channel;

  @override
  String get id => channel?.id ?? 'custom_webhook';

  @override
  String get displayName => channel?.name ?? 'Custom Webhook';

  @override
  bool isConfigured(AutoTestRuntimeSettings settings) =>
      channel != null && channel!.isValid;

  Future<AutoTestReportResult> sendPing({
    required ReportChannelModel target,
    required String testerName,
    required String appName,
  }) async {
    final Map<String, Object?> body = <String, Object?>{
      'text':
          '✅ [autotest_kit] Ping thành công từ $appName (Tester: ${testerName.isEmpty ? 'QA' : testerName})',
      'msg_type': 'text',
      'content': <String, String>{
        'text':
            '✅ [autotest_kit] Ping thành công từ $appName (Tester: ${testerName.isEmpty ? 'QA' : testerName})',
      },
      'event': 'autotest_kit.ping',
      'appName': appName,
      'testerName': testerName,
    };
    return _postJson(target: target, body: body);
  }

  @override
  Future<AutoTestReportResult> send(AutoTestReportBundle bundle) async {
    final ReportChannelModel? target = channel;
    if (target == null || !target.isValid) {
      return AutoTestReportResult(
        reporterId: id,
        success: false,
        message: 'Kênh Webhook chưa hợp lệ',
      );
    }

    final bool isBug = bundle.kind == AutoTestReportKind.bugReport;
    final String title = isBug
        ? '[BUG] ${bundle.bug?.title ?? bundle.session.sessionName}'
        : '[FLOW] ${bundle.session.sessionName}';
    final String summaryText =
        '$title | App: ${bundle.session.appName} (${bundle.session.environment}) | '
        'Tester: ${bundle.session.testerName.isEmpty ? bundle.settings.testerName : bundle.session.testerName} | '
        'Steps: ${bundle.session.steps.length} | '
        'API errors: ${bundle.session.apiErrorCount} | '
        'Payload errors: ${bundle.session.payloadViolationCount}'
        '${bundle.externalIssueUrl.isNotEmpty ? ' | Issue: ${bundle.externalIssueUrl}' : ''}';

    final Map<String, Object?> payload = <String, Object?>{
      // Slack / Mattermost compatible field
      'text': summaryText,
      // Lark / Feishu compatible fields
      'msg_type': 'text',
      'content': <String, String>{'text': summaryText},
      // Structured payload for internal automation endpoints
      'event': 'autotest_kit.${bundle.kind.value}',
      'externalIssueKey': bundle.externalIssueKey,
      'externalIssueUrl': bundle.externalIssueUrl,
      'bug': bundle.bug?.toJson(),
      'session': bundle.session.toJson(),
      'draftYaml': bundle.draftYaml,
      'attachedScreenshotBase64': bundle.annotatedScreenshotPng != null
          ? base64Encode(bundle.annotatedScreenshotPng!)
          : null,
    };

    return _postJson(target: target, body: payload);
  }

  Future<AutoTestReportResult> _postJson({
    required ReportChannelModel target,
    required Map<String, Object?> body,
  }) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest req =
          await client.postUrl(Uri.parse(target.url.trim()));
      req.headers.contentType = ContentType.json;
      final String auth = target.authHeader.trim();
      if (auth.isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, auth);
      }
      req.write(jsonEncode(body));
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 25));
      final String resText = await utf8.decoder.bind(res).join();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return AutoTestReportResult(
          reporterId: target.id,
          success: true,
          message: 'Đã gửi tới "${target.name}" thành công',
        );
      }
      return AutoTestReportResult(
        reporterId: target.id,
        success: false,
        message: '"${target.name}" HTTP ${res.statusCode}: $resText',
      );
    } finally {
      client.close(force: true);
    }
  }
}
