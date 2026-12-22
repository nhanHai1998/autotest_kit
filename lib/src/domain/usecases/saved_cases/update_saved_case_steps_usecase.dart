import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/domain/repositories/saved_cases_repository.dart';

/// Single-responsibility UseCase: replaces the step list of an existing
/// [SavedTestCaseModel] after editing, deleting, reordering, or appending
/// steps, re-indexing `1..N`, and persisting to the repository.
class UpdateSavedCaseStepsUseCase {
  const UpdateSavedCaseStepsUseCase(this._repository);

  final SavedCasesRepository _repository;

  Future<SavedTestCaseModel> call({
    required SavedTestCaseModel testCase,
    required List<RecordedStepModel> steps,
  }) async {
    final List<RecordedStepModel> reindexed = List<RecordedStepModel>.generate(
      steps.length,
      (int i) => steps[i].copyWith(stepIndex: i + 1),
    );
    final SavedTestCaseModel updated = testCase.copyWith(
      steps: List<RecordedStepModel>.unmodifiable(reindexed),
    );
    await _repository.upsert(updated);
    return updated;
  }
}
