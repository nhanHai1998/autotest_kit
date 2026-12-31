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
      expect(find.text('Ghi test'), findsOneWidget);
      expect(find.text('Báo lỗi'), findsOneWidget);

      await tester.tap(find.text('Ghi test'));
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
      expect(AutoTestKit.recorder.steps.last.fallbackLabel, 'Create Order');
      expect(AutoTestKit.recorder.steps.last.humanAction, 'Chạm "Create Order"');
      expect(AutoTestKit.recorder.steps.last.hasKey, isTrue);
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

    testWidgets(
      'Soi Key X-Ray works without recording and detects keyed + missing widgets',
      (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(
            enabled: true,
            appId: 'dev.test.xray',
            appName: 'X-Ray Test',
          ),
        );
        AutoTestKit.recorder.stopRecording();

        await tester.pumpWidget(
          MaterialApp(
            builder: (BuildContext context, Widget? child) {
              return AutoTestKit.wrap(child: child!);
            },
            home: Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  AutoTestKey(
                    id: 'order_btn_pay',
                    enabled: true,
                    child: ElevatedButton(
                      onPressed: () {},
                      child: const Text('Thanh toán'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () {},
                    child: const Text('Hủy đơn'),
                  ),
                  const SizedBox(height: 16),
                  const Text('125.000đ'),
                ],
              ),
            ),
          ),
        );

        // Expand control bar without starting a recording session -> open More tools sheet -> Soi mã màn hình (Key).
        await tester.tap(find.byIcon(Icons.chevron_left_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Thêm'), findsOneWidget);
        await tester.tap(find.text('Thêm'));
        await tester.pumpAndSettle();
        expect(find.text('Soi mã màn hình (Key)'), findsOneWidget);

        // Tap Soi mã màn hình (Key) -> opens live X-Ray overlay showing keyed + missing counts.
        await tester.tap(find.text('Soi mã màn hình (Key)'));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        // Verify programmatic scanner and auto-key suggestion for Dev.
        final List<VisualKeyItem> items =
            AutoTestKit.recorder.captureVisualKeyItems();
        final List<VisualKeyItem> missingList =
            items.where((VisualKeyItem e) => !e.hasKey).toList();
        expect(
          missingList.map((VisualKeyItem e) => '${e.label}@${e.rect}').toList(),
          hasLength(2),
        );
        final VisualKeyItem dynamicMoney = missingList.firstWhere(
          (VisualKeyItem e) => e.label == '125.000đ',
        );
        expect(dynamicMoney.isDynamicValue, isTrue);
        expect(dynamicMoney.suggestKey('/order'), 'order_res_amount');

        expect(find.text('Soi Key UI'), findsOneWidget);
        expect(find.text('1 có Key'), findsOneWidget);
        expect(find.text('2 thiếu'), findsOneWidget);
        expect(find.text('Gửi Dev (2)'), findsOneWidget);

        // Drag the HUD downward so it never blocks top AppBar elements.
        final Offset beforeDrag = tester.getTopLeft(find.text('Soi Key UI'));
        await tester.drag(find.text('Soi Key UI'), const Offset(0, 220));
        await tester.pumpAndSettle();
        final Offset afterDrag = tester.getTopLeft(find.text('Soi Key UI'));
        expect(afterDrag.dy, greaterThan(beforeDrag.dy + 150));

        // Collapse HUD to compact draggable pill and expand back.
        await tester.tap(find.bySemanticsLabel('Thu gọn bảng'));
        await tester.pumpAndSettle();
        expect(find.text('Soi Key UI'), findsNothing);
        expect(find.text('1 có'), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('Mở rộng bảng Soi Key'));
        await tester.pumpAndSettle();
        expect(find.text('Soi Key UI'), findsOneWidget);

        final VisualKeyItem keyed =
            items.firstWhere((VisualKeyItem e) => e.hasKey);
        final VisualKeyItem missing = missingList.first;
        expect(keyed.identifier, 'order_btn_pay');
        expect(keyed.rect.width, greaterThan(0));
        expect(missing.label, 'Hủy đơn');
        expect(missing.isInteractive, isTrue);
        expect(missing.suggestKey('/create-order'), 'create_order_tap_huy_don');
      },
    );

    testWidgets(
      'BugAnnotatorPage warns when no webhook channel is connected instead of silently dropping',
      (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(
            enabled: true,
            appId: 'dev.test.no_channel',
            appName: 'No Channel Test',
          ),
        );
        await AutoTestKit.saveSettings(const AutoTestRuntimeSettings());

        await tester.pumpWidget(
          const MaterialApp(
            home: BugAnnotatorPage(
              capturedImage: null,
              route: '/checkout',
              deviceSummary: 'Tablet 1280x800',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chưa gắn Webhook · Bấm để gắn'), findsOneWidget);
        await tester.tap(find.text('Chưa gắn Webhook · Bấm để gắn'));
        await tester.pumpAndSettle();

        expect(find.text('Chưa gắn kênh nhận báo cáo'), findsOneWidget);
        expect(find.text('Gắn Webhook ngay'), findsOneWidget);
        expect(find.text('Chỉ lưu trên máy'), findsOneWidget);
      },
    );

    testWidgets(
      'InAppReplayEngine replays saved tap case on-device and prompts Tester verdict',
      (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(
            enabled: true,
            appId: 'dev.test.replay',
            appName: 'On-Device Replay Test',
          ),
        );
        await AutoTestKit.savedCases.clearAll();
        AutoTestKit.replayer.stop();

        var payTapCount = 0;
        await tester.pumpWidget(
          MaterialApp(
            builder: (BuildContext context, Widget? child) {
              return AutoTestKit.wrap(child: child!);
            },
            home: Scaffold(
              body: Center(
                child: AutoTestKey(
                  id: 'replay_btn_pay',
                  enabled: true,
                  child: ElevatedButton(
                    onPressed: () => payTapCount++,
                    child: const Text('Thanh toán ngay'),
                  ),
                ),
              ),
            ),
          ),
        );

        final SavedTestCaseModel savedCase = SavedTestCaseModel(
          id: 'case_replay_1',
          caseCode: 'TC_PAY_01',
          title: 'Kiểm tra nút Thanh toán',
          expectedResult: 'Bấm Thanh toán tăng số lần bấm',
          createdAtIso: '2026-12-17T15:55:00Z',
          status: SavedCaseStatus.failed,
          steps: const <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-17T15:55:00Z',
              actionType: RecordedActionType.tap,
              route: '/',
              semanticsId: 'replay_btn_pay',
              fallbackLabel: 'Thanh toán ngay',
            ),
          ],
        );
        await AutoTestKit.savedCases.upsert(savedCase);

        // Start on-device replay directly without ADB/PC.
        final Future<void> runFuture = AutoTestKit.replayer.startQueue(
          <SavedTestCaseModel>[savedCase],
        );
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (AutoTestKit.replayer.state.value.phase ==
              ReplayPhase.waitingTester) {
            break;
          }
        }
        await runFuture;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(payTapCount, 1);
        expect(AutoTestKit.replayer.state.value.phase, ReplayPhase.waitingTester);
        expect(find.text('Đúng rồi'), findsOneWidget);
        expect(find.text('Vẫn lỗi'), findsOneWidget);

        // Tester taps "Đúng rồi" -> verdict saved as passed!
        await tester.tap(find.text('Đúng rồi'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump();

        expect(AutoTestKit.replayer.state.value.phase, ReplayPhase.completed);
        expect(
          AutoTestKit.savedCases.cases.value.first.status,
          SavedCaseStatus.passed,
        );
        AutoTestKit.replayer.stop();
        await tester.pump();
      },
    );

    testWidgets(
      'InAppReplayEngine strictly waits for delayed Semantics Key and NEVER blindly taps wrong label or stale coordinates',
      (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(
            enabled: true,
            appId: 'dev.test.strict_wait',
            appName: 'Strict Wait Test',
          ),
        );
        await AutoTestKit.savedCases.clearAll();
        AutoTestKit.replayer.stop();
        AutoTestKit.replayer.stepWaitTimeout = const Duration(milliseconds: 900);
        // This test expects the unattended behaviour (fail & keep going).
        AutoTestKit.replayer.pauseOnFailure.value = false;
        addTearDown(() {
          AutoTestKit.replayer.pauseOnFailure.value = true;
          AutoTestKit.replayer.stepWaitTimeout = const Duration(seconds: 10);
          AutoTestKit.replayer.stop();
        });

        var decoyTaps = 0;
        var realSaveTaps = 0;
        late StateSetter setHostState;
        var showRealSave = false;

        await tester.pumpWidget(
          MaterialApp(
            builder: (BuildContext context, Widget? child) {
              return AutoTestKit.wrap(child: child!);
            },
            home: StatefulBuilder(
              builder: (BuildContext ctx, StateSetter setState) {
                setHostState = setState;
                return Scaffold(
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        ElevatedButton(
                          onPressed: () => decoyTaps++,
                          child: const Text('Lưu nháp'),
                        ),
                        const SizedBox(height: 24),
                        if (showRealSave)
                          AutoTestKey(
                            id: 'product_btn_save',
                            enabled: true,
                            child: ElevatedButton(
                              onPressed: () => realSaveTaps++,
                              child: const Text('Lưu'),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );

        final SavedTestCaseModel tcDelayed = SavedTestCaseModel(
          id: 'case_delayed_key',
          caseCode: 'TC_WAIT_01',
          title: 'Chờ nút Lưu hiện sau API',
          expectedResult: 'Chỉ bấm đúng product_btn_save',
          createdAtIso: '2026-12-18T08:06:00Z',
          steps: const <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '',
              actionType: RecordedActionType.tap,
              route: '/',
              semanticsId: 'product_btn_save',
              fallbackLabel: 'Lưu',
              tapPointPercent: '50%,50%',
            ),
          ],
        );

        // Start replay BEFORE `product_btn_save` is mounted!
        final Future<void> runFuture = AutoTestKit.replayer.startQueue(
          <SavedTestCaseModel>[tcDelayed],
        );
        // Pump 400ms while only "Lưu nháp" exists -> must NOT tap decoy!
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(decoyTaps, 0);
        expect(realSaveTaps, 0);

        // Now API finishes and mounts `product_btn_save`!
        setHostState(() => showRealSave = true);
        for (var i = 0; i < 25; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (AutoTestKit.replayer.state.value.phase ==
              ReplayPhase.waitingTester) {
            break;
          }
        }
        await runFuture;
        expect(decoyTaps, 0);
        expect(realSaveTaps, 1);
        expect(AutoTestKit.replayer.state.value.stepFailures, isEmpty);

        // Part 2: When a keyed button NEVER appears, must FAIL cleanly (zero blind taps!).
        AutoTestKit.replayer.stop();
        await tester.pump();
        AutoTestKit.replayer.stepWaitTimeout = const Duration(milliseconds: 500);
        final SavedTestCaseModel tcMissing = SavedTestCaseModel(
          id: 'case_missing_key',
          caseCode: 'TC_WAIT_02',
          title: 'Nút không tồn tại',
          expectedResult: '',
          createdAtIso: '2026-12-18T08:06:00Z',
          steps: const <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '',
              actionType: RecordedActionType.tap,
              route: '/',
              semanticsId: 'never_appears_key',
              fallbackLabel: 'Lưu',
              tapPointPercent: '50%,50%',
            ),
          ],
        );
        final Future<void> failFuture = AutoTestKit.replayer.startQueue(
          <SavedTestCaseModel>[tcMissing],
        );
        for (var i = 0; i < 25; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (AutoTestKit.replayer.state.value.phase ==
              ReplayPhase.waitingTester) {
            break;
          }
        }
        await failFuture;
        expect(decoyTaps, 0);
        expect(realSaveTaps, 1);
        expect(AutoTestKit.replayer.state.value.stepFailures, isNotEmpty);
        expect(
          AutoTestKit.replayer.state.value.stepFailures.first,
          contains('never_appears_key'),
        );
        AutoTestKit.replayer.stop();
        await tester.pump();
      },
    );

    testWidgets(
      'SessionReviewPage shows humanAction, Có Key/Thiếu Key badges, and confirms multi-step deletion',
      (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(
            enabled: true,
            appId: 'dev.test.review_delete',
            appName: 'Review Delete Test',
          ),
        );
        AutoTestKit.recorder.startRecording();
        AutoTestKit.recorder.addAssertStep(
          hit: const SemanticsHitResult(
            identifier: 'order_total_txt',
            label: 'Tổng tiền',
            value: '150.000đ',
            bounds: RecordedBoundsModel(left: 0, top: 0, right: 100, bottom: 30),
            area: 3000,
          ),
          rule: AssertRuleType.equals,
          expectedValue: '150.000đ',
        );
        AutoTestKit.recorder.addAssertStep(
          hit: const SemanticsHitResult(
            identifier: '',
            label: 'Thanh toán thành công',
            value: '',
            bounds: RecordedBoundsModel(left: 0, top: 40, right: 200, bottom: 70),
            area: 6000,
          ),
        );
        AutoTestKit.recorder.stopRecording();
        expect(AutoTestKit.recorder.steps.length, 2);

        await tester.pumpWidget(
          const MaterialApp(
            home: SessionReviewPage(deviceSummary: 'Tablet 1280x800'),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll down to steps card.
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pumpAndSettle();

        expect(find.text('Có Key'), findsOneWidget);
        expect(find.text('Thiếu Key'), findsOneWidget);
        expect(find.text('Chọn tất cả'), findsOneWidget);

        // Select all 2 steps -> tap "Xoá (2 bước)" -> confirm popup!
        await tester.tap(find.text('Chọn tất cả'));
        await tester.pumpAndSettle();
        expect(find.text('Xoá (2 bước)'), findsOneWidget);

        await tester.tap(find.text('Xoá (2 bước)'));
        await tester.pumpAndSettle();
        expect(find.text('Xoá 2 bước đã chọn?'), findsOneWidget);

        await tester.tap(find.text('Xoá 2 bước'));
        await tester.pumpAndSettle();
        expect(AutoTestKit.recorder.steps, isEmpty);
      },
    );

    testWidgets(
      'MiniControlBar switches to vertical rail on narrow mobile screen without overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await AutoTestKit.init(
          const AutoTestKitConfig(
            enabled: true,
            appId: 'dev.test.mobile',
            appName: 'Mobile Bar Test',
          ),
        );
        AutoTestKit.recorder.stopRecording();

        await tester.pumpWidget(
          MaterialApp(
            builder: (BuildContext context, Widget? child) {
              return AutoTestKit.wrap(child: child!);
            },
            home: const Scaffold(body: Center(child: Text('Mobile Screen'))),
          ),
        );

        await tester.tap(find.byIcon(Icons.chevron_left_rounded));
        await tester.pumpAndSettle();

        final MiniControlBar bar = tester.widget<MiniControlBar>(
          find.byType(MiniControlBar),
        );
        expect(bar.vertical, isTrue);
        expect(find.text('Ghi test'), findsOneWidget);
        expect(find.text('Thêm'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'InAppReplayEngine pauses in waitingStartScreen when off route and disambiguates duplicate keys by label',
      (WidgetTester tester) async {
        var activeRoute = '/home';
        var tappedItem = '';
        await AutoTestKit.init(
          AutoTestKitConfig(
            enabled: true,
            appId: 'dev.test.dup',
            appName: 'Dup Key Replay Test',
            currentRouteProvider: () => activeRoute,
          ),
        );
        AutoTestKit.replayer.stepWaitTimeout = const Duration(seconds: 2);
        addTearDown(() {
          AutoTestKit.replayer.stepWaitTimeout = const Duration(seconds: 10);
          AutoTestKit.replayer.stop();
        });

        final SavedTestCaseModel testCase = SavedTestCaseModel(
          id: 'tc_dup_key',
          caseCode: 'TC_DUP_1',
          title: 'Chọn đúng Bàn 02 khi nhiều nút cùng Key',
          route: '/tables',
          expectedResult: 'Chọn đúng Bàn 02',
          createdAtIso: '2026-12-18T00:00:00Z',
          steps: const <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-18T00:00:01Z',
              actionType: RecordedActionType.tap,
              route: '/tables',
              semanticsId: 'table_tap_select',
              fallbackLabel: 'Bàn 02',
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            builder: (BuildContext context, Widget? child) {
              return AutoTestKit.wrap(child: child!);
            },
            home: Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  AutoTestKey(
                    id: 'table_tap_select',
                    enabled: true,
                    child: ElevatedButton(
                      onPressed: () => tappedItem = 'Bàn 01',
                      child: const Text('Bàn 01'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AutoTestKey(
                    id: 'table_tap_select',
                    enabled: true,
                    child: ElevatedButton(
                      onPressed: () => tappedItem = 'Bàn 02',
                      child: const Text('Bàn 02'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        // Starting from '/home' while case starts on '/tables' -> waitingStartScreen.
        final Future<void> runFuture = AutoTestKit.replayer.startQueue(
          <SavedTestCaseModel>[testCase],
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          AutoTestKit.replayer.state.value.phase,
          ReplayPhase.waitingStartScreen,
        );
        expect(find.textContaining('Chưa ở màn bắt đầu'), findsOneWidget);

        // User navigates to '/tables' -> engine auto-resumes and taps Bàn 02 (NOT Bàn 01!).
        activeRoute = '/tables';
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        await runFuture;

        expect(tappedItem, 'Bàn 02');
        expect(
          AutoTestKit.replayer.state.value.phase,
          ReplayPhase.waitingTester,
        );

        AutoTestKit.replayer.stop();
        await tester.pump();
      },
    );

    testWidgets(
      'InAppReplayEngine invokes SemanticsAction.tap directly on asymmetric keyed widget and focuses TextField',
      (WidgetTester tester) async {
        var tapped = false;
        final textCtrl = TextEditingController();
        addTearDown(textCtrl.dispose);

        await AutoTestKit.init(
          const AutoTestKitConfig(
            enabled: true,
            appId: 'dev.test.semtap',
            appName: 'SemTap Test',
          ),
        );
        AutoTestKit.replayer.stepWaitTimeout = const Duration(seconds: 2);
        addTearDown(() {
          AutoTestKit.replayer.stepWaitTimeout = const Duration(seconds: 10);
          AutoTestKit.replayer.stop();
        });

        final SavedTestCaseModel testCase = SavedTestCaseModel(
          id: 'tc_sem_tap_input',
          caseCode: 'TC_SEM_1',
          title: 'Tap nút lệch tâm & nhập TextField',
          route: '/',
          expectedResult: 'Nhận cả tap lẫn text',
          createdAtIso: '2026-12-18T00:00:00Z',
          steps: const <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-18T00:00:01Z',
              actionType: RecordedActionType.tap,
              route: '/',
              semanticsId: 'asym_btn_save',
              fallbackLabel: 'Lưu',
            ),
            RecordedStepModel(
              stepIndex: 2,
              timestampIso: '2026-12-18T00:00:02Z',
              actionType: RecordedActionType.input,
              route: '/',
              semanticsId: 'inp_note',
              textValue: 'Ít đá',
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            builder: (BuildContext context, Widget? child) {
              return AutoTestKit.wrap(child: child!);
            },
            home: Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  // Asymmetric wide container where center (x=150) is empty SizedBox,
                  // only the far-left InkWell is tappable -> pure center pointer tap would MISS,
                  // whereas SemanticsAction.tap hits the InkWell 100%!
                  AutoTestKey(
                    id: 'asym_btn_save',
                    enabled: true,
                    child: Row(
                      children: <Widget>[
                        InkWell(
                          onTap: () => tapped = true,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Text('Lưu'),
                          ),
                        ),
                        const Expanded(child: SizedBox(height: 40)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  AutoTestKey(
                    id: 'inp_note',
                    enabled: true,
                    child: TextField(controller: textCtrl),
                  ),
                ],
              ),
            ),
          ),
        );

        final Future<void> runFuture = AutoTestKit.replayer.startQueue(
          <SavedTestCaseModel>[testCase],
        );
        for (var i = 0; i < 25; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        await runFuture;

        expect(tapped, isTrue);
        expect(textCtrl.text, 'Ít đá');
        expect(
          AutoTestKit.replayer.state.value.phase,
          ReplayPhase.waitingTester,
        );

        AutoTestKit.replayer.stop();
        await tester.pump();
      },
    );
  });
}
