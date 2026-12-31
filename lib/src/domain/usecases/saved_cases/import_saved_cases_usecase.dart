import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/domain/repositories/saved_cases_repository.dart';

/// Result of importing 1 or more saved test cases from a URL, short code, or JSON.
class ImportSavedCasesResult {
  const ImportSavedCasesResult({
    this.imported = const <SavedTestCaseModel>[],
    this.error,
  });

  final List<SavedTestCaseModel> imported;
  final String? error;

  bool get isSuccess => error == null && imported.isNotEmpty;
}

/// Single-responsibility UseCase: parses & persists test case(s) from a
/// Discord attachment URL, GZIP short code (`autotestkit://casez/...`),
/// backup bundle JSON, or `_session.json`.
class ImportSavedCasesUseCase {
  const ImportSavedCasesUseCase(this._repository);

  final SavedCasesRepository _repository;

  Future<ImportSavedCasesResult> call(String rawInput) async {
    final String trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return const ImportSavedCasesResult(error: 'Chưa có dữ liệu để nhập.');
    }

    String payload = trimmed;
    final RegExpMatch? embeddedShare = RegExp(
      r'autotestkit://casez?/[A-Za-z0-9_\-+=/.]+',
    ).firstMatch(trimmed);
    if (embeddedShare != null) {
      payload = embeddedShare.group(0)!;
    } else if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      try {
        payload = await _repository.fetchRemotePayload(trimmed);
      } on Object catch (err) {
        return ImportSavedCasesResult(
          error: 'Không tải được file từ link: $err',
        );
      }
    }

    final List<SavedTestCaseModel> parsed =
        SavedTestCaseModel.tryImportMany(payload);
    if (parsed.isEmpty) {
      return const ImportSavedCasesResult(
        error:
            'Không nhận diện được định dạng Case. Hãy dán Link file _session.json / _backup.json từ Discord hoặc mã autotestkit://casez/...',
      );
    }

    final bool fromUrl =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');
    final String taggedSource =
        fromUrl ? 'discord:link' : 'discord:code';

    final List<SavedTestCaseModel> saved = <SavedTestCaseModel>[];
    for (final SavedTestCaseModel item in parsed) {
      final SavedTestCaseModel tagged = item.isFromDiscord
          ? item
          : item.copyWith(sourcePath: taggedSource);
      await _repository.upsert(tagged);
      saved.add(tagged);
    }
    return ImportSavedCasesResult(imported: saved);
  }
}
