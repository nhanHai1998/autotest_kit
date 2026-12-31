import 'dart:ui' as ui;

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> _dummyImage(int w, int h) async {
  final ui.PictureRecorder rec = ui.PictureRecorder();
  Canvas(rec).drawRect(
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()..color = const Color(0xFFE5E7EB),
  );
  final ui.Picture pic = rec.endRecording();
  final ui.Image img = await pic.toImage(w, h);
  pic.dispose();
  return img;
}

void main() {
  final List<({String name, Size size, double textScale})> viewports =
      <({String name, Size size, double textScale})>[
    (name: 'Phone 360x740', size: const Size(360, 740), textScale: 1.15),
    (name: 'Tablet 1024x768', size: const Size(1024, 768), textScale: 1.0),
  ];

  for (final vp in viewports) {
    group('Responsive layout (${vp.name})', () {
      Future<void> pumpAtViewport(
        WidgetTester tester,
        Widget child, {
        bool settle = true,
      }) async {
        tester.view.physicalSize = vp.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: vp.size,
                textScaler: TextScaler.linear(vp.textScale),
              ),
              child: child,
            ),
          ),
        );
        if (settle) {
          await tester.pumpAndSettle();
        } else {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      testWidgets('BugAnnotatorPage (Step 0 + Step 1) has zero overflow',
          (WidgetTester tester) async {
        final ui.Image img = await tester.runAsync(
          () => _dummyImage(vp.size.width.round(), vp.size.height.round()),
        ) as ui.Image;
        addTearDown(img.dispose);

        await AutoTestKit.init(
          const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
        );
        AutoTestKit.recorder.isRecording.value = true;
        AutoTestKit.recorder.handlePointerDown(const Offset(50, 50), pointer: 1);
        AutoTestKit.recorder.handlePointerUp(const Offset(50, 50), pointer: 1);

        await pumpAtViewport(
          tester,
          BugAnnotatorPage(
            capturedImage: img,
            route: '/order',
            deviceSummary: vp.name,
          ),
        );
        expect(tester.takeException(), isNull);

        final Finder continueBtn = find.byIcon(Icons.arrow_forward_rounded);
        expect(continueBtn, findsOneWidget);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('SessionReviewPage has zero overflow',
          (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
        );
        await pumpAtViewport(
          tester,
          SessionReviewPage(deviceSummary: vp.name),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('SavedCasesPage has zero overflow',
          (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
        );
        await pumpAtViewport(tester, const SavedCasesPage());
        final Object? initErr = tester.takeException();
        expect(initErr, isNull, reason: initErr?.toString());
      });

      testWidgets(
          'SavedCasesPage populated Phone vs Tablet dedicated UI has zero overflow',
          (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
        );
        AutoTestKit.savedCases.cases.value = <SavedTestCaseModel>[
          const SavedTestCaseModel(
            id: 'c1',
            title: 'Tạo sản phẩm combo có đơn vị tính phụ',
            caseCode: 'TC_KHO_01',
            squad: 'Kho',
            feature: 'product_management',
            groupName: 'product/product_management',
            testerCode: 'HAINN',
            businessType: 'Bán lẻ',
            status: SavedCaseStatus.passed,
            createdAtIso: '2026-04-15T10:00:00Z',
            expectedResult: 'Tạo thành công',
            steps: <RecordedStepModel>[],
          ),
          const SavedTestCaseModel(
            id: 'c2',
            title: 'Thanh toán đơn hàng chuyển khoản VietQR thành công',
            caseCode: 'TC_BH_01',
            squad: 'Bán hàng',
            feature: 'order_checkout',
            groupName: 'order_view/order_checkout',
            testerCode: 'LANNT',
            businessType: 'F&B',
            status: SavedCaseStatus.failed,
            lastNote: 'Không thấy nút Xác nhận thanh toán',
            createdAtIso: '2026-04-15T10:05:00Z',
            expectedResult: 'Thanh toán thành công',
            steps: <RecordedStepModel>[],
          ),
        ];
        addTearDown(() => AutoTestKit.savedCases.cases.value = <SavedTestCaseModel>[]);

        await pumpAtViewport(tester, const SavedCasesPage());
        final Object? initErr = tester.takeException();
        expect(initErr, isNull, reason: initErr?.toString());

        if (vp.size.width < 760) {
          // Dedicated Phone UI: compact tiles, 1-tap Squad strip, hidden bottom bar until selection
          expect(find.byType(SavedCasesPhoneBody), findsOneWidget);
          expect(find.byType(SavedCasePhoneTile), findsNWidgets(2));
          expect(find.byType(SavedCasesPhoneBottomBar), findsNothing);

          // Selecting all 2 cases slides in the compact 1-row Phone bottom bar
          // with both Merge ("Ghép") and Replay ("Chạy (2)") buttons — zero overflow.
          await tester.tap(find.text('Chọn hết'));
          await tester.pumpAndSettle();
          expect(find.byType(SavedCasesPhoneBottomBar), findsOneWidget);
          expect(find.text('Chạy (2)'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(SavedCasesPhoneBottomBar),
              matching: find.text('Ghép'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // 1-tap Squad pill filters immediately (scroll strip if needed)
          final Finder khoChip = find.text('Kho (1)');
          await tester.ensureVisible(khoChip);
          await tester.pumpAndSettle();
          await tester.tap(khoChip);
          await tester.pumpAndSettle();
          expect(find.byType(SavedCasePhoneTile), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Open Phone Filter Drawer (with accordion sections)
          await tester.tap(find.text('Lọc (1)'));
          await tester.pumpAndSettle();
          expect(find.byType(SavedCasesFilterPanel), findsOneWidget);
          expect(tester.takeException(), isNull);
        } else {
          // Dedicated Tablet UI: docked right FilterPanel + full SavedCaseCard + BottomBar
          expect(find.byType(SavedCasesFilterPanel), findsOneWidget);
          expect(find.byType(SavedCaseCard), findsNWidgets(2));
          expect(find.byType(SavedCasesBottomBar), findsOneWidget);
        }
      });

      testWidgets('ApiLogInspectorPage has zero overflow',
          (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
        );
        await pumpAtViewport(
          tester,
          ApiLogInspectorPage(deviceSummary: vp.name),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('AutoTestSettingsPage has zero overflow',
          (WidgetTester tester) async {
        await AutoTestKit.init(
          const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
        );
        await pumpAtViewport(tester, const AutoTestSettingsPage());
        expect(tester.takeException(), isNull);
      });

      testWidgets('MiniControlBar + ReplayRunningCard have zero overflow',
          (WidgetTester tester) async {
        final ValueNotifier<ReplayPace> pace =
            ValueNotifier<ReplayPace>(ReplayPace.fast);
        final ValueNotifier<bool> paused = ValueNotifier<bool>(false);
        final ValueNotifier<bool> pauseOnFailure = ValueNotifier<bool>(true);
        final ValueNotifier<bool> strictMatch = ValueNotifier<bool>(false);
        final ValueNotifier<String> notice = ValueNotifier<String>('');
        addTearDown(() {
          pace.dispose();
          paused.dispose();
          pauseOnFailure.dispose();
          strictMatch.dispose();
          notice.dispose();
        });

        await pumpAtViewport(
          tester,
          Scaffold(
            body: Stack(
              children: <Widget>[
                Align(
                  alignment: Alignment.topRight,
                  child: MiniControlBar(
                    vertical: vp.size.width < 600,
                    recording: true,
                    steps: 5,
                    apiErrs: 1,
                    dataErrs: 0,
                    savedCaseCount: 3,
                    failedCaseCount: 1,
                    assertPinMode: false,
                    onOpenCondition: () {},
                    hasActiveCondition: true,
                    onCollapse: () {},
                    onToggleRecord: () {},
                    onOpenSavedCases: () {},
                    onReportBug: () {},
                    onOpenApiLog: () {},
                    onToggleAssertPin: () {},
                    onScanScreen: () {},
                    onUndo: () {},
                    onOpenSettings: () {},
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: ReplayRunningCard(
                      state: const ReplayState(
                        currentCaseIndex: 0,
                        currentStepIndex: 2,
                        totalStepsInCase: 6,
                      ),
                      onStop: () {},
                      onCollapse: () {},
                      pace: pace,
                      paused: paused,
                      pauseOnFailure: pauseOnFailure,
                      strictMatch: strictMatch,
                      failureNotice: notice,
                      onFailureChoice: (_) {},
                    ),
                  ),
                ),
              ],
            ),
          ),
          settle: false,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'ConditionBuilderSheet (Config + Custom + API + Clauses) has zero overflow',
          (WidgetTester tester) async {
        AutoTestKit.appConfigProvider = () => const <AppConfigConditionItem>[
              AppConfigConditionItem(
                key: 'cfg.overStock',
                label: 'Cho phép bán âm tồn kho',
                value: 'ON',
              ),
              AppConfigConditionItem(
                key: 'perm.ORDER_EDIT_PRICE',
                label: 'ORDER_EDIT_PRICE',
                value: 'ON',
                category: 'Phân quyền',
              ),
            ];
        addTearDown(() => AutoTestKit.appConfigProvider = null);

        final List<RecordedApiEntryModel> apis = <RecordedApiEntryModel>[
          const RecordedApiEntryModel(
            seq: 1,
            timestampIso: '2026-04-15T10:00:00Z',
            method: 'GET',
            path: '/api/order/get-all-with-paging',
            fullUrl: 'https://api.easypos.vn/api/order/get-all-with-paging',
            queryParamsJson: '{"status":1,"warehouseId":5}',
            statusCode: 200,
            responseBodyJson:
                '{"data":[{"id":1,"status":1,"total":50000}]}',
          ),
        ];

        await pumpAtViewport(
          tester,
          Scaffold(
            body: ConditionBuilderSheet(
              initialCondition:
                  'cfg.overStock == ON && api(/api/order/get-all-with-paging).data[*].status == 1',
              availableVariables: const <String, String>{'cfg_vat': 'ON'},
              apiEntries: apis,
            ),
          ),
        );
        expect(tester.takeException(), isNull);

        // Open Config picker
        // Open Config picker via the guided iOS "Thêm điều kiện" sheet
        await tester.tap(find.textContaining('Thêm điều kiện'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Theo cài đặt cửa hàng'));
        await tester.pumpAndSettle();
        final Object? err1 = tester.takeException();
        expect(err1, isNull, reason: err1?.toString());

        // Switch to Custom reverse-flow panel via "Đổi kiểu" -> "Tùy chọn nâng cao"
        await tester.tap(find.text('Đổi kiểu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tùy chọn nâng cao'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tự tạo điều kiện mới'));
        await tester.pumpAndSettle();
        final Object? err2 = tester.takeException();
        expect(err2, isNull, reason: err2?.toString());

        // Open API picker + switch to Request params tab
        await tester.tap(find.text('Đổi kiểu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tùy chọn nâng cao'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Theo dữ liệu API vừa gọi'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('/api/order/get-all-with-paging'));
        await tester.pumpAndSettle();
        final Finder reqTab = find.textContaining('Tham số gửi đi');
        await tester.ensureVisible(reqTab);
        await tester.tap(reqTab);
        await tester.pumpAndSettle();
        final Object? err3 = tester.takeException();
        expect(err3, isNull, reason: err3?.toString());
      });
    });
  }
}
