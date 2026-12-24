part of 'discord_webhook_reporter.dart';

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

Future<AutoTestReportResult> _postDiscordMultipart({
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
          'thread_name': _truncateDiscordText(cleanThreadName, 100),
        }
      : payloadJson;

  final bool waitForResponse =
      copyableFilenameMatcher != null || creatingForumThread;
  final Uri uri = DiscordWebhookReporter.buildWebhookUri(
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
        final Uri followUpUri = DiscordWebhookReporter.buildWebhookUri(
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
    if (creatingForumThread && res.statusCode == 400) {
      // The webhook belongs to a normal text channel (not a Forum): it rejects
      // `thread_name`. Never lose the report - post it without a topic.
      client.close(force: true);
      return _postDiscordMultipart(
        webhookUrl: webhookUrl,
        payloadJson: payloadJson,
        files: files,
        copyableFilenameMatcher: copyableFilenameMatcher,
        copyableLabel: copyableLabel,
        appName: appName,
      );
    }
    return AutoTestReportResult(
      reporterId: 'discord',
      success: false,
      message:
          'Discord HTTP ${res.statusCode}: ${_truncateDiscordText(resBody, 200)}',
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
