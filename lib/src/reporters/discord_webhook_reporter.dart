import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'autotest_reporter.dart';

part 'discord_webhook_payload_builder.dart';
part 'discord_webhook_attachments_builder.dart';
part 'discord_webhook_transport.dart';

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
    return _postDiscordMultipart(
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

    final Map<String, Object?> payloadJson = _buildReplaySummaryPayload(
      appName: appName,
      environment: environment,
      testerName: testerName,
      totalCount: totalCount,
      passedCount: passedCount,
      failedCount: failedCount,
      skippedCount: skippedCount,
      autoMode: autoMode,
      failureLines: failureLines,
    );
    final List<_MultipartAttachment> files = failureScreenshots
        .take(4)
        .map(
          (({String filename, Uint8List bytes}) shot) => _MultipartAttachment(
            filename: shot.filename,
            bytes: shot.bytes,
            contentType: 'image/png',
          ),
        )
        .toList();

    return _postDiscordMultipart(
      webhookUrl: url,
      payloadJson: payloadJson,
      files: files,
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
    return _postDiscordMultipart(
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
      copyableLabel:
          '📋 Link khôi phục cả kho ($caseCount case) — chạm Copy ở góc ô:',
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

    final ({
      Map<String, Object?> payloadJson,
      List<_MultipartAttachment> attachments,
    }) built = _buildBundlePayloadAndAttachments(bundle);

    return _postDiscordMultipart(
      webhookUrl: url,
      payloadJson: built.payloadJson,
      files: built.attachments,
      copyableFilenameMatcher: (String name) => name.endsWith('_session.json'),
      copyableLabel:
          '📋 Link nhập lẻ case này vào Kho Case — chạm Copy ở góc ô:',
      appName: bundle.session.appName,
      threadId: bundle.discordThreadId,
      threadName: bundle.discordThreadName,
    );
  }
}
