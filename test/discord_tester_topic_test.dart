import 'dart:convert';
import 'dart:io';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter_test/flutter_test.dart';

ReportChannelModel _forum({String threadName = 'Tester {tester}', String url = 'http://x/'}) =>
    ReportChannelModel(
      id: 'ch_forum',
      kind: ReportChannelKind.discord,
      name: 'Forum QA',
      url: url,
      threadName: threadName,
    );

/// Minimal fake Discord: `forum` mode accepts `thread_name` and returns the new
/// topic id, normal mode rejects it with 400 (like a non-forum text channel).
Future<(HttpServer, List<String>)> _fakeDiscord({required bool forum}) async {
  final HttpServer server =
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final List<String> bodies = <String>[];
  server.listen((HttpRequest req) async {
    final String body = await utf8.decoder.bind(req).join();
    bodies.add(body);
    final bool wantsThread = body.contains('thread_name');
    if (wantsThread && !forum) {
      req.response.statusCode = 400;
      req.response.write('{"message":"Webhooks can only create threads in forum channels"}');
    } else {
      req.response.statusCode = 200;
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(<String, Object?>{
        'id': '1',
        'channel_id': wantsThread ? '777000111222333444' : '555',
        'attachments': <Object?>[],
      }));
    }
    await req.response.close();
  });
  return (server, bodies);
}

void main() {
  test('{tester} in the topic name is replaced per tester', () {
    final ReportChannelModel c = _forum();
    expect(c.resolvedThreadName('Tèo'), 'Tester Tèo');
    expect(c.resolvedThreadName('  '), 'Tester Tester');
    expect(_forum(threadName: '').resolvedThreadName('Tèo'), isEmpty);
    expect(
      _forum(threadName: 'Chung').resolvedThreadName('Tèo'),
      'Chung',
    );
  });

  test('learnForumThreads stores the topic id and keeps everything else', () {
    final ReportChannelModel c = _forum();
    final AutoTestRuntimeSettings s = AutoTestRuntimeSettings(
      testerName: 'Tèo',
      channels: <ReportChannelModel>[c],
      loginCaseId: 'login_case',
      activeAccountId: 'acc1',
      testAccounts: const <TestAccountProfileModel>[
        TestAccountProfileModel(id: 'acc1', label: 'Nick 1'),
      ],
    );
    final AutoTestRuntimeSettings? next = s.learnForumThreads(
      sentTo: <ReportChannelModel>[c],
      results: const <AutoTestReportResult>[
        AutoTestReportResult(
          reporterId: 'Forum QA',
          success: true,
          message: 'ok',
          referenceKey: '777000111222333444',
        ),
      ],
    );
    expect(next, isNotNull);
    expect(next!.channels.single.threadId, '777000111222333444');
    // Regression: the old save path rebuilt settings from scratch and lost these.
    expect(next.testAccounts, hasLength(1));
    expect(next.activeAccountId, 'acc1');
    expect(next.loginCaseId, 'login_case');
    expect(next.testerName, 'Tèo');

    // Already bound -> nothing to learn (reuses the same topic).
    expect(
      next.learnForumThreads(
        sentTo: next.channels,
        results: const <AutoTestReportResult>[],
      ),
      isNull,
    );
  });

  test('forum webhook: first send creates the tester topic and returns its id',
      () async {
    final (HttpServer server, List<String> bodies) = await _fakeDiscord(forum: true);
    addTearDown(() => server.close(force: true));
    final AutoTestReportResult r = await const DiscordWebhookReporter().sendPing(
      webhookUrl: 'http://127.0.0.1:${server.port}/api/webhooks/1/abc',
      testerName: 'Tèo',
      appName: 'EasyPOS',
      threadName: _forum().resolvedThreadName('Tèo'),
    );
    expect(r.success, isTrue, reason: r.message);
    expect(r.referenceKey, '777000111222333444');
    expect(bodies.single, contains('Tester Tèo'));
  });

  test('normal text channel (not a forum) still receives the report', () async {
    final (HttpServer server, List<String> bodies) = await _fakeDiscord(forum: false);
    addTearDown(() => server.close(force: true));
    final AutoTestReportResult r = await const DiscordWebhookReporter().sendPing(
      webhookUrl: 'http://127.0.0.1:${server.port}/api/webhooks/1/abc',
      testerName: 'Tèo',
      appName: 'EasyPOS',
      threadName: 'Tester Tèo',
    );
    expect(r.success, isTrue, reason: r.message);
    expect(bodies, hasLength(2)); // rejected topic attempt, then plain post
    expect(bodies.last, isNot(contains('thread_name')));
    expect(r.referenceKey, isEmpty);
  });
}
