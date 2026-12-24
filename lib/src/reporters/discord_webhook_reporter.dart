import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'autotest_reporter.dart';

/// Sends rich bug reports and recorded autotest sessions directly to a Discord
/// Webhook using `multipart/form-data` (pure `dart:io`, zero extra packages).
class DiscordWebhookReporter implements AutoTestReporter {
  const DiscordWebhookReporter();

  @override
  String get id => 'discord';

  @override
  String get displayName => 'Discord Webhook';

  @override
  bool isConfigured(AutoTestRuntimeSettings settings) =>
      settings.hasDiscordConfigured;

  /// Builds the effective Discord Webhook [Uri] with optional `thread_id` and
  /// `wait=true` query parameters while preserving existing query parameters.
  static Uri buildWebhookUri({
    required String webhookUrl,
    String threadId = '',
    bool wait = false,
  }) {
    final Uri baseUri = Uri.parse(webhookUrl.trim());
    final String cleanThread = ReportChannelModel.extractDiscordThreadId(
      threadId,
    );
    final Map<String, String> query = <String, String>{
      ...baseUri.queryParameters,
      if (cleanThread.isNotEmpty) 'thread_id': cleanThread,
      if (wait) 'wait': 'true',
    };
    if (query.isEmpty) return baseUri;
    return baseUri.replace(queryParameters: query);
  }

  /// Sends a lightweight ping message to verify Webhook connectivity.
  Future<AutoTestReportResult> sendPing({
    required String webhookUrl,
    required String testerName,
    required String appName,
    String threadId = '',
    String threadName = '',
  }) async {
    final String url = webhookUrl.trim();
    if (url.isEmpty) {
      return const AutoTestReportResult(
        reporterId: 'discord',
        success: false,
        message: 'Chưa nhập Discord Webhook URL',
      );
    }
    final Map<String, Object?> payload = <String, Object?>{
      'username': '$appName Autotest Kit',
      'content':
          '✅ **Kết nối thành công!** Tester: `${testerName.isEmpty ? 'QA' : testerName}` đã sẵn sàng gửi báo cáo từ `$appName`.',
    };
    return _postMultipart(
      webhookUrl: url,
      payloadJson: payload,
      files: const <_MultipartAttachment>[],
      threadId: threadId,
      threadName: threadName,
    );
  }

  /// Sends a concise batch replay summary embed (`Đạt / Đang lỗi / Bỏ qua`
  /// plus top failed case notes) to a Discord webhook channel.
  Future<AutoTestReportResult> sendReplaySummary({
    required String webhookUrl,
    required String appName,
    required String environment,
    required String testerName,
    required int totalCount,
    required int passedCount,
    required int failedCount,
    required int skippedCount,
    required bool autoMode,
    List<String> failureLines = const <String>[],
    List<({String filename, Uint8List bytes})> failureScreenshots =
        const <({String filename, Uint8List bytes})>[],
    String threadId = '',
    String threadName = '',
  }) async {
    final String url = webhookUrl.trim();
    if (url.isEmpty) {
      return const AutoTestReportResult(
        reporterId: 'discord',
        success: false,
        message: 'Chưa cấu hình Discord Webhook URL.',
      );
    }

    final int color = failedCount > 0 ? 0xE11D48 : 0x16A34A;
    final String who = testerName.trim().isNotEmpty ? testerName.trim() : 'QA';
    final List<Map<String, Object?>> fields = <Map<String, Object?>>[
      <String, Object?>{'name': 'Người chạy', 'value': who, 'inline': true},
      <String, Object?>{
        'name': 'Môi trường',
        'value': environment,
        'inline': true,
      },
      <String, Object?>{
        'name': 'Chế độ',
        'value': autoMode ? 'Chạy thông suốt (Tự động)' : 'Hỏi từng case',
        'inline': true,
      },
      <String, Object?>{
        'name': 'Kết quả',
        'value':
            '✅ **$passedCount** Đạt · ❌ **$failedCount** Lỗi · ⏭ **$skippedCount** Bỏ qua (Tổng $totalCount)',
        'inline': false,
      },
      if (failureLines.isNotEmpty)
        <String, Object?>{
          'name': 'Danh sách case lỗi',
          'value': _truncate(failureLines.take(15).join('\n'), 950),
          'inline': false,
        },
    ];

    return _postMultipart(
      webhookUrl: url,
      payloadJson: <String, Object?>{
        'username': '$appName Autotest Kit',
        'embeds': <Map<String, Object?>>[
          <String, Object?>{
            'title': failedCount > 0
                ? '❌ [REPLAY SUMMARY] $passedCount/$totalCount Đạt ($failedCount lỗi)'
                : '✅ [REPLAY SUMMARY] $passedCount/$totalCount Đạt 100%',
            'color': color,
            'fields': fields,
            'timestamp': DateTime.now().toUtc().toIso8601String(),
          },
        ],
      },
      files: failureScreenshots
          .take(4)
          .map(
            (({String filename, Uint8List bytes}) shot) =>
                _MultipartAttachment(
              filename: shot.filename,
              bytes: shot.bytes,
              contentType: 'image/png',
            ),
          )
          .toList(),
      threadId: threadId,
      threadName: threadName,
    );
  }

