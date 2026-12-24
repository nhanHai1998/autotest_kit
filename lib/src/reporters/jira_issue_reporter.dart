import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'autotest_reporter.dart';

part 'jira_description_builder.dart';

/// Creates Jira Bug issues directly from recorded QA sessions.
///
/// Supports two authentication modes:
/// 1. **Zero-login Jira Automation Incoming Webhook** (recommended for QA teams:
///    configure `jiraAutomationWebhookUrl`, no personal credentials needed).
/// 2. **Jira REST API v2** (`jiraBaseUrl` + `jiraProjectKey` + `jiraEmail` +
///    `jiraApiToken`) — creates the issue and uploads attachments directly.
class JiraIssueReporter implements AutoTestReporter {
  const JiraIssueReporter();

  @override
  String get id => 'jira';

  @override
  String get displayName => 'Jira Bug Ticket';

  @override
  bool isConfigured(AutoTestRuntimeSettings settings) =>
      settings.hasJiraConfigured;

  @override
  Future<AutoTestReportResult> send(AutoTestReportBundle bundle) async {
    final AutoTestRuntimeSettings s = bundle.settings;
    if (s.hasJiraAutomationConfigured) {
      return _sendViaAutomationWebhook(bundle);
    }
    if (s.hasJiraRestConfigured) {
      return _sendViaRestApi(bundle);
    }
    return const AutoTestReportResult(
      reporterId: 'jira',
      success: false,
      message: 'Chưa cấu hình Jira Automation Webhook hoặc Jira REST API',
    );
  }

  String buildJiraDescription(AutoTestReportBundle bundle) =>
      _buildJiraDescription(bundle);

  Future<AutoTestReportResult> _sendViaAutomationWebhook(
    AutoTestReportBundle bundle,
  ) async {
    final Uri uri = Uri.parse(bundle.settings.jiraAutomationWebhookUrl.trim());
    final RecordedBugModel? bug = bundle.bug;
    final String summary =
        '[${bundle.session.appName}][${bug?.category.labelVi ?? 'Flow'}] ${bug?.title ?? bundle.session.sessionName}';

    final Map<String, Object?> payload = <String, Object?>{
      'summary': summary,
      'description': buildJiraDescription(bundle),
      'priority': bug?.severity.jiraPriority ?? 'Medium',
      'category': bug?.category.value ?? 'recorded_flow',
      'testerName': bundle.session.testerName.isNotEmpty
          ? bundle.session.testerName
          : bundle.settings.testerName,
      'environment': bundle.session.environment,
      'appId': bundle.session.appId,
      'route': bug?.route ?? '',
      'draftYaml': bundle.draftYaml,
    };

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest req = await client.postUrl(uri);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(payload));
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 25));
      final String body = await utf8.decoder.bind(res).join();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return const AutoTestReportResult(
          reporterId: 'jira',
          success: true,
          message: 'Đã gửi sang Jira Automation Webhook thành công',
        );
      }
      return AutoTestReportResult(
        reporterId: 'jira',
        success: false,
        message: 'Jira Automation HTTP ${res.statusCode}: $body',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<AutoTestReportResult> _sendViaRestApi(
    AutoTestReportBundle bundle,
  ) async {
    final AutoTestRuntimeSettings s = bundle.settings;
    final String base = s.jiraBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final String auth = base64Encode(
      utf8.encode('${s.jiraEmail.trim()}:${s.jiraApiToken.trim()}'),
    );
    final RecordedBugModel? bug = bundle.bug;
    final String summary =
        '[${bundle.session.appName}][${bug?.category.labelVi ?? 'Autotest'}] ${bug?.title ?? bundle.session.sessionName}';

    final Map<String, Object?> createBody = <String, Object?>{
      'fields': <String, Object?>{
        'project': <String, String>{'key': s.jiraProjectKey.trim()},
        'issuetype': <String, String>{
          'name': s.jiraIssueType.trim().isEmpty ? 'Bug' : s.jiraIssueType.trim(),
        },
        'summary': summary,
        'description': buildJiraDescription(bundle),
        'labels': <String>[
          'autotest_kit',
          bundle.session.environment,
          if (bug != null) bug.category.value,
        ],
      },
    };

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest req =
          await client.postUrl(Uri.parse('$base/rest/api/2/issue'));
      req.headers
        ..contentType = ContentType.json
        ..set(HttpHeaders.authorizationHeader, 'Basic $auth');
      req.write(jsonEncode(createBody));

      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 25));
      final String body = await utf8.decoder.bind(res).join();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return AutoTestReportResult(
          reporterId: 'jira',
          success: false,
          message: 'Jira HTTP ${res.statusCode}: $body',
        );
      }

      String issueKey = '';
      final Object? decoded = jsonDecode(body);
      if (decoded is Map<Object?, Object?> && decoded['key'] is String) {
        issueKey = decoded['key'] as String;
      }

      if (issueKey.isNotEmpty) {
        await _uploadAttachments(
          client: client,
          base: base,
          issueKey: issueKey,
          auth: auth,
          bundle: bundle,
        );
      }

      final String browseUrl = issueKey.isNotEmpty ? '$base/browse/$issueKey' : '';
      return AutoTestReportResult(
        reporterId: 'jira',
        success: true,
        message: issueKey.isNotEmpty
            ? 'Đã tạo Jira ticket $issueKey'
            : 'Đã tạo Jira ticket thành công',
        referenceKey: issueKey,
        referenceUrl: browseUrl,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _uploadAttachments({
    required HttpClient client,
    required String base,
    required String issueKey,
    required String auth,
    required AutoTestReportBundle bundle,
  }) async {
    const JsonEncoder pretty = JsonEncoder.withIndent('  ');
    final List<({String name, Uint8List bytes})> files =
        <({String name, Uint8List bytes})>[
      if (bundle.annotatedScreenshotPng != null &&
          bundle.annotatedScreenshotPng!.isNotEmpty)
        (name: 'bug_annotated.png', bytes: bundle.annotatedScreenshotPng!),
      (
        name: 'session.json',
        bytes: Uint8List.fromList(
          utf8.encode(pretty.convert(bundle.session.toJson())),
        ),
      ),
      (
        name: 'draft.yaml',
        bytes: Uint8List.fromList(utf8.encode(bundle.draftYaml)),
      ),
    ];

    for (final ({String name, Uint8List bytes}) f in files) {
      final String boundary =
          '----JiraAttach${Random().nextInt(1 << 30)}';
      final BytesBuilder b = BytesBuilder(copy: false)
        ..add(utf8.encode('--$boundary\r\n'))
        ..add(
          utf8.encode(
            'Content-Disposition: form-data; name="file"; filename="${f.name}"\r\n'
            'Content-Type: application/octet-stream\r\n\r\n',
          ),
        )
        ..add(f.bytes)
        ..add(utf8.encode('\r\n--$boundary--\r\n'));

      final Uint8List raw = b.takeBytes();
      final HttpClientRequest req = await client.postUrl(
        Uri.parse('$base/rest/api/2/issue/$issueKey/attachments'),
      );
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Basic $auth')
        ..set('X-Atlassian-Token', 'no-check')
        ..set(
          HttpHeaders.contentTypeHeader,
          'multipart/form-data; boundary=$boundary',
        );
      req.contentLength = raw.length;
      req.add(raw);
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 25));
      await res.drain<void>();
    }
  }
}
