import 'package:autotest_kit/autotest_kit.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/controllers/saved_cases_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemorySavedCasesRepository implements SavedCasesRepository {
  final ValueNotifier<List<SavedTestCaseModel>> _cases =
      ValueNotifier<List<SavedTestCaseModel>>(const <SavedTestCaseModel>[]);
  final Map<String, String> remotePayloads = <String, String>{};

  @override
  ValueListenable<List<SavedTestCaseModel>> watchCases() => _cases;

  @override
  List<SavedTestCaseModel> getAll() => _cases.value;

  @override
  Future<SavedTestCaseModel> upsert(SavedTestCaseModel item) async {
    final List<SavedTestCaseModel> next = List<SavedTestCaseModel>.from(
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
  Future<void> updateVerdict({
    required String id,
    required SavedCaseStatus status,
    String note = '',
  }) async {
    _cases.value = List<SavedTestCaseModel>.unmodifiable(
      _cases.value.map(
        (SavedTestCaseModel c) =>
            c.id == id ? c.copyWith(status: status, lastNote: note) : c,
      ),
    );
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
  Future<String> fetchRemotePayload(String url) async {
    final String? body = remotePayloads[url];
    if (body == null) throw StateError('Not found: $url');
    return body;
  }

  void dispose() => _cases.dispose();
}

SavedTestCaseModel _sampleCase({
  required String id,
  required String title,
  required SavedCaseStatus status,
}) {
  return SavedTestCaseModel(
    id: id,
    caseCode: 'TC_$id',
    title: title,
    route: '/sales',
    expectedResult: 'Hiển thị thành công',
    createdAtIso: '2026-01-01T00:00:00Z',
    status: status,
    steps: const <RecordedStepModel>[
      RecordedStepModel(
        stepIndex: 1,
        actionType: RecordedActionType.tap,
        route: '/sales',
        timestampIso: '2026-01-01T00:00:01Z',
        semanticsId: 'btn_pay',
        fallbackLabel: 'Thanh toán',
      ),
      RecordedStepModel(
        stepIndex: 2,
        actionType: RecordedActionType.tap,
        route: '/sales',
        timestampIso: '2026-01-01T00:00:02Z',
        fallbackLabel: 'Xác nhận',
      ),
      RecordedStepModel(
        stepIndex: 3,
        actionType: RecordedActionType.assertPin,
        route: '/sales',
        timestampIso: '2026-01-01T00:00:03Z',
        semanticsId: 'lbl_total',
        fallbackLabel: '100.000đ',
      ),
    ],
  );
}

void main() {
  test(
    'SavedCasesController filters, imports compact code & Discord URL, and deletes steps via UseCases',
    () async {
      final repo = _InMemorySavedCasesRepository();
      addTearDown(repo.dispose);

      final controller = SavedCasesController(
        repository: repo,
        importUseCase: ImportSavedCasesUseCase(repo),
        backupUseCase: const BackupSavedCasesUseCase(),
        deleteStepsUseCase: DeleteSavedCaseStepsUseCase(repo),
        shareUseCase: const ShareSavedCaseUseCase(),
      );
      addTearDown(controller.dispose);

      final failedCase = _sampleCase(
        id: '1',
        title: 'Lỗi thanh toán tiền mặt',
        status: SavedCaseStatus.failed,
      );
      final passedCase = _sampleCase(
        id: '2',
        title: 'Tạo đơn thành công',
        status: SavedCaseStatus.passed,
      );
      await repo.upsert(failedCase);
      await repo.upsert(passedCase);

      expect(controller.allCases.length, 2);
      expect(controller.failedCount, 1);
      expect(controller.passedCount, 1);

      controller.setFilter(SavedCaseFilter.failed);
      expect(
        controller.filteredCases.map((SavedTestCaseModel c) => c.id),
        <String>['1'],
      );

      controller.setFilter(SavedCaseFilter.all);
      controller.setSearchQuery('tiền mặt');
      expect(controller.filteredCases.length, 1);
      controller.setSearchQuery('');

      // Share & re-import via UseCases without any widget tree.
      final String shareCode = controller.generateShareCode(failedCase);
      expect(shareCode.startsWith('autotestkit://casez/'), isTrue);
      await controller.deleteCase('1');
      expect(controller.allCases.length, 1);

      final bool imported = await controller.importCases(shareCode);
      expect(imported, isTrue);
      expect(controller.allCases.length, 2);
      expect(controller.selectedIds.length, 1);
      expect(
        controller.selectedCases.first.title,
        'Lỗi thanh toán tiền mặt',
      );

      // Import from remote Discord URL through Repository abstraction.
      const discordUrl =
          'https://cdn.discordapp.com/attachments/1/2/autotest_cases_backup.json';
      repo.remotePayloads[discordUrl] =
          SavedTestCaseModel.exportBundleJson(<SavedTestCaseModel>[failedCase]);
      await repo.clearAll();
      expect(controller.allCases, isEmpty);

      final bool remoteOk = await controller.importCases(discordUrl);
      expect(remoteOk, isTrue);
      expect(controller.allCases.length, 1);

      // Multi-delete steps via DeleteSavedCaseStepsUseCase and verify re-indexing.
      final SavedTestCaseModel updated = await controller.deleteStepsFromCase(
        testCase: controller.allCases.first,
        stepIndices: const <int>{0, 1},
      );
      expect(updated.steps.length, 1);
      expect(updated.steps.first.stepIndex, 1);
      expect(updated.steps.first.semanticsId, 'lbl_total');
    },
  );
}
