import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

RecordedStepModel _tap(int i, {String id = '', String label = ''}) =>
    RecordedStepModel(
      stepIndex: i,
      timestampIso: '',
      actionType: RecordedActionType.tap,
      route: '/order',
      semanticsId: id,
      fallbackLabel: label,
    );

void main() {
  tearDown(() async {
    await AutoTestKit.disable();
  });

  test('missingKeyIndices only lists steps that need a Key but have none', () {
    final List<RecordedStepModel> steps = <RecordedStepModel>[
      _tap(1, id: 'order_btn_pay', label: 'Thanh toán'),
      _tap(2, label: 'Thêm món'),
      const RecordedStepModel(
        stepIndex: 3,
        timestampIso: '',
        actionType: RecordedActionType.swipe,
        route: '/order',
        swipeDirection: 'UP',
      ),
      _tap(4, label: 'Giảm giá'),
    ];
    expect(steps.missingKeyIndices, <int>{1, 3});
  });

  testWidgets(
    'select missing-key steps then send them to Dev opens a pre-filled report',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await AutoTestKit.init(
        const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
      );

      final Set<int> selected = <int>{};
      final List<RecordedStepModel> steps = <RecordedStepModel>[
        _tap(1, id: 'order_btn_pay', label: 'Thanh toán'),
        _tap(2, label: 'Thêm món'),
        _tap(3, label: 'Giảm giá'),
      ];
      late StateSetter setHost;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (BuildContext ctx, StateSetter setState) {
                setHost = setState;
                return SingleChildScrollView(
                  child: Builder(
                    builder: (BuildContext inner) => RecordedStepsCard(
                      steps: steps,
                      keyedCount: 1,
                      missingKeyCount: steps.missingKeyIndices.length,
                      assertCount: 0,
                      screenMapCount: 0,
                      selectedIndices: selected,
                      onToggleSelectAll: () {},
                      onToggleStep: (int i) => setState(() => selected.add(i)),
                      onDeleteIndices: (_) {},
                      onSelectMissingKeys: () => setState(
                        () => selected
                          ..clear()
                          ..addAll(steps.missingKeyIndices),
                      ),
                      onReportMissingKeys: () => openMissingKeyReport(
                        inner,
                        steps: <RecordedStepModel>[
                          for (final int i in selected) steps[i],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Chọn bước thiếu Key (2)'), findsOneWidget);
      expect(find.textContaining('Gửi Dev thiếu Key'), findsNothing);

      await tester.ensureVisible(find.text('Chọn bước thiếu Key (2)'));
      await tester.pump();
      await tester.tap(find.text('Chọn bước thiếu Key (2)'));
      await tester.pump();
      expect(selected, <int>{1, 2});
      expect(find.text('Gửi Dev thiếu Key (2)'), findsOneWidget);

      await tester.ensureVisible(find.text('Gửi Dev thiếu Key (2)'));
      await tester.pump();
      await tester.tap(find.text('Gửi Dev thiếu Key (2)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Pre-filled Bug Reporter: title + both Key-less widgets + suggested Keys.
      expect(find.byType(BugAnnotatorPage), findsOneWidget);
      expect(find.textContaining('thiếu 2 Key UI'), findsOneWidget);
      expect(find.textContaining('Thêm món'), findsWidgets);
      expect(find.textContaining('order_tap_them_mon'), findsWidgets);
      expect(find.textContaining('Thanh toán'), findsNothing);
      setHost(() {});
    },
  );
}
