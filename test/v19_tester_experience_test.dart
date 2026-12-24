import 'dart:io';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {
  test('recorder tags the step right before an API error as suspicious', () {
    const AutoTestKitConfig cfg = AutoTestKitConfig(enabled: true);
    final AutoTestApiInspector api = AutoTestApiInspector(config: cfg);
    final AutoTestActionRecorder rec =
        AutoTestActionRecorder(config: cfg, apiInspector: api);
    addTearDown(rec.dispose);
    rec.isRecording.value = true;

    rec.handlePointerDown(const Offset(100, 100), pointer: 1);
    rec.handlePointerUp(const Offset(100, 100), pointer: 1);
    expect(rec.steps, hasLength(1));
    expect(rec.steps.first.note, isEmpty);

    api.recordCall(
      method: 'POST',
      path: '/api/client/page/bill/create',
      fullUrl: 'https://x/api/client/page/bill/create',
      statusCode: 400,
      durationMs: 50,
      requestHeaders: const <String, Object?>{},
      requestBody: const <String, Object?>{},
      responseBody: const <String, Object?>{
        'status': false,
        'message': <Object?>[
          <String, Object?>{'code': 'WAREHOUSE_OVER_STOCK', 'message': 'het hang'},
        ],
      },
    );

    expect(rec.steps.first.note, startsWith('⚠️ API lỗi sau bước này'));
    expect(rec.steps.first.note, contains('400'));
  });

  test('replay prefs survive a restart (pace, pause, strict)', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('atk_prefs_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final AutoTestKitConfig cfg = AutoTestKitConfig(
      enabled: true,
      storageDirectoryProvider: () async => tmp,
    );
    final ReplayPrefsStore store = ReplayPrefsStore(cfg);
    expect(await store.load(), isNull);

    await store.save(
      const ReplayPrefs(
        pace: ReplayPace.slow,
        pauseOnFailure: false,
        strictMatch: true,
      ),
    );
    final ReplayPrefs? back = await store.load();
    expect(back!.pace, ReplayPace.slow);
    expect(back.pauseOnFailure, isFalse);
    expect(back.strictMatch, isTrue);
  });

  testWidgets('failure banner shows a short headline and expands details',
      (WidgetTester tester) async {
    final ValueNotifier<String> notice = ValueNotifier<String>(
      'Bước 4: Đã bấm nhưng màn không chuyển (đã thử bấm lại 2 lần) '
      '(nghi bị popup/màn khác che — +9 key lạ: a, b)',
    );
    addTearDown(notice.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReplayRunningCard(
            state: const ReplayState(),
            onStop: () {},
            pace: ValueNotifier<ReplayPace>(ReplayPace.fast),
            paused: ValueNotifier<bool>(false),
            pauseOnFailure: ValueNotifier<bool>(true),
            strictMatch: ValueNotifier<bool>(false),
            failureNotice: notice,
            onFailureChoice: (_) {},
          ),
        ),
      ),
    );
    expect(find.textContaining('+9 key lạ'), findsNothing);
    expect(find.text('▼ Xem thêm'), findsOneWidget);
    expect(find.text('🎯 Khớp chặt: Tắt'), findsOneWidget);

    await tester.tap(find.text('▼ Xem thêm'));
    await tester.pump();
    expect(find.textContaining('+9 key lạ'), findsOneWidget);
  });

  test('marking an API error as expected pins an error assertion after the step',
      () {
    const AutoTestKitConfig cfg = AutoTestKitConfig(enabled: true);
    final AutoTestApiInspector api = AutoTestApiInspector(config: cfg);
    final AutoTestActionRecorder rec =
        AutoTestActionRecorder(config: cfg, apiInspector: api);
    addTearDown(rec.dispose);
    rec.isRecording.value = true;

    rec.handlePointerDown(const Offset(100, 100), pointer: 1);
    rec.handlePointerUp(const Offset(100, 100), pointer: 1);
    api.recordCall(
      method: 'POST',
      path: '/api/client/page/bill/create',
      fullUrl: 'https://x/api/client/page/bill/create',
      statusCode: 400,
      durationMs: 50,
      requestHeaders: const <String, Object?>{},
      requestBody: const <String, Object?>{},
      responseBody: const <String, Object?>{'status': false},
    );
    expect(rec.steps.first.note, startsWith('⚠️'));

    rec.markApiErrorExpected(0);

    expect(rec.steps, hasLength(2));
    expect(rec.steps.first.note, startsWith('✅'));
    final RecordedStepModel pin = rec.steps[1];
    expect(pin.actionType, RecordedActionType.assertPin);
    expect(pin.assertRule, AssertRuleType.apiResponse);
    expect(pin.semanticsId, '/api/client/page/bill/create');
    expect(pin.expectedValue, 'error');
    expect(pin.stepIndex, 2);
  });
}
