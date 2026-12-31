import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {
  failureBannerTests();
  test('pace delays grow from fast to slow', () {
    expect(ReplayPace.fast.delay, Duration.zero);
    expect(ReplayPace.normal.delay, greaterThan(Duration.zero));
    expect(ReplayPace.slow.delay, greaterThan(ReplayPace.normal.delay));
  });

  testWidgets('running card chips change pace and toggle pause',
      (WidgetTester tester) async {
    final ValueNotifier<ReplayPace> pace =
        ValueNotifier<ReplayPace>(ReplayPace.fast);
    final ValueNotifier<bool> paused = ValueNotifier<bool>(false);
    addTearDown(pace.dispose);
    addTearDown(paused.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReplayRunningCard(
            state: const ReplayState(),
            onStop: () {},
            pace: pace,
            paused: paused,
          ),
        ),
      ),
    );

    // Cycle pace pill: Nhanh -> Vừa -> Chậm
    await tester.tap(find.text('Nhanh'));
    await tester.pump();
    expect(pace.value, ReplayPace.normal);
    await tester.tap(find.text('Vừa'));
    await tester.pump();
    expect(pace.value, ReplayPace.slow);

    await tester.tap(find.text('Tạm dừng'));
    await tester.pump();
    expect(paused.value, isTrue);
    expect(find.text('Tiếp tục'), findsOneWidget);
  });
}

void failureBannerTests() {
  testWidgets('failure banner shows error and reports tester choice',
      (WidgetTester tester) async {
    final ValueNotifier<String> notice = ValueNotifier<String>('');
    final List<ReplayFailureChoice> picked = <ReplayFailureChoice>[];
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
            failureNotice: notice,
            onFailureChoice: picked.add,
          ),
        ),
      ),
    );
    expect(find.textContaining('Đã dừng vì bước bị lỗi'), findsNothing);

    notice.value = 'Bước 9: Không tìm thấy Key X';
    await tester.pump();
    expect(find.textContaining('Bước 9: Không tìm thấy Key X'), findsOneWidget);

    await tester.tap(find.text('↻ Thử lại bước'));
    await tester.tap(find.text('⏭ Bỏ qua, chạy tiếp'));
    await tester.tap(find.text('⏹ Dừng case'));
    expect(picked, <ReplayFailureChoice>[
      ReplayFailureChoice.retry,
      ReplayFailureChoice.skip,
      ReplayFailureChoice.stop,
    ]);
  });
}
