import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/autotest_kit.dart';

class _InMemorySavedCasesRepo implements SavedCasesRepository {
  _InMemorySavedCasesRepo(List<SavedTestCaseModel> seed)
      : _cases = ValueNotifier<List<SavedTestCaseModel>>(
          List<SavedTestCaseModel>.unmodifiable(seed),
        );

  final ValueNotifier<List<SavedTestCaseModel>> _cases;

  @override
  ValueListenable<List<SavedTestCaseModel>> watchCases() => _cases;

  @override
  List<SavedTestCaseModel> getAll() => _cases.value;

  @override
  Future<SavedTestCaseModel> upsert(SavedTestCaseModel item) async {
    final List<SavedTestCaseModel> next = List<SavedTestCaseModel>.of(
      _cases.value,
    );
    final int idx = next.indexWhere((SavedTestCaseModel c) => c.id == item.id);
    if (idx >= 0) {
      next[idx] = item;
    } else {
      next.insert(0, item);
    }
    _cases.value = List<SavedTestCaseModel>.unmodifiable(next);
    return item;
  }

  @override
  Future<void> delete(String id) async {
    _cases.value = List<SavedTestCaseModel>.unmodifiable(
      _cases.value.where((SavedTestCaseModel c) => c.id != id),
    );
  }

  @override
  Future<void> clearAll() async {
    _cases.value = const <SavedTestCaseModel>[];
  }

  @override
  Future<String> fetchRemotePayload(String url) async => '';

  @override
  Future<void> updateVerdict({
    required String id,
    required SavedCaseStatus status,
    String note = '',
  }) async {}
}

RecordedStepModel _step(
  int index,
  String key, {
  RecordedActionType type = RecordedActionType.tap,
  String textValue = '',
  String deviceFilter = '',
  bool optional = false,
}) {
  return RecordedStepModel(
    stepIndex: index,
    timestampIso: '2026-12-22T00:00:00Z',
    actionType: type,
    route: '/~APP_ORDER/CREATEORDER',
    semanticsId: key,
    textValue: textValue,
    deviceFilter: deviceFilter,
    optional: optional,
  );
}