  /// Uploads a full Saved Cases backup bundle (`autotest_cases_backup.json`)
  /// to Discord so QA can restore every saved test case on a new device in
  /// 1 tap by copying the attachment link.
  Future<AutoTestReportResult> sendSavedCasesBackup({
    required String webhookUrl,
    required String testerName,
    required String appName,
    required String bundleJson,
    required int caseCount,
    String threadId = '',
    String threadName = '',
  }) async {
    final String url = webhookUrl.trim();
    if (url.isEmpty) {
      return const AutoTestReportResult(
        reporterId: 'discord',
        success: false,
        message: 'Chưa có kênh Discord để sao lưu',
      );
    }
    final String who = testerName.isEmpty ? 'QA' : testerName;
    final Map<String, Object?> payload = <String, Object?>{
      'username': '$appName Autotest Kit',
      'content':
          '☁️ **SAO LƯU KHO TEST CASE ($caseCount case)** · Tester: `$who`\n'
          '💡 *Chạm **nút Copy** ở ô link bên dưới → mở app → **Kho Case → Nhập từ Discord** là khôi phục đủ $caseCount case (giữ Đạt / Lỗi / Chưa chạy)!*',
    };
    return _postMultipart(
      webhookUrl: url,
      payloadJson: payload,
      files: <_MultipartAttachment>[
        _MultipartAttachment(
          filename: 'autotest_cases_backup.json',
          contentType: 'application/json',
          bytes: Uint8List.fromList(utf8.encode(bundleJson)),
        ),
      ],
      copyableFilenameMatcher: (String name) =>
          name == 'autotest_cases_backup.json',
      copyableLabel: '📋 Link khôi phục cả kho ($caseCount case) — chạm Copy ở góc ô:',
      appName: appName,
      threadId: threadId,
      threadName: threadName,
    );
  }

