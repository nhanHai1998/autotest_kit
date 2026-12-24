import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {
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

    await tester.tap(find.text('Chậm'));
    await tester.pump();
    expect(pace.value, ReplayPace.slow);

    await tester.tap(find.text('⏸ Tạm dừng'));
    await tester.pump();
    expect(paused.value, isTrue);
    expect(find.text('▶ Tiếp tục'), findsOneWidget);
  });
}
