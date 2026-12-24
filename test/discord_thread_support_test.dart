import 'dart:convert';
import 'dart:io';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Discord Thread / Forum support', () {
    test('extractDiscordThreadId parses raw ID, thread URL, and query param', () {
      expect(
        ReportChannelModel.extractDiscordThreadId('1324567890123456789'),
        '1324567890123456789',
      );
      expect(
        ReportChannelModel.extractDiscordThreadId(
          'https://discord.com/channels/111222333444555666/1324567890123456789',
        ),
        '1324567890123456789',
      );
      expect(
        ReportChannelModel.extractDiscordThreadId(
          'https://discord.com/api/webhooks/123/abc?thread_id=1324567890123456789',
        ),
        '1324567890123456789',
      );
      expect(
        ReportChannelModel.extractDiscordThreadId('not-a-thread-id'),
        '',
      );
    });

    test('ReportChannelModel preserves threadId/threadName in JSON and URL', () {
      const ReportChannelModel ch = ReportChannelModel(
        id: 'env_hai',
        kind: ReportChannelKind.discord,
        name: 'Vi ↔ Dev Hải',
        url: 'https://discord.com/api/webhooks/111/token_xyz',
        threadId: '1324567890123456789',
        threadName: 'Vi ↔ Dev Hải',
      );

      final ReportChannelModel roundTrip = ReportChannelModel.fromJson(
        ch.toJson(),
      );
      expect(roundTrip.threadId, '1324567890123456789');
      expect(roundTrip.threadName, 'Vi ↔ Dev Hải');
      expect(
        roundTrip.effectiveDiscordUrl,
        'https://discord.com/api/webhooks/111/token_xyz?thread_id=1324567890123456789',
      );
      expect(roundTrip.safeSummary, contains('Chủ đề: Vi ↔ Dev Hải'));
    });

    test('DiscordWebhookReporter posts thread_id or creates Forum thread_name', () async {
      final List<Uri> capturedUris = <Uri>[];
      final List<String> capturedBodies = <String>[];

      final HttpServer server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      addTearDown(() => server.close(force: true));

      server.listen((HttpRequest req) async {
        capturedUris.add(req.uri);
        final String raw = await utf8.decoder.bind(req).join();
        capturedBodies.add(raw);
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode(<String, Object?>{
              'id': '999999999999999999',
              'channel_id': '1400000000000000001',
            }),
          );
        await req.response.close();
      });

      final String baseUrl = 'http://127.0.0.1:${server.port}/webhooks/1/tok';

      // 1. Existing threadId -> sends ?thread_id= without thread_name
      final AutoTestReportResult resExisting =
          await const DiscordWebhookReporter().sendPing(
        webhookUrl: baseUrl,
        testerName: 'Vi',
        appName: 'Easy POS',
        threadId: '1324567890123456789',
        threadName: 'Vi ↔ Dev Hải',
      );
      expect(resExisting.success, isTrue);
      expect(capturedUris.last.queryParameters['thread_id'], '1324567890123456789');
      expect(capturedBodies.last, isNot(contains('"thread_name"')));

      // 2. No threadId + threadName -> creates Forum thread with wait=true & returns channel_id
      final AutoTestReportResult resForum =
          await const DiscordWebhookReporter().sendPing(
        webhookUrl: baseUrl,
        testerName: 'Vi',
        appName: 'Easy POS',
        threadName: 'Vi ↔ Dev Hải',
      );
      expect(resForum.success, isTrue);
      expect(capturedUris.last.queryParameters['wait'], 'true');
      expect(capturedBodies.last, contains('"thread_name":"Vi ↔ Dev Hải"'));
      expect(resForum.referenceKey, '1400000000000000001');
    });
  });
}
