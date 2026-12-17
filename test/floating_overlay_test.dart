import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AutoTestFloatingOverlay widget test', () {
    testWidgets('expands from docked edge handle and records Semantics ID', (
      WidgetTester tester,
    ) async {
      await AutoTestKit.init(
        const AutoTestKitConfig(
          enabled: true,
          appId: 'dev.test.widget',
          appName: 'Widget Test',
        ),
      );
      AutoTestKit.recorder.stopRecording();

      var tapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) {
            return AutoTestKit.wrap(child: child!);
          },
          home: Scaffold(
            body: Center(
              child: AutoTestKey(
                id: 'home_btn_create_order',
                enabled: true,
                child: ElevatedButton(
                  onPressed: () => tapped++,
                  child: const Text('Create Order'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Ghi'), findsOneWidget);
      expect(find.text('Báo lỗi'), findsOneWidget);

      await tester.tap(find.text('Ghi'));
      await tester.pumpAndSettle();
      expect(AutoTestKit.recorder.isRecording.value, isTrue);

      await tester.tap(find.text('Create Order'));
      await tester.pumpAndSettle();

      expect(tapped, 1);
      expect(AutoTestKit.recorder.steps, isNotEmpty);
      expect(
        AutoTestKit.recorder.steps.last.semanticsId,
        'home_btn_create_order',
      );
      expect(AutoTestKit.recorder.steps.last.missingTestId, isFalse);

      // Pause while QA reports a UI bug mid-case: internal actions are ignored.
      AutoTestKit.recorder.setPaused(true);
      AutoTestKit.recorder.recordRouteChange('/internal/bug_annotator');
      AutoTestKit.recorder.addBugReport(
        const RecordedBugModel(
          title: 'Nút lệch chữ',
          category: BugCategory.uiLayout,
          severity: BugSeverity.medium,
          description: 'Lệch padding phải',
          route: '/home',
          timestampIso: '2026-12-17T11:18:00Z',
        ),
      );
      AutoTestKit.recorder.setPaused(false);

      // Resume recording the same test case seamlessly!
      await tester.tap(find.text('Create Order'));
      await tester.pumpAndSettle();

      expect(AutoTestKit.recorder.isRecording.value, isTrue);
      expect(tapped, 2);
      expect(
        AutoTestKit.recorder.steps.map((RecordedStepModel s) => s.actionType),
        <RecordedActionType>[
          RecordedActionType.tap,
          RecordedActionType.bugMark,
          RecordedActionType.tap,
        ],
      );
      expect(AutoTestKit.recorder.bugs.length, 1);

      // Verify live screen key map snapshot captures Semantics IDs cleanly.
      final ScreenSnapshotModel snap =
          AutoTestKit.recorder.captureCurrentScreen(trigger: 'manual_scan');
      expect(snap.keys['home_btn_create_order'], 'Create Order');
      expect(AutoTestKit.recorder.screenSnapshots.isNotEmpty, isTrue);

      AutoTestKit.recorder.stopRecording();
    });

    testWidgets('wrap returns child untouched when enabled is false', (
      WidgetTester tester,
    ) async {
      await AutoTestKit.init(
        const AutoTestKitConfig(
          enabled: false,
          appId: 'dev.test.disabled',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) {
            return AutoTestKit.wrap(enabled: false, child: child!);
          },
          home: const Scaffold(body: Text('Clean Prod App')),
        ),
      );

      expect(find.text('Clean Prod App'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      expect(AutoTestKit.isEnabled, isFalse);
      expect(AutoTestKit.apiInspector.isEnabled, isFalse);
      expect(AutoTestKit.recorder.isEnabled, isFalse);
    });
  });
}
