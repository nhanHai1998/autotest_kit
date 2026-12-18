import '../../../storage/saved_cases_store.dart';

/// Single-responsibility UseCase: produces a compact GZIP share code for one
/// saved test case.
class ShareSavedCaseUseCase {
  const ShareSavedCaseUseCase();

  String call(SavedTestCaseModel testCase) => testCase.exportShareCode();
}
