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
  group('AutoTestBundledSuiteLoader & SavedCasesStore.syncBundledCases', () {
    test('parses embedded YAML + JSON feature files from build bundle JSON', () {
      final String bundleJson = jsonEncode(<String, Object?>{
        'schemaVersion': 1,
        'features': <String>['epm_bill', 'epm_voucher'],
        'files': <Map<String, Object?>>[
          <String, Object?>{
            'path': 'flows/epm_bill/01_create_order.yaml',
            'format': 'yaml',
            'group': 'epm_bill',
            'content': '''
# Title: Tao don tien mat
# Case: TC_BILL_01
# Route: /bill/create
---
- tapOn:
    id: "bill_btn_pay"
- assertVisible:
    id: "bill_res_total"
    text: "50,000"
''',
          },
          <String, Object?>{
            'path': 'flows/epm_voucher/01_apply.json',
            'format': 'json',
            'group': 'epm_voucher',
            'content': jsonEncode(<String, Object?>{
              'id': 'vc_1',
              'caseCode': 'TC_VC_01',
              'title': 'Ap ma giam gia',
              'expectedResult': 'Giam 10%',
              'createdAtIso': '2026-12-18T00:00:00Z',
              'route': '/voucher',
              'steps': <Map<String, Object?>>[
                <String, Object?>{
                  'stepIndex': 1,
                  'timestampIso': '2026-12-18T00:00:01Z',
                  'actionType': 'tap',
                  'route': '/voucher',
                  'semanticsId': 'voucher_btn_apply',
                },
              ],
            }),
          },
        ],
      });

      final List<SavedTestCaseModel> parsed =
          AutoTestBundledSuiteLoader.parseBundleJson(bundleJson);

      expect(parsed.length, 2);
      expect(parsed[0].isBundled, isTrue);
      expect(parsed[0].isFromGit, isFalse);
      expect(parsed[0].groupName, 'epm_bill');
      expect(parsed[0].caseCode, 'TC_BILL_01');
      expect(parsed[0].steps.length, 2);

      expect(parsed[1].isBundled, isTrue);
      expect(parsed[1].groupName, 'epm_voucher');
      expect(parsed[1].caseCode, 'TC_VC_01');
    });

    test('syncBundledCases preserves verdicts, prunes old build bundles, keeps local cases', () async {
      final Directory tmp = Directory.systemTemp.createTempSync('atk_bundle_');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });

      final AutoTestKitConfig config = AutoTestKitConfig(
        enabled: true,
        storageDirectoryProvider: () async => tmp,
      );
      final SavedCasesStore store = SavedCasesStore(config);
      await store.init(config);

      // 1. Seed a locally recorded QA case + a stale bundled case from an earlier sprint.
      await store.upsert(
        const SavedTestCaseModel(
          id: 'local_qa_1',
          caseCode: 'TC_LOCAL',
          title: 'Case QA tu ghi',
          expectedResult: '',
          createdAtIso: '2026-12-18T00:00:00Z',
          steps: <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-18T00:00:00Z',
              actionType: RecordedActionType.tap,
              route: '/home',
              semanticsId: 'home_btn',
            ),
          ],
        ),
      );
      await store.upsert(
        const SavedTestCaseModel(
          id: 'bundle_old_sprint',
          caseCode: 'TC_OLD',
          title: 'Sprint cu',
          expectedResult: '',
          createdAtIso: '2026-12-18T00:00:00Z',
          sourcePath: 'bundle:flows/old/01.yaml',
          groupName: 'old',
          steps: <RecordedStepModel>[],
        ),
      );
      await store.upsert(
        const SavedTestCaseModel(
          id: 'bundle_keep_verdict',
          caseCode: 'TC_BILL_01',
          title: 'Old title',
          expectedResult: '',
          createdAtIso: '2026-12-18T00:00:00Z',
          status: SavedCaseStatus.passed,
          lastNote: 'Passed on build #1',
          sourcePath: 'bundle:flows/epm_bill/01.yaml',
          groupName: 'epm_bill',
          steps: <RecordedStepModel>[],
        ),
      );

      // 2. Sync new build's bundled cases.
      final int count = await store.syncBundledCases(const <SavedTestCaseModel>[
        SavedTestCaseModel(
          id: 'bundle_keep_verdict',
          caseCode: 'TC_BILL_01',
          title: 'Updated title',
          expectedResult: 'OK',
          createdAtIso: '2026-12-18T01:00:00Z',
          sourcePath: 'bundle:flows/epm_bill/01.yaml',
          groupName: 'epm_bill',
          steps: <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-18T01:00:00Z',
              actionType: RecordedActionType.tap,
              route: '/bill',
              semanticsId: 'bill_btn_pay',
            ),
          ],
        ),
      ]);

      expect(count, 1);
      expect(store.cases.value.length, 2);
      expect(
        store.cases.value.any((SavedTestCaseModel c) => c.id == 'bundle_old_sprint'),
        isFalse,
      );
      expect(
        store.cases.value.any((SavedTestCaseModel c) => c.id == 'local_qa_1'),
        isTrue,
      );
      final SavedTestCaseModel updated = store.cases.value
          .firstWhere((SavedTestCaseModel c) => c.id == 'bundle_keep_verdict');
      expect(updated.title, 'Updated title');
      expect(updated.status, SavedCaseStatus.passed);
      expect(updated.lastNote, 'Passed on build #1');
    });

    test('inlines recursive runFlow subflows, parses optional/timeout/captureVar/assertFormula, and extracts 2-level group', () {
      final String bundleJson = jsonEncode(<String, Object?>{
        'schemaVersion': 1,
        'features': <String>['product/product_management'],
        'subflows': <String, String>{
          'subflows/dismiss_dialogs.yaml': '''
appId: com.example.pos
---
- tapOn:
    id: "dialog_close_btn"
    optional: true
''',
        },
        'files': <Map<String, Object?>>[
          <String, Object?>{
            'path': 'flows/product/product_management/01_combo.yaml',
            'format': 'yaml',
            'content': '''
appId: com.example.pos
---
- stopApp
- launchApp
- runFlow: ../../../subflows/dismiss_dialogs.yaml
- extendedWaitUntil:
    visible:
      id: "(sheet_)?product_res_total_count"
    timeout: 12000
- captureVar:
    name: "total_all"
    id: "product_res_total_count"
- assertFormula:
    id: "product_res_total_count"
    expr: "total_all"
    tolerance: 0
''',
          },
        ],
      });

      final List<SavedTestCaseModel> parsed =
          AutoTestBundledSuiteLoader.parseBundleJson(bundleJson);
      expect(parsed.length, 1);
      final SavedTestCaseModel tc = parsed.first;
      expect(tc.groupName, 'product/product_management');
      expect(tc.steps.length, 4);
      // Step 1 inlined from subflows/dismiss_dialogs.yaml
      expect(tc.steps[0].actionType, RecordedActionType.tap);
      expect(tc.steps[0].semanticsId, 'dialog_close_btn');
      expect(tc.steps[0].optional, isTrue);
      // Step 2 extendedWaitUntil with regex id & timeout
      expect(tc.steps[1].actionType, RecordedActionType.assertPin);
      expect(tc.steps[1].semanticsId, '(sheet_)?product_res_total_count');
      expect(tc.steps[1].timeoutMs, 12000);
      // Step 3 captureVar
      expect(tc.steps[2].actionType, RecordedActionType.captureVar);
      expect(tc.steps[2].variableName, 'total_all');
      // Step 4 assertFormula
      expect(tc.steps[3].actionType, RecordedActionType.assertPin);
      expect(tc.steps[3].assertRule, AssertRuleType.formula);
      expect(tc.steps[3].expectedValue, 'total_all');
    });

    test('FormulaEvaluator extracts VND/counts and evaluates expressions', () {
      expect(FormulaEvaluator.extractNumber('125.000đ'), 125000);
      expect(FormulaEvaluator.extractNumber('42 sản phẩm'), 42);
      expect(FormulaEvaluator.extractNumber('1,250,000 VND'), 1250000);
      expect(FormulaEvaluator.extractNumber('12.5'), 12.5);
      expect(
        FormulaEvaluator.evaluate(
          expression: 'price * qty - discount',
          variables: const <String, String>{
            'price': '25.000đ',
            'qty': '3',
            'discount': '5,000',
          },
        ),
        70000,
      );
    });

    testWidgets(
      'InAppReplayEngine skips optional missing popup, matches regex ID, and verifies captureVar + assertFormula',
      (WidgetTester tester) async {
        const AutoTestKitConfig config = AutoTestKitConfig(enabled: true);
        final AutoTestApiInspector api = AutoTestApiInspector(config: config);
        final AutoTestActionRecorder rec = AutoTestActionRecorder(
          config: config,
          apiInspector: api,
        );
        final SavedCasesStore store = SavedCasesStore(config);
        final InAppReplayEngine engine = InAppReplayEngine(
          recorder: rec,
          apiInspector: api,
          store: store,
          readConfig: () => config,
        );
        engine.stepWaitTimeout = const Duration(milliseconds: 1200);
        try {
          var applied = false;
        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return Scaffold(
                  body: Column(
                    children: <Widget>[
                      Semantics(
                        identifier: 'product_res_total_count',
                        container: true,
                        child: const Text('42 sản phẩm'),
                      ),
                      Semantics(
                        identifier: 'sheet_product_btn_apply',
                        container: true,
                        button: true,
                        onTap: () => setState(() => applied = true),
                        child: GestureDetector(
                          onTap: () => setState(() => applied = true),
                          child: const Text('Áp dụng'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        const SavedTestCaseModel tc = SavedTestCaseModel(
          id: 'tc_regex_formula',
          caseCode: 'TC_RF',
          title: 'Regex + Optional + Formula',
          expectedResult: 'OK',
          createdAtIso: '2026-12-18T00:00:00Z',
          steps: <RecordedStepModel>[
            // Optional popup that does NOT exist -> must skip cleanly.
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-18T00:00:01Z',
              actionType: RecordedActionType.tap,
              route: '/',
              semanticsId: 'non_existent_update_popup',
              optional: true,
              timeoutMs: 400,
            ),
            // Capture live count.
            RecordedStepModel(
              stepIndex: 2,
              timestampIso: '2026-12-18T00:00:02Z',
              actionType: RecordedActionType.captureVar,
              route: '/',
              semanticsId: 'product_res_total_count',
              variableName: 'total_all',
            ),
            // Tap button via regex ID.
            RecordedStepModel(
              stepIndex: 3,
              timestampIso: '2026-12-18T00:00:03Z',
              actionType: RecordedActionType.tap,
              route: '/',
              semanticsId: '(sheet_)?product_btn_(?:apply|save)',
            ),
            // Assert formula matches captured variable.
            RecordedStepModel(
              stepIndex: 4,
              timestampIso: '2026-12-18T00:00:04Z',
              actionType: RecordedActionType.assertPin,
              route: '/',
              semanticsId: 'product_res_total_count',
              assertRule: AssertRuleType.formula,
              expectedValue: 'total_all',
              tolerance: 0,
            ),
          ],
        );

        await tester.runAsync(() async {
          final Future<void> runFuture = engine.startQueue(<SavedTestCaseModel>[tc]);
          for (var i = 0; i < 40; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 80));
            await tester.pump();
            if (engine.state.value.phase == ReplayPhase.waitingTester) break;
          }
          await runFuture;
        });

          expect(applied, isTrue);
          expect(engine.state.value.phase, ReplayPhase.waitingTester);
          expect(engine.state.value.stepFailures, isEmpty);
        } finally {
          engine.dispose();
        }
      },
    );
  });
}
