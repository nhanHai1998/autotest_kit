import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() async {
    await AutoTestKit.disable();
  });

  testWidgets(
    'replay auto-scrolls the list to find an off-screen item (down, then back up)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final SemanticsHandle semantics = tester.ensureSemantics();

      await AutoTestKit.init(
        const AutoTestKitConfig(
          enabled: true,
          appId: 'dev.test.scroll_find',
          appName: 'Scroll Find Test',
        ),
      );
      await AutoTestKit.savedCases.clearAll();
      AutoTestKit.replayer.stop();
      AutoTestKit.replayer.stepWaitTimeout = const Duration(seconds: 60);
      AutoTestKit.replayer.pauseOnFailure.value = false;
      addTearDown(() {
        AutoTestKit.replayer.pauseOnFailure.value = true;
        AutoTestKit.replayer.stepWaitTimeout = const Duration(seconds: 10);
        AutoTestKit.replayer.stop();
      });

      final List<int> taps = <int>[];
      final ScrollController scroll = ScrollController();
      addTearDown(scroll.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) =>
              AutoTestKit.wrap(child: child!),
          home: Scaffold(
            body: ListView.builder(
              controller: scroll,
              itemCount: 60,
              itemExtent: 64,
              itemBuilder: (BuildContext _, int i) => AutoTestKey(
                id: 'item_btn_$i',
                enabled: true,
                child: ElevatedButton(
                  onPressed: () => taps.add(i),
                  child: Text('Món $i'),
                ),
              ),
            ),
          ),
        ),
      );

      SavedTestCaseModel caseFor(String key, String code) => SavedTestCaseModel(
            id: 'case_$code',
            caseCode: code,
            title: 'Tìm $key',
            expectedResult: '',
            createdAtIso: '2026-12-24T08:00:00Z',
            steps: <RecordedStepModel>[
              RecordedStepModel(
                stepIndex: 1,
                timestampIso: '',
                actionType: RecordedActionType.tap,
                route: '/',
                semanticsId: key,
                fallbackLabel: '',
              ),
            ],
          );

      Future<void> runCase(SavedTestCaseModel c) async {
        final Future<void> run = AutoTestKit.replayer.startQueue(
          <SavedTestCaseModel>[c],
        );
        for (var i = 0; i < 900; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (AutoTestKit.replayer.state.value.phase ==
              ReplayPhase.waitingTester) {
            break;
          }
        }
        await run;
      }

      // 1. Item far below the fold -> must scroll DOWN and tap exactly it.
      await runCase(caseFor('item_btn_40', 'TC_SCROLL_DOWN'));
      expect(taps, <int>[40]);
      expect(scroll.offset, greaterThan(0));
      expect(AutoTestKit.replayer.state.value.stepFailures, isEmpty);

      // 2. Item now ABOVE the viewport -> must scroll back UP (not give up).
      AutoTestKit.replayer.stop();
      await tester.pump();
      await runCase(caseFor('item_btn_2', 'TC_SCROLL_UP'));
      expect(taps, <int>[40, 2]);
      expect(AutoTestKit.replayer.state.value.stepFailures, isEmpty);

      // 3. Item that does not exist -> fails cleanly, taps nothing else.
      AutoTestKit.replayer.stop();
      await tester.pump();
      await runCase(caseFor('item_btn_999', 'TC_SCROLL_MISSING'));
      expect(taps, <int>[40, 2]);
      expect(AutoTestKit.replayer.state.value.stepFailures, isNotEmpty);
      AutoTestKit.replayer.stop();
      await tester.pump();
      semantics.dispose();
      await AutoTestKit.disable();
    },
  );
}
