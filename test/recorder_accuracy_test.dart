import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() async {
    await AutoTestKit.disable();
  });

  testWidgets(
    'records tap BEFORE routeChange with pre-navigation button ID and route',
    (WidgetTester tester) async {
      String activeRoute = '/home';
      await AutoTestKit.init(
        AutoTestKitConfig(
          enabled: true,
          appId: 'vn.test.app',
          appName: 'TestPOS',
          currentRouteProvider: () => activeRoute,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: <NavigatorObserver>[AutoTestKit.routeObserver],
          builder: (BuildContext context, Widget? child) =>
              AutoTestKit.wrap(child: child!),
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: Semantics(
                  identifier: 'home_btn_open_products',
                  button: true,
                  child: ElevatedButton(
                    onPressed: () {
                      activeRoute = '/products';
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/products'),
                          builder: (_) => Scaffold(
                            body: Center(
                              child: Semantics(
                                identifier: 'products_title',
                                child: const Text('Danh sách sản phẩm'),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Mở sản phẩm'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AutoTestKit.recorder.startRecording();
      await tester.pump();

      await tester.tap(find.text('Mở sản phẩm'));
      await tester.pumpAndSettle();

      final List<RecordedStepModel> steps = AutoTestKit.recorder.steps;
      AutoTestKit.recorder.stopRecording();

      expect(steps.length, greaterThanOrEqualTo(2));
      expect(steps[0].actionType, RecordedActionType.tap);
      expect(steps[0].semanticsId, 'home_btn_open_products');
      expect(steps[0].route, '/home');
      expect(steps[1].actionType, RecordedActionType.routeChange);
      expect(steps[1].route, '/products');
    },
  );

  testWidgets(
    'dialog tap does not punch through scrim to hidden background button',
    (WidgetTester tester) async {
      await AutoTestKit.init(
        const AutoTestKitConfig(
          enabled: true,
          appId: 'vn.test.app',
          appName: 'TestPOS',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) =>
              AutoTestKit.wrap(child: child!),
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: Semantics(
                  identifier: 'bg_hidden_button',
                  button: true,
                  child: SizedBox(
                    width: 240,
                    height: 80,
                    child: ElevatedButton(
                      onPressed: () {
                        showDialog<void>(
                          context: context,
                          builder: (BuildContext dialogCtx) => AlertDialog(
                            title: const Text('Xác nhận'),
                            content: SizedBox(
                              width: 220,
                              height: 60,
                              child: ElevatedButton(
                                onPressed: () => Navigator.of(dialogCtx).pop(),
                                child: const Text('Đồng ý trong dialog'),
                              ),
                            ),
                          ),
                        );
                      },
                      child: const Text('Mở hộp thoại'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open dialog BEFORE recording so both widgets overlap at screen center.
      await tester.tap(find.text('Mở hộp thoại'));
      await tester.pumpAndSettle();

      AutoTestKit.recorder.startRecording();
      await tester.pump();

      await tester.tap(find.text('Đồng ý trong dialog'));
      await tester.pumpAndSettle();

      final List<RecordedStepModel> taps = AutoTestKit.recorder.steps
          .where((RecordedStepModel s) => s.actionType == RecordedActionType.tap)
          .toList();
      AutoTestKit.recorder.stopRecording();

      expect(taps, hasLength(1));
      expect(taps.first.semanticsId, isNot('bg_hidden_button'));
      expect(taps.first.fallbackLabel, contains('Đồng ý trong dialog'));
    },
  );

  testWidgets(
    'captures instant fast typing (<600ms) and skips phantom input on untouched prefilled field',
    (WidgetTester tester) async {
      await AutoTestKit.init(
        const AutoTestKitConfig(
          enabled: true,
          appId: 'vn.test.app',
          appName: 'TestPOS',
        ),
      );
      final TextEditingController prefilledCtrl = TextEditingController(
        text: '4000',
      );
      final TextEditingController fastCtrl = TextEditingController();
      addTearDown(() {
        prefilledCtrl.dispose();
        fastCtrl.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) =>
              AutoTestKit.wrap(child: child!),
          home: Scaffold(
            body: Column(
              children: <Widget>[
                Semantics(
                  identifier: 'inp_prefilled',
                  child: TextField(controller: prefilledCtrl),
                ),
                Semantics(
                  identifier: 'inp_price',
                  child: TextField(controller: fastCtrl),
                ),
                Semantics(
                  identifier: 'btn_save',
                  button: true,
                  child: ElevatedButton(
                    onPressed: () {},
                    child: const Text('Lưu'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AutoTestKit.recorder.startRecording();
      await tester.pump();

      // 1. Focus prefilled field without editing -> should NOT emit phantom input step.
      await tester.tap(find.byWidgetPredicate((Widget w) => w is TextField && w.controller == prefilledCtrl));
      await tester.pump();

      // 2. Focus second field, type immediately, and tap Save right away (0ms wait!).
      await tester.tap(find.byWidgetPredicate((Widget w) => w is TextField && w.controller == fastCtrl));
      await tester.pump();
      await tester.enterText(
        find.byWidgetPredicate((Widget w) => w is TextField && w.controller == fastCtrl),
        '50000',
      );
      await tester.tap(find.text('Lưu'));
      await tester.pump();

      final List<RecordedStepModel> steps = AutoTestKit.recorder.steps;
      AutoTestKit.recorder.stopRecording();

      final List<RecordedStepModel> inputs = steps
          .where((RecordedStepModel s) => s.actionType == RecordedActionType.input)
          .toList();
      expect(inputs, hasLength(1));
      expect(inputs.first.textValue, '50000');

      final int inputIdx = steps.indexOf(inputs.first);
      final int saveIdx = steps.lastIndexWhere(
        (RecordedStepModel s) => s.semanticsId == 'btn_save',
      );
      expect(saveIdx, greaterThan(inputIdx));
    },
  );

  test('handlePointerCancel prevents next tap from turning into a fake swipe', () {
    final AutoTestApiInspector inspector = AutoTestApiInspector(
      config: const AutoTestKitConfig(enabled: true),
    );
    final AutoTestActionRecorder recorder = AutoTestActionRecorder(
      config: const AutoTestKitConfig(enabled: true),
      apiInspector: inspector,
    );
    addTearDown(recorder.dispose);

    recorder.isRecording.value = true;
    recorder.handlePointerDown(const Offset(10, 10));
    recorder.handlePointerCancel();
    recorder.handlePointerUp(const Offset(300, 300));

    expect(
      recorder.steps.where((RecordedStepModel s) => s.actionType == RecordedActionType.swipe),
      isEmpty,
    );
  });

  test('DraftYamlBuilder preserves swipe direction and tablet pane', () {
    final String yaml = DraftYamlBuilder.build(
      appId: 'vn.test.app',
      steps: const <RecordedStepModel>[
        RecordedStepModel(
          stepIndex: 1,
          timestampIso: '2026-12-24T00:00:00Z',
          actionType: RecordedActionType.swipe,
          route: '/products',
          swipeDirection: 'UP',
          swipePane: 'right',
        ),
      ],
    );
    expect(yaml, contains('- swipe:'));
    expect(yaml, contains('direction: "UP"'));
    expect(yaml, contains('pane: "right"'));
  });
}
