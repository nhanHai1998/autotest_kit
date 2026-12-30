import 'dart:async';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RecordedStepModel Index matching helpers', () {
    test('generalizeItemKey converts dynamic item IDs to wildcard regex', () {
      expect(
        RecordedStepModel.generalizeItemKey('app_product_item_sp2584'),
        'app_product_item_.*',
      );
      expect(
        RecordedStepModel.generalizeItemKey('order_card_12345'),
        'order_card_.*',
      );
      expect(
        RecordedStepModel.generalizeItemKey('table_tap_b02'),
        'table_tap_.*',
      );
      // Repeated identical key with no dynamic suffix stays unchanged
      expect(
        RecordedStepModel.generalizeItemKey('product_item_card'),
        'product_item_card',
      );
      // Already regex stays unchanged
      expect(
        RecordedStepModel.generalizeItemKey('app_product_item_.*'),
        'app_product_item_.*',
      );
    });

    test('copyWith(clearMatchIndex: true) clears matchIndex to null', () {
      const RecordedStepModel step = RecordedStepModel(
        stepIndex: 1,
        timestampIso: '2026-04-15T10:00:00Z',
        actionType: RecordedActionType.tap,
        route: '/products',
        semanticsId: 'app_product_item_.*',
        matchIndex: 0,
      );
      expect(step.matchIndexBadgeLabel, '#1');
      expect(step.copyWith(matchIndex: -1).matchIndexBadgeLabel, 'Cuối');
      expect(step.copyWith(clearMatchIndex: true).matchIndex, isNull);
    });
  });

  testWidgets(
      'StepEditDialog Index toggle generalizes key and saves matchIndex on 360px phone',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const RecordedStepModel original = RecordedStepModel(
      stepIndex: 2,
      timestampIso: '2026-04-15T10:00:00Z',
      actionType: RecordedActionType.tap,
      route: '/products',
      semanticsId: 'app_product_item_sp2584',
      fallbackLabel: 'Coca Cola',
    );

    RecordedStepModel? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  saved = await showEditStepDialog(
                    context: context,
                    step: original,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Toggle "Chọn theo thứ tự (Index)" ON
    final Finder indexSwitch = find.byType(CupertinoSwitch).first;
    await tester.ensureVisible(indexSwitch);
    await tester.tap(indexSwitch);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Select "Mục #2" (index 1)
    final Finder secondChip = find.text('Mục #2');
    await tester.ensureVisible(secondChip);
    await tester.tap(secondChip);
    await tester.pumpAndSettle();

    // Save
    final Finder saveBtn = find.text('Áp dụng');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.semanticsId, 'app_product_item_.*');
    expect(saved!.matchIndex, 1);
  });

  testWidgets(
      'StepEditDialog pre-fills recordedIndex when toggling Index mode ON',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const RecordedStepModel original = RecordedStepModel(
      stepIndex: 1,
      timestampIso: '2026-04-15T10:00:00Z',
      actionType: RecordedActionType.tap,
      route: '/products',
      semanticsId: 'app_product_item_sp2584',
      recordedIndex: 2,
    );

    RecordedStepModel? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  saved = await showEditStepDialog(
                    context: context,
                    step: original,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Flip Index switch ON and immediately save without manually picking #3
    final Finder indexSwitch = find.byType(CupertinoSwitch).first;
    await tester.ensureVisible(indexSwitch);
    await tester.tap(indexSwitch);
    await tester.pumpAndSettle();

    final Finder saveBtn = find.text('Áp dụng');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.semanticsId, 'app_product_item_.*');
    expect(saved!.matchIndex, 2);
  });

  testWidgets(
      'InAppReplayEngine offers 1-tap Self-Heal when old item ID is deleted and persists healed step',
      (WidgetTester tester) async {
    await AutoTestKit.init(
      const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
    );
    final List<String> tapped = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              Semantics(
                identifier: 'app_product_item_sp9001',
                button: true,
                child: ElevatedButton(
                  onPressed: () => tapped.add('sp9001'),
                  child: const Text('Sản phẩm mới 1'),
                ),
              ),
              Semantics(
                identifier: 'app_product_item_sp9002',
                button: true,
                child: ElevatedButton(
                  onPressed: () => tapped.add('sp9002'),
                  child: const Text('Sản phẩm mới 2'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    const SavedTestCaseModel staleCase = SavedTestCaseModel(
      id: 'case_heal_1',
      title: 'Sửa sản phẩm đầu',
      caseCode: 'TC_HEAL_01',
      route: '/',
      createdAtIso: '2026-04-15T10:00:00Z',
      expectedResult: 'Chọn được sản phẩm đầu',
      steps: <RecordedStepModel>[
        RecordedStepModel(
          stepIndex: 1,
          timestampIso: '2026-04-15T10:00:00Z',
          actionType: RecordedActionType.tap,
          route: '/',
          semanticsId: 'app_product_item_sp0001',
          fallbackLabel: 'Sản phẩm cũ đã xoá',
        ),
      ],
    );
    await AutoTestKit.savedCases.upsert(staleCase);

    final InAppReplayEngine engine = AutoTestKit.replayer;
    engine.stepWaitTimeout = const Duration(milliseconds: 500);
    engine.pauseOnFailure.value = true;
    addTearDown(() {
      engine.stop();
      engine.stepWaitTimeout = const Duration(seconds: 10);
    });

    unawaited(engine.startQueue(<SavedTestCaseModel>[staleCase]));

    // Pump until failure pause triggers and heal suggestion appears
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      if (engine.healSuggestionLabel.value.isNotEmpty) break;
    }
    expect(engine.healSuggestionLabel.value, contains('Mục đầu (#1)'));
    expect(engine.healSuggestionLabel.value, contains('2 mục'));

    // Tester taps 1-tap Self-Heal
    engine.resolveFailure(ReplayFailureChoice.healToIndex);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      if (tapped.isNotEmpty) break;
    }

    expect(tapped, <String>['sp9001']);
    final SavedTestCaseModel persisted = AutoTestKit.savedCases.cases.value
        .firstWhere((SavedTestCaseModel c) => c.id == 'case_heal_1');
    expect(persisted.steps.first.semanticsId, 'app_product_item_.*');
    expect(persisted.steps.first.matchIndex, 0);
    engine.stop();
    await tester.pump(const Duration(milliseconds: 300));
  });
}
