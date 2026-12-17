import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../config/autotest_kit_config.dart';
import '../models/recorded_api_entry_model.dart';
import '../models/recorded_bug_model.dart';
import '../models/recorded_session_model.dart';
import '../models/recorded_step_model.dart';
import 'autotest_reporter.dart';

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

  String buildJiraDescription(AutoTestReportBundle bundle) {
    final RecordedBugModel? bug = bundle.bug;
    final RecordedSessionModel session = bundle.session;
    final String tester = session.testerName.isNotEmpty
        ? session.testerName
        : bundle.settings.testerName;

    final StringBuffer sb = StringBuffer()
      ..writeln('h3. Thông tin chung')
      ..writeln('* *App:* ${session.appName} (`${session.appId}`)')
      ..writeln('* *Môi trường:* ${session.environment}')
      ..writeln('* *Người báo lỗi:* ${tester.isEmpty ? 'QA Tester' : tester}')
      ..writeln('* *Thiết bị:* ${session.deviceSummary}')
      ..writeln('* *Màn hình:* `${bug?.route ?? '-'}`');

    if (session.metadata.isNotEmpty) {
      session.metadata.forEach((String k, String v) {
        sb.writeln('* *$k:* $v');
      });
    }

    if (bug != null) {
      sb
        ..writeln('')
        ..writeln('h3. Mô tả lỗi')
        ..writeln(bug.description.isEmpty ? '(Không có mô tả)' : bug.description);
      if (bug.expectedBehavior.isNotEmpty) {
        sb
          ..writeln('')
          ..writeln('h3. Kết quả mong đợi')
          ..writeln(bug.expectedBehavior);
      }
    }

    if (session.steps.isNotEmpty) {
      sb
        ..writeln('')
        ..writeln('h3. Các bước tái hiện (Steps to Reproduce)');
      for (final RecordedStepModel step in session.steps) {
        sb.writeln('# ${step.describe()}');
      }
    }

    if (bug != null && bug.highlightedFields.isNotEmpty) {
      sb
        ..writeln('')
        ..writeln('h3. Trường dữ liệu (Payload / Response) nghi sai');
      for (final HighlightedFieldModel f in bug.highlightedFields) {
        sb.writeln(
          '* `${f.apiPath}` -> `${f.section}.${f.fieldPath}` = `${f.actualValue}`'
          '${f.expectedNote.isNotEmpty ? ' (Kỳ vọng: ${f.expectedNote})' : ''}',
        );
      }
    }

    final List<RecordedApiEntryModel> issueApis = bundle.attachedApis
        .where((RecordedApiEntryModel a) => a.hasAnyIssue)
        .toList();
    if (issueApis.isNotEmpty) {
      sb
        ..writeln('')
        ..writeln('h3. API lỗi / vi phạm Payload');
      for (final RecordedApiEntryModel api in issueApis.take(5)) {
        sb.writeln(
          '* *${api.method} ${api.path}* (HTTP ${api.statusCode}, ${api.durationMs}ms): ${api.errorSummary}',
        );
        for (final PayloadViolationModel v in api.payloadViolations) {
          sb.writeln('** [${v.fieldPath}] ${v.message}');
        }
      }
    }

    if (bundle.session.flutterErrors.isNotEmpty) {
      sb
        ..writeln('')
        ..writeln('h3. Flutter UI / Overflow Errors')
        ..writeln('{code}');
      for (final String e in bundle.session.flutterErrors.take(5)) {
        sb.writeln(e);
      }
      sb.writeln('{code}');
    }

    return sb.toString();
  }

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