SavedTestCaseModel _sampleCase({
  String id = 'orig_1',
  String sourcePath = 'flows/bill/sales_core/baseline/01.yaml',
}) {
  return SavedTestCaseModel(
    id: id,
    caseCode: 'BH01_001',
    title: 'Bán hàng Tiền mặt',
    expectedResult: 'Thanh toán thành công',
    createdAtIso: '2026-12-22T00:00:00Z',
    route: '/~APP_ORDER/CREATEORDER',
    sourcePath: sourcePath,
    groupName: 'sales_core/baseline',
    steps: <RecordedStepModel>[
      _step(1, 'app_order_createorder_tap_select_product_sp1'),
      _step(
        2,
        'app_order_createorder_inp_quantity',
        type: RecordedActionType.input,
        textValue: '1',
      ),
      _step(3, 'app_order_createorder_btn_bills_pay'),
      _step(4, 'app_payment_paymentpage_btn_order_payorder'),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Case Studio UseCases & Recorder Fork/Insert', () {
    test('ForkSavedCaseUseCase creates clean local copy without mutating source', () async {
      final SavedTestCaseModel orig = _sampleCase();
      final _InMemorySavedCasesRepo repo = _InMemorySavedCasesRepo(
        <SavedTestCaseModel>[orig],
      );
      final ForkSavedCaseUseCase useCase = ForkSavedCaseUseCase(repo);

      // Delete middle step #2 & edit step #3 to phone-only, then fork as new case
      final List<RecordedStepModel> edited = <RecordedStepModel>[
        orig.steps[0],
        orig.steps[2].copyWith(deviceFilter: 'phone', optional: true),
        orig.steps[3],
      ];

      final SavedTestCaseModel created = await useCase(
        sourceCase: orig,
        steps: edited,
        title: 'Bán hàng nhanh (bỏ sửa SL)',
        caseCode: 'BH01_002',
      );

      expect(repo.getAll().length, 2);
      // Original bundled/Git case remains untouched
      expect(repo.getAll().last.steps.length, 4);
      expect(repo.getAll().last.sourcePath, orig.sourcePath);
      // Forked case is local, re-indexed 1..3, and preserves edits
      expect(created.id, isNot(orig.id));
      expect(created.sourcePath, isEmpty);
      expect(created.caseCode, 'BH01_002');
      expect(created.steps.map((RecordedStepModel s) => s.stepIndex), <int>[1, 2, 3]);
      expect(created.steps[1].deviceFilter, 'phone');
      expect(created.steps[1].optional, isTrue);
    });

    test('ForkSavedCaseUseCase saves reusable template under kAutoTestTemplateGroup', () async {
      final SavedTestCaseModel orig = _sampleCase();
      final _InMemorySavedCasesRepo repo = _InMemorySavedCasesRepo(
        <SavedTestCaseModel>[orig],
      );
      final ForkSavedCaseUseCase useCase = ForkSavedCaseUseCase(repo);

      final SavedTestCaseModel tpl = await useCase(
        sourceCase: orig,
        steps: orig.steps.sublist(0, 2),
        title: 'Mẫu chọn 1 SP',
        asTemplate: true,
      );

      expect(tpl.groupName, kAutoTestTemplateGroup);
      expect(tpl.steps.length, 2);
      expect(tpl.caseCode.startsWith('TPL_'), isTrue);
    });

    test('UpdateSavedCaseStepsUseCase re-indexes reordered and spliced steps', () async {
      final SavedTestCaseModel local = _sampleCase(id: 'local_1', sourcePath: '');
      final _InMemorySavedCasesRepo repo = _InMemorySavedCasesRepo(
        <SavedTestCaseModel>[local],
      );
      final UpdateSavedCaseStepsUseCase useCase =
          UpdateSavedCaseStepsUseCase(repo);

      // Reorder + append an extra step from another case
      final List<RecordedStepModel> merged = <RecordedStepModel>[
        local.steps[1],
        local.steps[0],
        _step(99, 'app_order_createorder_tap_config_surcharge'),
      ];

      final SavedTestCaseModel updated = await useCase(
        testCase: local,
        steps: merged,
      );

      expect(updated.steps.length, 3);
      expect(updated.steps.map((RecordedStepModel s) => s.stepIndex), <int>[1, 2, 3]);
      expect(updated.steps[0].semanticsId, 'app_order_createorder_inp_quantity');
      expect(updated.steps[2].semanticsId, 'app_order_createorder_tap_config_surcharge');
    });

    test('AutoTestActionRecorder startRecordingFromDraft splices prefix + new + suffix on stop', () {
      final AutoTestApiInspector api = AutoTestApiInspector();
      final AutoTestActionRecorder recorder = AutoTestActionRecorder(
        config: const AutoTestKitConfig(enabled: true),
        apiInspector: api,
      );

      final SavedTestCaseModel orig = _sampleCase();
      final List<RecordedStepModel> prefix = orig.steps.sublist(0, 2);
      final List<RecordedStepModel> suffix = orig.steps.sublist(2);

      recorder.startRecordingFromDraft(
        prefixSteps: prefix,
        suffixSteps: suffix,
        suggestedTitle: 'Bán hàng chèn phụ thu',
        suggestedExpected: 'Khớp tổng tiền có phụ thu',
        suggestedGroupName: 'surcharge/baseline',
        parentCaseCode: 'BH01_001',
      );

      expect(recorder.isRecording.value, isTrue);
      expect(recorder.isInsertRecording, isTrue);
      expect(recorder.pendingSuffixCount, 2);
      expect(recorder.steps.length, 2);
      expect(recorder.draftTitle, 'Bán hàng chèn phụ thu');
      expect(recorder.draftParentCaseCode, 'BH01_001');

      // Record a new step in the middle
      recorder.addAssertStep(
        hit: null,
        rule: AssertRuleType.visible,
        expectedValue: 'ok',
        note: 'Bước mới chèn giữa',
      );
      expect(recorder.steps.length, 3);

      // Stopping automatically splices suffix steps cleanly re-indexed 1..5
      recorder.stopRecording();
      expect(recorder.isRecording.value, isFalse);
      expect(recorder.isInsertRecording, isFalse);
      expect(recorder.steps.length, 5);
      expect(
        recorder.steps.map((RecordedStepModel s) => s.stepIndex),
        <int>[1, 2, 3, 4, 5],
      );
      expect(recorder.steps[0].semanticsId, 'app_order_createorder_tap_select_product_sp1');
      expect(recorder.steps[2].note, 'Bước mới chèn giữa');
      expect(recorder.steps[3].semanticsId, 'app_order_createorder_btn_bills_pay');
      expect(recorder.steps[4].semanticsId, 'app_payment_paymentpage_btn_order_payorder');
    });
  });
}
