import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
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
  });
}