  @override
  Future<AutoTestReportResult> send(AutoTestReportBundle bundle) async {
    final String url = bundle.settings.discordWebhookUrl.trim();
    if (url.isEmpty) {
      return const AutoTestReportResult(
        reporterId: 'discord',
        success: false,
        message: 'Chưa cấu hình Discord Webhook URL',
      );
    }

    final bool isBug = bundle.kind == AutoTestReportKind.bugReport;
    final RecordedBugModel? bug = bundle.bug;
    final RecordedSessionModel session = bundle.session;
    final String tester = session.testerName.isNotEmpty
        ? session.testerName
        : (bundle.settings.testerName.isNotEmpty
            ? bundle.settings.testerName
            : 'QA Tester');

    final String codeTag = session.caseCode.trim().isNotEmpty
        ? '[${session.caseCode.trim().toUpperCase()}] '
        : '';
    final String baselineTag = session.isBaseline ? '⭐ [BẢN CHUẨN] ' : '';
    final String title = isBug && bug != null
        ? '🚩 [BUG REPORT] $codeTag${bug.title}'
        : '⏺ $baselineTag[TEST JOURNEY] $codeTag${session.sessionName}';

    final int color = isBug
        ? (bug?.severity == BugSeverity.high ? 0xDF0000 : 0xF59E0B)
        : 0x16A34A;

    final List<Map<String, Object?>> fields = <Map<String, Object?>>[
      <String, Object?>{
        'name': 'Người test',
        'value': tester,
        'inline': true,
      },
      <String, Object?>{
        'name': 'Môi trường',
        'value': '${session.environment} (${session.appId})',
        'inline': true,
      },
      if (session.deviceSummary.isNotEmpty)
        <String, Object?>{
          'name': 'Thiết bị',
          'value': session.deviceSummary,
          'inline': true,
        },
      if (isBug && bug != null) ...<Map<String, Object?>>[
        <String, Object?>{
          'name': 'Loại lỗi / Mức độ',
          'value': '${bug.category.labelVi} · **${bug.severity.labelVi}**',
          'inline': true,
        },
        <String, Object?>{
          'name': 'Màn hình (Route)',
          'value': '`${bug.route}`',
          'inline': true,
        },
      ],
      if (session.caseCode.isNotEmpty || session.suiteName.isNotEmpty)
        <String, Object?>{
          'name': 'Mã TC / Thư mục đích',
          'value': '`${session.caseCode.isEmpty ? '-' : session.caseCode}` → `${session.recommendedYamlPath}`',
          'inline': false,
        },
      if (session.expectedResult.isNotEmpty)
        <String, Object?>{
          'name': 'Kết quả kỳ vọng',
          'value': _truncate(session.expectedResult, 500),
          'inline': false,
        },
      <String, Object?>{
        'name': 'Tóm tắt phiên',
        'value':
            '${session.steps.length} bước · ${session.missingTestIdCount} thiếu ID · ${session.screenSnapshots.length} Map màn · ${session.apiErrorCount} lỗi API · ${session.payloadViolationCount} lỗi Payload',
        'inline': false,
      },
    ];

    if (bundle.externalIssueUrl.isNotEmpty) {
      fields.add(<String, Object?>{
        'name': 'Jira Ticket',
        'value': '[${bundle.externalIssueKey.isEmpty ? bundle.externalIssueUrl : bundle.externalIssueKey}](${bundle.externalIssueUrl})',
        'inline': false,
      });
    }

    if (isBug && bug != null && bug.highlightedFields.isNotEmpty) {
      final String fieldLines = bug.highlightedFields
          .take(6)
          .map(
            (HighlightedFieldModel f) =>
                '• `${f.apiPath}` → `${f.section}.${f.fieldPath}` = `${f.actualValue}`'
                '${f.expectedNote.isNotEmpty ? ' (kỳ vọng: ${f.expectedNote})' : ''}',
          )
          .join('\n');
      fields.add(<String, Object?>{
        'name': 'Trường Data nghi sai',
        'value': _truncate(fieldLines, 950),
        'inline': false,
      });
    }

    final List<RecordedApiEntryModel> issueApis = bundle.attachedApis
        .where((RecordedApiEntryModel a) => a.hasAnyIssue)
        .take(5)
        .toList();
    if (issueApis.isNotEmpty) {
      final String apiLines = issueApis
          .map(
            (RecordedApiEntryModel a) =>
                '• `${a.method} ${a.path}` (${a.statusCode}, ${a.durationMs}ms)'
                '${a.errorSummary.isNotEmpty ? ' — ${a.errorSummary}' : ''}',
          )
          .join('\n');
      fields.add(<String, Object?>{
        'name': 'API cảnh báo / lỗi',
        'value': _truncate(apiLines, 950),
        'inline': false,
      });
    }

    final StringBuffer desc = StringBuffer();
    if (isBug && bug != null) {
      if (bug.description.isNotEmpty) {
        desc.writeln('**Mô tả:** ${bug.description}');
      }
      if (bug.expectedBehavior.isNotEmpty) {
        desc.writeln('**Kỳ vọng:** ${bug.expectedBehavior}');
      }
    } else if (session.notes.isNotEmpty) {
      desc.writeln('**Ghi chú:** ${session.notes}');
    }

    final Map<String, Object?> embed = <String, Object?>{
      'title': _truncate(title, 250),
      if (desc.isNotEmpty) 'description': _truncate(desc.toString(), 3500),
      'color': color,
      'fields': fields,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    };

    final List<_MultipartAttachment> attachments = <_MultipartAttachment>[];
    if (bundle.annotatedScreenshotPng != null &&
        bundle.annotatedScreenshotPng!.isNotEmpty) {
      embed['image'] = <String, Object?>{
        'url': 'attachment://bug_annotated.png',
      };
      attachments.add(
        _MultipartAttachment(
          filename: 'bug_annotated.png',
          contentType: 'image/png',
          bytes: bundle.annotatedScreenshotPng!,
        ),
      );
    }

    final String stem = session.fileStem;
    const JsonEncoder pretty = JsonEncoder.withIndent('  ');
    if (bundle.excelStepsCsv.isNotEmpty) {
      attachments.add(
        _MultipartAttachment(
          filename: '${stem}_steps.csv',
          contentType: 'text/csv; charset=utf-8',
          bytes: Uint8List.fromList(utf8.encode(bundle.excelStepsCsv)),
        ),
      );
    }
    if (bundle.aiPromptMarkdown.isNotEmpty) {
      attachments.add(
        _MultipartAttachment(
          filename: '${stem}_ai_prompt.md',
          contentType: 'text/markdown; charset=utf-8',
          bytes: Uint8List.fromList(utf8.encode(bundle.aiPromptMarkdown)),
        ),
      );
    }
    attachments.add(
      _MultipartAttachment(
        filename: '${stem}_session.json',
        contentType: 'application/json',
        bytes: Uint8List.fromList(utf8.encode(pretty.convert(session.toJson()))),
      ),
    );
    attachments.add(
      _MultipartAttachment(
        filename: '${stem}_draft.yaml',
        contentType: 'text/yaml',
        bytes: Uint8List.fromList(utf8.encode(bundle.draftYaml)),
      ),
    );
    if (bundle.screenMapsJson.isNotEmpty) {
      attachments.add(
        _MultipartAttachment(
          filename: '${stem}_screen_maps.json',
          contentType: 'application/json',
          bytes: Uint8List.fromList(utf8.encode(bundle.screenMapsJson)),
        ),
      );
    }

    final List<RecordedApiEntryModel> apisToAttach =
        bundle.attachedApis.isNotEmpty
            ? bundle.attachedApis
            : session.apiEntries;
    if (apisToAttach.isNotEmpty) {
      final String apiTrace = pretty.convert(<String, Object?>{
        'count': apisToAttach.length,
        'entries': apisToAttach.map((RecordedApiEntryModel a) => a.toJson()).toList(),
      });
      attachments.add(
        _MultipartAttachment(
          filename: 'api_trace.json',
          contentType: 'application/json',
          bytes: Uint8List.fromList(utf8.encode(apiTrace)),
        ),
      );
    }

    final Map<String, Object?> payloadJson = <String, Object?>{
      'username': '${session.appName} Autotest Kit',
      'embeds': <Map<String, Object?>>[embed],
    };

    return _postMultipart(
      webhookUrl: url,
      payloadJson: payloadJson,
      files: attachments,
      copyableFilenameMatcher: (String name) => name.endsWith('_session.json'),
      copyableLabel:
          '📋 Link nhập lẻ case này vào Kho Case — chạm Copy ở góc ô:',
      appName: session.appName,
      threadId: bundle.discordThreadId,
      threadName: bundle.discordThreadName,
    );
  }

