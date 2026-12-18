import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/domain/repositories/saved_cases_repository.dart';

/// Single-responsibility UseCase: removes 1 or more selected step indices from
/// a [SavedTestCaseModel], cleanly re-indexes remaining steps (`1..N`), and
/// persists the updated case.
class DeleteSavedCaseStepsUseCase {
  const DeleteSavedCaseStepsUseCase(this._repository);

  final SavedCasesRepository _repository;

  Future<SavedTestCaseModel> call({
    required SavedTestCaseModel testCase,
    required Set<int> stepIndices,
  }) async {
    final List<RecordedStepModel> remaining = <RecordedStepModel>[];
    for (var i = 0; i < testCase.steps.length; i++) {
      if (!stepIndices.contains(i)) {
        remaining.add(
          testCase.steps[i].copyWith(stepIndex: remaining.length + 1),
        );
      }
    }
    final SavedTestCaseModel updated = testCase.copyWith(steps: remaining);
    await _repository.upsert(updated);
    return updated;
  }
}
