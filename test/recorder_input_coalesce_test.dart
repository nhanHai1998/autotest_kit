import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/autotest_kit.dart';

void main() {
  testWidgets(
    'typing on custom in-app numpad while TextField stays focused emits 1 input step with no phantom dismiss_overlay',
    (WidgetTester tester) async {
      final TextEditingController ctrl = TextEditingController(text: '50.600');
      addTearDown(ctrl.dispose);
      final FocusNode focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      final AutoTestActionRecorder recorder = AutoTestActionRecorder(
        config: const AutoTestKitConfig(
          appId: 'test.app',
          appName: 'Test',
          environment: 'dev',
        ),
        apiInspector: AutoTestApiInspector(),
      );
      addTearDown(recorder.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                Semantics(
                  identifier: 'a_gc_paymentpage_inp_payment_receive_money',
                  container: true,
                  child: TextField(
                    controller: ctrl,
                    focusNode: focusNode,
                  ),
                ),
                // Simulated unlabeled custom numpad buttons (no Semantics label)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => ctrl.text = '',
                  child: const SizedBox(width: 80, height: 48),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => ctrl.text = '30.600',
                  child: const SizedBox(width: 80, height: 48),
                ),
                Semantics(
                  identifier: 'a_gc_paymentpage_btn_confirm',
                  button: true,
                  container: true,
                  child: TextButton(
                    onPressed: () => focusNode.unfocus(),
                    child: const Text('Xác nhận'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      recorder.recordRouteChange('/~A_GC/PAYMENTPAGE');
      recorder.startRecording();

      // Focus the field first
      focusNode.requestFocus();
      await tester.pump();
      recorder.handlePointerDown(const Offset(200, 200));
      // Simulate custom numpad delete -> '' -> '3' -> '30' -> '306' -> '30.600'
      ctrl.text = '';
      await tester.pump();
      recorder.handlePointerUp(const Offset(200, 200));

      ctrl.text = '3';
      await tester.pump();
      recorder.handlePointerDown(const Offset(200, 220));
      recorder.handlePointerUp(const Offset(200, 220));

      ctrl.text = '30.600';
      await tester.pump();
      recorder.handlePointerDown(const Offset(200, 240));
      recorder.handlePointerUp(const Offset(200, 240));

      recorder.stopRecording();
      final RecordedSessionModel session = recorder.buildSession(
        sessionName: 'payment_test',
        testerName: 'QA',
        deviceSummary: 'Tablet',
      );

      final List<RecordedStepModel> inputs = session.steps
          .where((RecordedStepModel s) => s.actionType == RecordedActionType.input)
          .toList();
      final List<RecordedStepModel> dismisses = session.steps
          .where(
            (RecordedStepModel s) =>
                s.actionType == RecordedActionType.dismissOverlay,
          )
          .toList();

      expect(dismisses, isEmpty);
      expect(inputs.length, 1);
      expect(inputs.single.textValue, '30.600');
    },
  );

  testWidgets(
    'StepSelectionToolbar shows Báo lỗi button when steps are selected',
    (WidgetTester tester) async {
      var reported = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StepSelectionToolbar(
              totalCount: 5,
              selectedCount: 2,
              onToggleSelectAll: () {},
              onDeleteSelected: () {},
              onReportSteps: () => reported = true,
            ),
          ),
        ),
      );

      final Finder btn = find.text('Báo lỗi (2 bước)');
      expect(btn, findsOneWidget);
      await tester.tap(btn);
      await tester.pump();
      expect(reported, isTrue);
    },
  );
}
