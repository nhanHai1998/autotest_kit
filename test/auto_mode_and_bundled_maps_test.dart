import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

void main() {
  group('v0.10.0 Unattended Auto-Run & Bundled Screen Maps', () {
    test('AutoTestBundledSuiteLoader.parseScreenMapsJson parses shared team baselines', () {
      final String bundleJson = jsonEncode(<String, Object?>{
        'schemaVersion': 1,
        'screenMaps': <String, Object?>{
          '/bill/create': <String, Object?>{
            'screenKey': '/bill/create',
            'route': '/bill/create',
            'capturedAtIso': '2026-12-19T00:00:00Z',
            'trigger': 'baseline_save',
            'keys': <String, String>{
              'bill_btn_pay': 'Thanh toán',
              'bill_res_total': 'Tổng tiền',
            },
          },
        },
      });

      final Map<String, ScreenSnapshotModel> maps =
          AutoTestBundledSuiteLoader.parseScreenMapsJson(bundleJson);
      expect(maps.length, 1);
      expect(maps['/bill/create']?.keys['bill_btn_pay'], 'Thanh toán');
    });

    testWidgets(
      'InAppReplayEngine autoMode runs full queue without pausing for Tester and records Pass/Fail',
      (WidgetTester tester) async {
        final Directory tmp = Directory.systemTemp.createTempSync('atk_auto_');
        addTearDown(() {
          if (tmp.existsSync()) tmp.deleteSync(recursive: true);
        });

        final AutoTestKitConfig config = AutoTestKitConfig(
          enabled: true,
          storageDirectoryProvider: () async => tmp,
        );
        final AutoTestApiInspector api = AutoTestApiInspector(config: config);
        final AutoTestActionRecorder rec = AutoTestActionRecorder(
          config: config,
          apiInspector: api,
        );
        final SavedCasesStore store = SavedCasesStore(config);
        await store.init(config);
        final InAppReplayEngine engine = InAppReplayEngine(
          recorder: rec,
          apiInspector: api,
          store: store,
          readConfig: () => config,
        );
        engine.stepWaitTimeout = const Duration(milliseconds: 500);
        // Unattended contract: failed steps never freeze the queue.
        engine.pauseOnFailure.value = false;

        const SavedTestCaseModel passCase = SavedTestCaseModel(
          id: 'auto_pass',
          caseCode: 'TC_AUTO_PASS',
          title: 'Case pass',
          expectedResult: 'OK',
          createdAtIso: '2026-12-19T00:00:00Z',
          steps: <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-19T00:00:01Z',
              actionType: RecordedActionType.assertPin,
              route: '/',
              semanticsId: 'ok_btn',
              assertRule: AssertRuleType.visible,
            ),
          ],
        );
        const SavedTestCaseModel failCase = SavedTestCaseModel(
          id: 'auto_fail',
          caseCode: 'TC_AUTO_FAIL',
          title: 'Case fail',
          expectedResult: 'OK',
          createdAtIso: '2026-12-19T00:00:00Z',
          steps: <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-19T00:00:01Z',
              actionType: RecordedActionType.tap,
              route: '/',
              semanticsId: 'missing_btn_xyz',
            ),
          ],
        );

        await store.upsert(passCase);
        await store.upsert(failCase);

        try {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Semantics(
                  identifier: 'ok_btn',
                  container: true,
                  button: true,
                  child: const Text('OK'),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.runAsync(() async {
            final Future<void> run = engine.startQueue(
              <SavedTestCaseModel>[passCase, failCase],
              autoMode: true,
            );
            for (var i = 0; i < 60; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 80));
              await tester.pump();
              if (engine.state.value.phase == ReplayPhase.completed) break;
            }
            await run;
          });

          expect(engine.state.value.phase, ReplayPhase.completed);
          expect(engine.state.value.autoMode, isTrue);
          expect(engine.state.value.passedCount, 1);
          expect(engine.state.value.failedCount, 1);
          expect(engine.state.value.outcomes.length, 2);

          final SavedTestCaseModel savedPass = store.cases.value
              .firstWhere((SavedTestCaseModel c) => c.id == 'auto_pass');
          final SavedTestCaseModel savedFail = store.cases.value
              .firstWhere((SavedTestCaseModel c) => c.id == 'auto_fail');
          expect(savedPass.status, SavedCaseStatus.passed);
          expect(savedFail.status, SavedCaseStatus.failed);
        } finally {
          engine.dispose();
        }
      },
    );
  });
}
