import 'package:autotest_kit/autotest_kit.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  swipePathTests();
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
          .where(
              (RecordedStepModel s) => s.actionType == RecordedActionType.tap)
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
      await tester.tap(find.byWidgetPredicate(
          (Widget w) => w is TextField && w.controller == prefilledCtrl));
      await tester.pump();

      // 2. Focus second field, type immediately, and tap Save right away (0ms wait!).
      await tester.tap(find.byWidgetPredicate(
          (Widget w) => w is TextField && w.controller == fastCtrl));
      await tester.pump();
      await tester.enterText(
        find.byWidgetPredicate(
            (Widget w) => w is TextField && w.controller == fastCtrl),
        '50000',
      );
      await tester.tap(find.text('Lưu'));
      await tester.pump();

      final List<RecordedStepModel> steps = AutoTestKit.recorder.steps;
      AutoTestKit.recorder.stopRecording();

      final List<RecordedStepModel> inputs = steps
          .where(
              (RecordedStepModel s) => s.actionType == RecordedActionType.input)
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

  test('handlePointerCancel prevents next tap from turning into a fake swipe',
      () {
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
      recorder.steps.where(
          (RecordedStepModel s) => s.actionType == RecordedActionType.swipe),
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

  testWidgets(
    'tapping minus icon inside keyed quantity stepper records qty_minus and replays decrement (not plus)',
    (WidgetTester tester) async {
      await AutoTestKit.init(
        const AutoTestKitConfig(
          enabled: true,
          appId: 'vn.test.app',
          appName: 'TestPOS',
        ),
      );
      int qty = 1;
      final TextEditingController qtyCtrl = TextEditingController(text: '1');
      addTearDown(qtyCtrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) =>
              AutoTestKit.wrap(child: child!),
          home: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) => Scaffold(
              body: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: Semantics(
                    container: true,
                    identifier: 'app_order_createorder_inp_quantity_sp2584',
                    child: SizedBox(
                      width: 140,
                      height: 44,
                      child: Row(
                        children: <Widget>[
                          Semantics(
                            container: true,
                            identifier:
                                'app_order_createorder_qty_minus_sp2584',
                            button: true,
                            onTap: () => setState(() {
                              qty--;
                              qtyCtrl.text = '$qty';
                            }),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() {
                                qty--;
                                qtyCtrl.text = '$qty';
                              }),
                              child: const SizedBox(
                                width: 40,
                                height: 44,
                                child: Icon(Icons.remove),
                              ),
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: qtyCtrl,
                              textAlign: TextAlign.center,
                            ),
                          ),
                          Semantics(
                            container: true,
                            identifier: 'app_order_createorder_qty_plus_sp2584',
                            button: true,
                            onTap: () => setState(() {
                              qty++;
                              qtyCtrl.text = '$qty';
                            }),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() {
                                qty++;
                                qtyCtrl.text = '$qty';
                              }),
                              child: const SizedBox(
                                width: 40,
                                height: 44,
                                child: Icon(Icons.add),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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

      await tester.tap(find.byIcon(Icons.remove));
      await tester.pumpAndSettle();

      final List<RecordedStepModel> taps = AutoTestKit.recorder.steps
          .where(
              (RecordedStepModel s) => s.actionType == RecordedActionType.tap)
          .toList();
      AutoTestKit.recorder.stopRecording();

      expect(qty, 0);
      expect(taps, hasLength(1));
      expect(taps.first.semanticsId, 'app_order_createorder_qty_minus_sp2584');
      // Keyed semantic taps must NOT store screen-relative tapPointPercent.
      expect(taps.first.tapPointPercent, isEmpty);
      // Exact in-widget spot is stored so replay can tap the same place.
      expect(
          taps.first.tapLocalPercent, matches(RegExp(r'^\d+\.\d%,\d+\.\d%$')));

      // Replay the recorded step from qty=1 and verify it decrements to 0
      // (never tapping the right-side '+' button!).
      qty = 1;
      qtyCtrl.text = '1';
      await tester.pumpAndSettle();
      final SemanticsHandle replaySemantics = tester.ensureSemantics();
      try {
        final ReplayTargetResolver resolver = ReplayTargetResolver(
          driver: ReplayPointerDriver(
            tapIndicator: ValueNotifier<Offset?>(null),
            dispatchingPointer: ValueNotifier<bool>(false),
          ),
        );
        final ({Offset? point, VisualKeyItem? item, String? error})? resolved =
            await tester.runAsync(() => resolver.waitForStepPoint(
                  step: taps.first,
                  timeout: const Duration(seconds: 2),
                  isCancelled: () => false,
                  onWaitingStatus: (_) {},
                ));
        expect(resolved, isNotNull);
        expect(resolved!.error, isNull);
        expect(resolved.point, isNotNull);
        await tester.tapAt(resolved.point!);
        await tester.pumpAndSettle();
        expect(qty, 0);
      } finally {
        replaySemantics.dispose();
      }
    },
  );

  testWidgets(
    'large keyed non-interactive wrapper does not swallow small unkeyed close icon button',
    (WidgetTester tester) async {
      await AutoTestKit.init(
        const AutoTestKitConfig(
          enabled: true,
          appId: 'vn.test.app',
          appName: 'TestPOS',
        ),
      );
      bool closed = false;

      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) =>
              AutoTestKit.wrap(child: child!),
          home: Scaffold(
            body: Center(
              child: Semantics(
                container: true,
                identifier: 'print_preview_txt_configprint_quantitybillprint',
                label: 'Số lượng hoá đơn muốn in',
                child: SizedBox(
                  width: 500,
                  height: 500,
                  child: Stack(
                    children: <Widget>[
                      Positioned(
                        top: 8,
                        right: 8,
                        child: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => closed = true,
                        ),
                      ),
                    ],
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

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      final List<RecordedStepModel> taps = AutoTestKit.recorder.steps
          .where(
              (RecordedStepModel s) => s.actionType == RecordedActionType.tap)
          .toList();
      AutoTestKit.recorder.stopRecording();

      expect(closed, isTrue);
      expect(taps, hasLength(1));
      expect(
        taps.first.semanticsId,
        isNot('print_preview_txt_configprint_quantitybillprint'),
      );
      expect(taps.first.bounds, isNotNull);
      expect(taps.first.bounds!.width, lessThan(100));
    },
  );

  testWidgets(
    'legacy recorded tap with bounds + screen tapPointPercent resolves widget center, while YAML tapOn(id, point) resolves relative point',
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
          home: Scaffold(
            body: Center(
              child: Semantics(
                container: true,
                identifier: 'wide_target_box',
                button: true,
                onTap: () {},
                child: const SizedBox(
                  key: ValueKey<String>('wide_target'),
                  width: 200,
                  height: 60,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        final ReplayTargetResolver resolver = ReplayTargetResolver(
          driver: ReplayPointerDriver(
            tapIndicator: ValueNotifier<Offset?>(null),
            dispatchingPointer: ValueNotifier<bool>(false),
          ),
        );

        final Rect boxRect = tester.getRect(
          find.byKey(const ValueKey<String>('wide_target')),
        );

        // 1. Legacy v0.18.1 recorded step (has bounds AND screen-relative 90%,47%):
        //    must tap widget CENTER, not 90% right edge.
        final ({Offset? point, VisualKeyItem? item, String? error})? legacyRes =
            await tester.runAsync(() => resolver.waitForStepPoint(
                  step: const RecordedStepModel(
                    stepIndex: 1,
                    timestampIso: '2026-12-24T00:00:00Z',
                    actionType: RecordedActionType.tap,
                    route: '/',
                    semanticsId: 'wide_target_box',
                    tapPointPercent: '90%,47%',
                    bounds: RecordedBoundsModel(
                      left: 100,
                      top: 100,
                      right: 300,
                      bottom: 160,
                    ),
                  ),
                  timeout: const Duration(seconds: 2),
                  isCancelled: () => false,
                  onWaitingStatus: (_) {},
                ));
        expect(legacyRes!.error, isNull);
        expect(legacyRes.point!.dx, closeTo(boxRect.center.dx, 2.0));

        // 2. Explicit Maestro YAML step (bounds == null, point: '90%,50%'):
        //    must still resolve 90% relative offset inside the widget rect.
        final ({Offset? point, VisualKeyItem? item, String? error})? yamlRes =
            await tester.runAsync(() => resolver.waitForStepPoint(
                  step: const RecordedStepModel(
                    stepIndex: 2,
                    timestampIso: '2026-12-24T00:00:00Z',
                    actionType: RecordedActionType.tap,
                    route: '/',
                    semanticsId: 'wide_target_box',
                    tapPointPercent: '90%,50%',
                  ),
                  timeout: const Duration(seconds: 2),
                  isCancelled: () => false,
                  onWaitingStatus: (_) {},
                ));
        expect(yamlRes!.error, isNull);
        expect(yamlRes.point!.dx,
            closeTo(boxRect.left + boxRect.width * 0.9, 2.0));
      } finally {
        handle.dispose();
      }
    },
  );

  test(
    'short scroll nudge (>=18px), drag-and-return, and orphan pointerUp never record phantom taps',
    () {
      final AutoTestApiInspector inspector = AutoTestApiInspector(
        config: const AutoTestKitConfig(enabled: true),
      );
      final AutoTestActionRecorder recorder = AutoTestActionRecorder(
        config: const AutoTestKitConfig(enabled: true),
        apiInspector: inspector,
      );
      addTearDown(recorder.dispose);

      recorder.isRecording.value = true;

      // 1. Orphan PointerUp (e.g. from floating overlay) -> must NOT record tap.
      recorder.handlePointerUp(const Offset(200, 200), pointer: 1);

      // 2. Drag-and-return (moved 60px away then back to start) -> NOT a tap,
      // and net movement ~0 so nothing is recorded.
      recorder.handlePointerDown(const Offset(200, 200), pointer: 3);
      recorder.handlePointerMove(const Offset(200, 140), pointer: 3);
      recorder.handlePointerMove(const Offset(200, 202), pointer: 3);
      recorder.handlePointerUp(const Offset(200, 202), pointer: 3);

      expect(recorder.steps, isEmpty);

      // 3. Short 30px scroll nudge (>= kTouchSlop) is a real scroll: recorded as
      // a swipe with its exact path, NEVER as a phantom tap.
      recorder.handlePointerDown(const Offset(200, 200), pointer: 2);
      recorder.handlePointerMove(const Offset(200, 170), pointer: 2);
      recorder.handlePointerUp(const Offset(200, 170), pointer: 2);

      expect(recorder.steps, hasLength(1));
      expect(recorder.steps.first.actionType, RecordedActionType.swipe);
      expect(recorder.steps.first.swipePath, contains('>'));

      // 4. Slow drag >= 48px -> records swipe (NOT a phantom tap).
      recorder.handlePointerDown(const Offset(200, 300), pointer: 4);
      recorder.handlePointerMove(const Offset(200, 200), pointer: 4);
      recorder.handlePointerUp(const Offset(200, 200), pointer: 4);

      expect(recorder.steps, hasLength(2));
      expect(recorder.steps.last.actionType, RecordedActionType.swipe);
    },
  );

  testWidgets(
    'tap on transparent overlay scrim records dismissOverlay, not the page widget underneath',
    (WidgetTester tester) async {
      await AutoTestKit.init(
        const AutoTestKitConfig(
          enabled: true,
          appId: 'vn.test.app',
          appName: 'TestPOS',
        ),
      );
      bool scrimTapped = false;
      bool cardTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext context, Widget? child) =>
              AutoTestKit.wrap(child: child!),
          home: Scaffold(
            body: Stack(
              children: <Widget>[
                Center(
                  child: Semantics(
                    container: true,
                    identifier: 'page_card_ca_thu',
                    button: true,
                    onTap: () => cardTapped = true,
                    child: GestureDetector(
                      onTap: () => cardTapped = true,
                      child: const SizedBox(
                        width: 160,
                        height: 120,
                        child: Text('cá thu'),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => scrimTapped = true,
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
      await tester.tap(find.text('cá thu'), warnIfMissed: false);
      await tester.pumpAndSettle();

      final List<RecordedStepModel> steps = AutoTestKit.recorder.steps;
      AutoTestKit.recorder.stopRecording();

      expect(scrimTapped, isTrue);
      expect(cardTapped, isFalse);
      expect(steps, hasLength(1));
      expect(steps.first.actionType, RecordedActionType.dismissOverlay);
      expect(steps.first.semanticsId, isEmpty);
    },
  );
}

void swipePathTests() {
  test('swipe stores exact path + duration and survives JSON/YAML round-trip',
      () {
    final AutoTestActionRecorder recorder = AutoTestActionRecorder(
      config: const AutoTestKitConfig(enabled: true),
      apiInspector: AutoTestApiInspector(
        config: const AutoTestKitConfig(enabled: true),
      ),
    );
    addTearDown(recorder.dispose);
    recorder.isRecording.value = true;

    recorder.handlePointerDown(const Offset(100, 400), pointer: 1);
    recorder.handlePointerMove(const Offset(100, 100), pointer: 1);
    recorder.handlePointerUp(const Offset(100, 100), pointer: 1);

    final RecordedStepModel step = recorder.steps.single;
    expect(step.swipeDirection, 'UP');
    expect(
        RegExp(r'^[\d.]+%,[\d.]+%>[\d.]+%,[\d.]+%@\d+$')
            .hasMatch(step.swipePath),
        isTrue);

    final RecordedStepModel back = RecordedStepModel.fromJson(step.toJson());
    expect(back.swipePath, step.swipePath);

    final String yaml = DraftYamlBuilder.build(
      appId: 'vn.test.app',
      steps: <RecordedStepModel>[step],
    );
    expect(yaml, contains('path: "${step.swipePath}"'));

    final SavedTestCaseModel? parsed = MaestroYamlCaseParser.parse(
      yamlText: yaml,
      filePath: 'flow.yaml',
    );
    final RecordedStepModel parsedSwipe = parsed!.steps.firstWhere(
        (RecordedStepModel e) => e.actionType == RecordedActionType.swipe);
    expect(parsedSwipe.swipePath, step.swipePath);
  });
}
