import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/domain/repositories/saved_cases_repository.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Result of syncing a test case suite from a remote GitLab/GitHub repository.
class SyncGitCasesResult {
  const SyncGitCasesResult({
    this.syncedCount = 0,
    this.totalFiles = 0,
    this.skippedFiles = 0,
    this.error,
  });

  final int syncedCount;
  final int totalFiles;
  final int skippedFiles;
  final String? error;

  bool get isSuccess => error == null;
}

/// Single-responsibility UseCase: pulls `.json` and Maestro `.yaml`/`.yml`
/// test cases from GitLab (self-hosted or gitlab.com) or GitHub into the
/// on-device [SavedCasesRepository], preserving prior pass/fail verification
/// status for cases that were already run on this device.
class SyncGitCasesUseCase {
  const SyncGitCasesUseCase({
    required SavedCasesRepository repository,
    GitCaseRemoteDatasource remoteDatasource = const GitCaseRemoteDatasource(),
  })  : _repository = repository,
        _remoteDatasource = remoteDatasource;

  final SavedCasesRepository _repository;
  final GitCaseRemoteDatasource _remoteDatasource;

  Future<SyncGitCasesResult> call({required GitSuiteConfigModel config}) async {
    if (!config.isConfigured) {
      return const SyncGitCasesResult(
        error: 'Chưa cấu hình kho GitLab/GitHub trong Cài đặt.',
      );
    }

    final List<GitRemoteFileEntry> entries;
    try {
      entries = await _remoteDatasource.listCaseFiles(config: config);
    } on Object catch (err) {
      return SyncGitCasesResult(
        error: 'Không kết nối được ${config.provider.label}: $err',
      );
    }

    if (entries.isEmpty) {
      return SyncGitCasesResult(
        syncedCount: 0,
        totalFiles: 0,
        error:
            'Không tìm thấy file .json / .yaml nào trong "${config.directoryPath}" (nhánh ${config.branch}).',
      );
    }

    final Map<String, SavedTestCaseModel> existingById =
        <String, SavedTestCaseModel>{
      for (final SavedTestCaseModel c in _repository.getAll()) c.id: c,
    };

    var synced = 0;
    var skipped = 0;

    for (final GitRemoteFileEntry entry in entries) {
      try {
        final String raw = await _remoteDatasource.fetchFileContent(
          config: config,
          filePath: entry.path,
        );
        final List<SavedTestCaseModel> parsed = _parseRemoteFile(
          entry: entry,
          content: raw,
        );
        if (parsed.isEmpty) {
          skipped++;
          continue;
        }
        for (final SavedTestCaseModel item in parsed) {
          final SavedTestCaseModel? prev = existingById[item.id];
          final SavedTestCaseModel merged = prev == null
              ? item
              : item.copyWith(
                  status: prev.status,
                  lastRunAtIso: prev.lastRunAtIso,
                  lastNote: prev.lastNote,
                );
          await _repository.upsert(merged);
          synced++;
        }
      } on Object catch (_) {
        skipped++;
      }
    }

    return SyncGitCasesResult(
      syncedCount: synced,
      totalFiles: entries.length,
      skippedFiles: skipped,
    );
  }

  List<SavedTestCaseModel> _parseRemoteFile({
    required GitRemoteFileEntry entry,
    required String content,
  }) {
    if (entry.isYaml) {
      final SavedTestCaseModel? yamlCase = MaestroYamlCaseParser.parse(
        yamlText: content,
        filePath: entry.path,
      );
      return yamlCase != null
          ? <SavedTestCaseModel>[yamlCase]
          : const <SavedTestCaseModel>[];
    }

    final List<SavedTestCaseModel> jsonCases =
        SavedTestCaseModel.tryImportMany(content);
    if (jsonCases.isEmpty) return const <SavedTestCaseModel>[];
    final String group = _groupOf(entry.path);
    return jsonCases
        .asMap()
        .entries
        .map((MapEntry<int, SavedTestCaseModel> e) {
          final SavedTestCaseModel c = e.value;
          final String stableId = jsonCases.length == 1
              ? 'git_${_slug(entry.path)}'
              : 'git_${_slug(entry.path)}_${e.key + 1}';
          return SavedTestCaseModel(
            id: stableId,
            caseCode: c.caseCode,
            title: c.title,
            expectedResult: c.expectedResult,
            createdAtIso: c.createdAtIso,
            steps: c.steps,
            status: c.status,
            lastRunAtIso: c.lastRunAtIso,
            lastNote: c.lastNote,
            route: c.route,
            sourcePath: entry.path,
            groupName: group,
          );
        })
        .toList();
  }

  static String _groupOf(String path) {
    final List<String> segs =
        path.split('/').where((String s) => s.isNotEmpty).toList();
    return segs.length >= 2 ? segs[segs.length - 2] : 'git';
  }

  static String _slug(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
}