  Future<AutoTestReportResult> _postMultipart({
    required String webhookUrl,
    required Map<String, Object?> payloadJson,
    required List<_MultipartAttachment> files,
    bool Function(String filename)? copyableFilenameMatcher,
    String? copyableLabel,
    String? appName,
    String threadId = '',
    String threadName = '',
  }) async {
    final String resolvedThreadId = ReportChannelModel.extractDiscordThreadId(
      threadId.trim().isNotEmpty ? threadId : webhookUrl,
    );
    final String cleanThreadName = threadName.trim();
    final bool creatingForumThread =
        resolvedThreadId.isEmpty && cleanThreadName.isNotEmpty;
    final Map<String, Object?> effectivePayload = creatingForumThread
        ? <String, Object?>{
            ...payloadJson,
            'thread_name': _truncate(cleanThreadName, 100),
          }
        : payloadJson;

    final bool waitForResponse =
        copyableFilenameMatcher != null || creatingForumThread;
    final Uri uri = buildWebhookUri(
      webhookUrl: webhookUrl,
      threadId: resolvedThreadId,
      wait: waitForResponse,
    );
    final String boundary =
        '----AutoTestKitBoundary${Random().nextInt(1 << 30)}';
    final BytesBuilder body = BytesBuilder(copy: false);

    body.add(utf8.encode('--$boundary\r\n'));
    body.add(
      utf8.encode(
        'Content-Disposition: form-data; name="payload_json"\r\n'
        'Content-Type: application/json; charset=utf-8\r\n\r\n',
      ),
    );
    body.add(utf8.encode(jsonEncode(effectivePayload)));
    body.add(utf8.encode('\r\n'));

    for (var i = 0; i < files.length; i++) {
      final _MultipartAttachment f = files[i];
      body.add(utf8.encode('--$boundary\r\n'));
      body.add(
        utf8.encode(
          'Content-Disposition: form-data; name="files[$i]"; filename="${f.filename}"\r\n'
          'Content-Type: ${f.contentType}\r\n\r\n',
        ),
      );
      body.add(f.bytes);
      body.add(utf8.encode('\r\n'));
    }
    body.add(utf8.encode('--$boundary--\r\n'));

    final Uint8List rawBytes = body.takeBytes();
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest req = await client.postUrl(uri);
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );
      req.contentLength = rawBytes.length;
      req.add(rawBytes);

      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 25));
      final String resBody = await utf8.decoder.bind(res).join();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        String createdThreadId = resolvedThreadId;
        if (creatingForumThread && resBody.isNotEmpty) {
          try {
            final Object? decoded = jsonDecode(resBody);
            if (decoded is Map<Object?, Object?>) {
              final String chId = (decoded['channel_id'] ?? '').toString();
              final String extracted =
                  ReportChannelModel.extractDiscordThreadId(chId);
              if (extracted.isNotEmpty) {
                createdThreadId = extracted;
              }
            }
          } on Object {
            // Best-effort extraction of created Forum thread ID.
          }
        }
        if (copyableFilenameMatcher != null && resBody.isNotEmpty) {
          final Uri followUpUri = buildWebhookUri(
            webhookUrl: webhookUrl,
            threadId: createdThreadId,
          );
          await _tryPostCopyableUrl(
            client: client,
            baseUri: followUpUri,
            responseBody: resBody,
            matcher: copyableFilenameMatcher,
            label: copyableLabel ?? '📋 Link nhập vào Kho Case:',
            appName: appName ?? 'Autotest Kit',
          );
        }
        return AutoTestReportResult(
          reporterId: 'discord',
          success: true,
          message: createdThreadId.isNotEmpty && creatingForumThread
              ? 'Đã tạo chủ đề "$cleanThreadName" và gửi báo cáo lên Discord thành công'
              : 'Đã gửi báo cáo lên Discord thành công',
          referenceKey: createdThreadId,
        );
      }
      return AutoTestReportResult(
        reporterId: 'discord',
        success: false,
        message: 'Discord HTTP ${res.statusCode}: ${_truncate(resBody, 200)}',
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Posts a clean follow-up code block containing the uploaded attachment URL
  /// so mobile Discord shows its native 1-tap Copy icon on the message.
  Future<void> _tryPostCopyableUrl({
    required HttpClient client,
    required Uri baseUri,
    required String responseBody,
    required bool Function(String filename) matcher,
    required String label,
    required String appName,
  }) async {
    try {
      final Object? decoded = jsonDecode(responseBody);
      if (decoded is! Map<Object?, Object?>) return;
      final Object? rawAttachments = decoded['attachments'];
      if (rawAttachments is! List<Object?>) return;
      String? targetUrl;
      for (final Object? item in rawAttachments) {
        if (item is! Map<Object?, Object?>) continue;
        final String filename = (item['filename'] ?? '').toString();
        final String url = (item['url'] ?? '').toString().trim();
        if (url.isNotEmpty && matcher(filename)) {
          targetUrl = url;
          break;
        }
      }
      if (targetUrl == null || targetUrl.isEmpty) return;

      final Uint8List payload = Uint8List.fromList(
        utf8.encode(
          jsonEncode(<String, Object?>{
            'username': '$appName Autotest Kit',
            'content': '$label\n```\n$targetUrl\n```',
          }),
        ),
      );
      final HttpClientRequest req = await client.postUrl(baseUri);
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      req.contentLength = payload.length;
      req.add(payload);
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 15));
      await res.drain<void>();
    } on Object {
      // Best-effort UX helper; never fail the primary upload if follow-up fails.
    }
  }

  String _truncate(String s, int maxLen) {
    if (s.length <= maxLen) return s;
    return '${s.substring(0, maxLen - 3)}...';
  }
}

class _MultipartAttachment {
  const _MultipartAttachment({
    required this.filename,
    required this.contentType,
    required this.bytes,
  });

  final String filename;
  final String contentType;
  final Uint8List bytes;
}
