import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

RecordedStepModel _s(int i, String label, {String id = ''}) =>
    RecordedStepModel(
      stepIndex: i,
      timestampIso: '',
      actionType: RecordedActionType.tap,
      route: '/order',
      semanticsId: id,
      fallbackLabel: label,
    );

SavedTestCaseModel _case(String id, String title, List<String> labels) =>
    SavedTestCaseModel(
      id: id,
      caseCode: 'TC_$id',
      title: title,
      expectedResult: '',
      createdAtIso: '2026-12-24T00:00:00Z',
      steps: <RecordedStepModel>[
        for (var i = 0; i < labels.length; i++) _s(i + 1, labels[i]),
      ],
    );

Future<BuildContext> _host(WidgetTester tester) async {
  tester.view.physicalSize = const Size(500, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (BuildContext c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  return ctx;
}

void main() {
  tearDown(() async {
    await AutoTestKit.disable();
  });

  test('KeyNamingRule builds and validates Keys per the documented rule', () {
    expect(
      KeyNamingRule.suggest(route: '/order', kind: 'tap', label: 'Thêm món'),
      'order_tap_them_mon',
    );
    // Same normalisation as AutoTestKeyHelper: `/~SALE/ORDER` -> sale_order.
    expect(KeyNamingRule.screenFor('/~SALE/ORDER'), 'sale_order');
    expect(KeyNamingRule.screenFor('/'), 'root');
    expect(
      KeyNamingRule.suggest(
        route: '/~SALE/ORDER',
        kind: 'tap',
        label: 'Chọn SP',
        itemCode: 'SP01',
      ),
      'sale_order_tap_chon_sp_sp01',
    );
    expect(KeyNamingRule.isValid('order_tap_them_mon'), isTrue);
    expect(KeyNamingRule.isValid('Order Tap'), isFalse);
    expect(KeyNamingRule.ruleText, contains('account_pagebuilder_btn_'));

    // App hooks (LocaleKeys reverse lookup) take precedence over the slug.
    KeyNamingRule.nameResolver = (String l) => l == 'Lưu' ? 'common_action_save' : '';
    addTearDown(() => KeyNamingRule.nameResolver = null);
    expect(
      KeyNamingRule.suggest(route: '/account', kind: 'btn', label: 'Lưu'),
      'account_btn_common_action_save',
    );
    KeyNamingRule.nameResolver = null;

    // Real screen prefix is learned from keyed steps of the same route.
    final Map<String, String> screens = KeyNamingRule.inferScreens(<RecordedStepModel>[
      _s(1, 'Lưu', id: 'account_pagebuilder_btn_common_action_save'),
      _s(2, 'x', id: 'sheet_product_btn_apply'),
    ]);
    expect(screens['/order'], 'account_pagebuilder');
    expect(
      KeyNamingRule.suggestForStep(_s(3, 'Thêm món'), screens: screens),
      'account_pagebuilder_tap_them_mon',
    );
  });

  test('sample templates are valid, keyed by the rule and unique', () {
    final List<SavedTestCaseModel> t = AutoTestSampleTemplates.build();
    expect(t.length, greaterThanOrEqualTo(6));
    expect(t.map((SavedTestCaseModel c) => c.id).toSet().length, t.length);
    for (final SavedTestCaseModel c in t) {
      expect(c.groupName, kAutoTestTemplateGroup);
      expect(c.steps, isNotEmpty);
      for (final RecordedStepModel s in c.steps.where(
        (RecordedStepModel x) => x.semanticsId.isNotEmpty,
      )) {
        expect(KeyNamingRule.isValid(s.semanticsId), isTrue, reason: s.semanticsId);
      }
    }
  });

  testWidgets('installSampleTemplates is idempotent', (tester) async {
    await AutoTestKit.init(
      const AutoTestKitConfig(enabled: true, appName: 'T'),
    );
    await AutoTestKit.savedCases.clearAll();
    final SavedCasesController c = SavedCasesController.fromKit();
    addTearDown(c.dispose);
    final int first = await c.installSampleTemplates();
    final int second = await c.installSampleTemplates();
    expect(first, greaterThanOrEqualTo(6));
    expect(second, 0);
    await AutoTestKit.savedCases.clearAll();
  });

  testWidgets('composer: part of A + part of B -> one ordered journey',
      (tester) async {
    final SavedTestCaseModel a = _case('a', 'Hành trình A', <String>['A1', 'A2', 'A3']);
    final SavedTestCaseModel b = _case('b', 'Hành trình B', <String>['B1', 'B2']);
    final BuildContext ctx = await _host(tester);
    final Future<ComposeResult?> opened = showComposeJourneySheet(
      context: ctx,
      availableCases: <SavedTestCaseModel>[a, b],
    );
    await tester.pumpAndSettle();
    // Case A: untick A2 (keep A1 + A3).
    await tester.tap(find.text('Hành trình A'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('A2'));
    await tester.pump();
    await tester.tap(find.textContaining('Thêm 2 bước vào giỏ'));
    await tester.pumpAndSettle();
    // Back in the basket -> add more from B (only B2).
    await tester.tap(find.text('Thêm từ Case / Mẫu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hành trình B'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bỏ chọn hết'));
    await tester.pump();
    await tester.tap(find.textContaining('B2'));
    await tester.pump();
    await tester.tap(find.textContaining('Thêm 1 bước vào giỏ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Giỏ ghép (3 bước)'), findsOneWidget);

    await tester.tap(find.textContaining('Ghép (3 bước)'));
    await tester.pumpAndSettle();
    final ComposeResult result = (await opened)!;
    expect(
      result.steps.map((RecordedStepModel s) => s.fallbackLabel).toList(),
      <String>['A1', 'A3', 'B2'],
    );
    expect(
      result.steps.map((RecordedStepModel s) => s.stepIndex).toList(),
      <int>[1, 2, 3],
    );
    expect(result.firstSource!.id, 'a');
  });

  testWidgets('split dialog cuts a journey into parts', (tester) async {
    final SavedTestCaseModel a =
        _case('a', 'Dài', <String>['1', '2', '3', '4']);
    final BuildContext ctx = await _host(tester);
    final Future<SplitCaseResult?> opened = showSplitCaseDialog(
      context: ctx,
      sourceTitle: a.title,
      steps: a.steps,
    );
    await tester.pumpAndSettle();
    expect(find.text('Chọn điểm cắt'), findsOneWidget);
    // Cut after step 2 (second scissors line).
    await tester.tap(find.byIcon(CupertinoIcons.scissors).at(1));
    await tester.pump();
    await tester.tap(find.text('Tạo 2 case'));
    await tester.pumpAndSettle();
    final SplitCaseResult result = (await opened)!;
    expect(result.parts.length, 2);
    expect(result.parts[0].length + result.parts[1].length, 4);
  });

  testWidgets('run order sheet returns the chosen order', (tester) async {
    final List<SavedTestCaseModel> cases = <SavedTestCaseModel>[
      _case('a', 'Đăng nhập', <String>['x']),
      _case('b', 'Tạo đơn', <String>['y']),
    ];
    final BuildContext ctx = await _host(tester);
    final Future<List<SavedTestCaseModel>?> opened =
        showRunOrderSheet(context: ctx, cases: cases);
    await tester.pumpAndSettle();
    // Drag the first handle below the second row.
    final TestGesture g = await tester.startGesture(
      tester.getCenter(find.byIcon(CupertinoIcons.line_horizontal_3).first),
    );
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await g.up();
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Chạy 2 hành trình'));
    await tester.pumpAndSettle();
    final List<SavedTestCaseModel> result = (await opened)!;
    expect(
      result.map((SavedTestCaseModel c) => c.id).toList(),
      <String>['b', 'a'],
    );
  });

  testWidgets('edit dialog can replace the action and set the Key',
      (tester) async {
    final BuildContext ctx = await _host(tester);
    final Future<RecordedStepModel?> opened =
        showEditStepDialog(context: ctx, step: _s(1, 'Thêm món'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vuốt'));
    await tester.pump();
    await tester.tap(find.text('Xuống'));
    await tester.pump();
    await tester.tap(find.text('Áp dụng'));
    await tester.pumpAndSettle();
    final RecordedStepModel edited = (await opened)!;
    expect(edited.actionType, RecordedActionType.swipe);
    expect(edited.swipeDirection, 'DOWN');
    expect(edited.swipePath, isEmpty);
  });

  testWidgets('fill missing keys dialog returns rule-based Keys',
      (tester) async {
    final BuildContext ctx = await _host(tester);
    final Future<FillKeysResult?> opened = showFillMissingKeysDialog(
      context: ctx,
      entries: <int, RecordedStepModel>{0: _s(1, 'Thêm món')},
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Quy tắc'), findsNothing); // rule text is a block
    expect(find.textContaining('Key = <màn>_<loại>_<tên>'), findsOneWidget);
    await tester.tap(find.text('Lưu Key'));
    await tester.pumpAndSettle();
    final FillKeysResult result = (await opened)!;
    expect(result.keys[0], 'order_tap_them_mon');
  });
}
