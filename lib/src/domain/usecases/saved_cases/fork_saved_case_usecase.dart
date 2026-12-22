import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/domain/repositories/saved_cases_repository.dart';

/// Reserved group label used for reusable step templates / subflows created
/// inside the on-device Case Studio.
const String kAutoTestTemplateGroup = 'Mẫu dùng chung';

/// Single-responsibility UseCase: creates a brand-new local [SavedTestCaseModel]
/// from an edited, filtered, reordered, or merged list of steps without
/// mutating the original source case (safe for bundled/Git baseline cases).
class ForkSavedCaseUseCase {
  const ForkSavedCaseUseCase(this._repository);

  final SavedCasesRepository _repository;

  Future<SavedTestCaseModel> call({
    required SavedTestCaseModel sourceCase,
    required List<RecordedStepModel> steps,
    required String title,
    String caseCode = '',
    String expectedResult = '',
    String groupName = '',
    bool asTemplate = false,
  }) async {
    final List<RecordedStepModel> reindexed = List<RecordedStepModel>.generate(
      steps.length,
      (int i) => steps[i].copyWith(stepIndex: i + 1),
    );
    final String resolvedTitle = title.trim().isNotEmpty
        ? title.trim()
        : (asTemplate
            ? 'Mẫu: ${sourceCase.title}'
            : '${sourceCase.title} (Bản mới)');
    final List<SavedTestCaseModel> existing = _repository.getAll();
    final String resolvedCode = caseCode.trim().isNotEmpty
        ? caseCode.trim()
        : SavedTestCaseModel.suggestCaseCode(
            title: resolvedTitle,
            existing: existing,
            taskKey: asTemplate ? 'TPL' : '',
          );
    final String resolvedRoute = reindexed.isNotEmpty
        ? reindexed.first.route
        : sourceCase.route;
    final String resolvedGroup = asTemplate
        ? kAutoTestTemplateGroup
        : (groupName.trim().isNotEmpty
            ? groupName.trim()
            : sourceCase.groupName);

    final SavedTestCaseModel forked = SavedTestCaseModel(
      id: 'case_${DateTime.now().microsecondsSinceEpoch}',
      caseCode: resolvedCode,
      title: resolvedTitle,
      expectedResult: expectedResult.trim().isNotEmpty
          ? expectedResult.trim()
          : sourceCase.expectedResult,
      createdAtIso: DateTime.now().toIso8601String(),
      steps: List<RecordedStepModel>.unmodifiable(reindexed),
      status: SavedCaseStatus.untested,
      route: resolvedRoute,
      sourcePath: '',
      groupName: resolvedGroup,
      envVariables: sourceCase.envVariables,
      requiredRole: sourceCase.requiredRole,
    );
    await _repository.upsert(forked);
    return forked;
  }
}
