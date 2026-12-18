import 'package:flutter/foundation.dart';

import '../../../../autotest_kit.dart';
import '../../../../domain/repositories/saved_cases_repository.dart';
import '../../../../domain/usecases/saved_cases/backup_saved_cases_usecase.dart';
import '../../../../domain/usecases/saved_cases/delete_saved_case_steps_usecase.dart';
import '../../../../domain/usecases/saved_cases/import_saved_cases_usecase.dart';
import '../../../../domain/usecases/saved_cases/share_saved_case_usecase.dart';
import '../../../../models/report_channel_model.dart';
import '../../../../reporters/autotest_reporter.dart';
import '../../../../storage/saved_cases_store.dart';

enum SavedCaseFilter { all, failed, passed }

/// Presentation controller (Clean Architecture) for `SavedCasesPage`.
///
/// Owns all UI state (filter, search query, selection, busy/notice flags) and
/// delegates every business action to single-responsibility Domain UseCases.
/// Contains zero `BuildContext` or Flutter widget dependencies.
class SavedCasesController extends ChangeNotifier {
  SavedCasesController({
    required SavedCasesRepository repository,
    required ImportSavedCasesUseCase importUseCase,
    required BackupSavedCasesUseCase backupUseCase,
    required DeleteSavedCaseStepsUseCase deleteStepsUseCase,
    required ShareSavedCaseUseCase shareUseCase,
  })  : _repository = repository,
        _importUseCase = importUseCase,
        _backupUseCase = backupUseCase,
        _deleteStepsUseCase = deleteStepsUseCase,
        _shareUseCase = shareUseCase {
    _repository.watchCases().addListener(_onCasesChanged);
  }

  /// Default DI factory wired to [AutoTestKit.savedCasesRepository].
  factory SavedCasesController.fromKit() {
    final SavedCasesRepository repo = AutoTestKit.savedCasesRepository;
    return SavedCasesController(
      repository: repo,
      importUseCase: ImportSavedCasesUseCase(repo),
      backupUseCase: const BackupSavedCasesUseCase(),
      deleteStepsUseCase: DeleteSavedCaseStepsUseCase(repo),
      shareUseCase: const ShareSavedCaseUseCase(),
    );
  }

  final SavedCasesRepository _repository;
  final ImportSavedCasesUseCase _importUseCase;
  final BackupSavedCasesUseCase _backupUseCase;
  final DeleteSavedCaseStepsUseCase _deleteStepsUseCase;
  final ShareSavedCaseUseCase _shareUseCase;

  SavedCaseFilter _filter = SavedCaseFilter.all;
  String _searchQuery = '';
  final Set<String> _selectedIds = <String>{};
  bool _busy = false;
  String _notice = '';
  bool _noticeOk = true;

  SavedCaseFilter get filter => _filter;
  String get searchQuery => _searchQuery;
  Set<String> get selectedIds => Set<String>.unmodifiable(_selectedIds);
  bool get busy => _busy;
  String get notice => _notice;
  bool get noticeOk => _noticeOk;

  List<SavedTestCaseModel> get allCases => _repository.getAll();

  int get failedCount => allCases
      .where((SavedTestCaseModel c) => c.status == SavedCaseStatus.failed)
      .length;

  int get passedCount => allCases
      .where((SavedTestCaseModel c) => c.status == SavedCaseStatus.passed)
      .length;

  List<SavedTestCaseModel> get selectedCases => allCases
      .where((SavedTestCaseModel c) => _selectedIds.contains(c.id))
      .toList();

  List<SavedTestCaseModel> get filteredCases {
    final String q = _searchQuery.trim().toLowerCase();
    return allCases.where((SavedTestCaseModel c) {
      if (_filter == SavedCaseFilter.failed &&
          c.status != SavedCaseStatus.failed) {
        return false;
      }
      if (_filter == SavedCaseFilter.passed &&
          c.status != SavedCaseStatus.passed) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.title.toLowerCase().contains(q) ||
          c.caseCode.toLowerCase().contains(q) ||
          c.expectedResult.toLowerCase().contains(q) ||
          c.route.toLowerCase().contains(q);
    }).toList();
  }

  /// Resolves the cases to replay when the primary CTA is tapped.
  List<SavedTestCaseModel> resolveReplayTargets() {
    final List<SavedTestCaseModel> chosen = selectedCases;
    if (chosen.isNotEmpty) return chosen;
    final List<SavedTestCaseModel> fails = allCases
        .where((SavedTestCaseModel c) => c.status == SavedCaseStatus.failed)
        .toList();
    return fails.isNotEmpty ? fails : allCases;
  }

  void setFilter(SavedCaseFilter next) {
    if (_filter == next) return;
    _filter = next;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void toggleSelection(String id) {
    if (!_selectedIds.add(id)) {
      _selectedIds.remove(id);
    }
    notifyListeners();
  }

  void selectOnlyFailed() {
    _selectedIds
      ..clear()
      ..addAll(
        allCases
            .where((SavedTestCaseModel c) => c.status == SavedCaseStatus.failed)
            .map((SavedTestCaseModel c) => c.id),
      );
    notifyListeners();
  }

  void clearSelection() {
    _selectedIds.clear();
    notifyListeners();
  }

  void dismissNotice() {
    _notice = '';
    notifyListeners();
  }

  void setNotice(String message, {required bool ok}) {
    _notice = message;
    _noticeOk = ok;
    notifyListeners();
  }

  bool isAutoImportableText(String raw) {
    final String t = raw.trim();
    return t.startsWith('autotestkit://case') ||
        t.startsWith('https://cdn.discordapp.com/') ||
        t.startsWith('https://media.discordapp.net/');
  }

  bool looksRelevantForImportInput(String raw) {
    final String t = raw.trim();
    return t.startsWith('http://') ||
        t.startsWith('https://') ||
        t.startsWith('autotestkit://') ||
        t.startsWith('{') ||
        t.startsWith('[');
  }

  Future<bool> importCases(String rawInput) async {
    _busy = true;
    _noticeOk = true;
    _notice = 'Đang tải & nhập Case...';
    notifyListeners();

    final ImportSavedCasesResult result = await _importUseCase(rawInput);
    _busy = false;
    if (!result.isSuccess) {
      _noticeOk = false;
      _notice = result.error ?? 'Nhập case thất bại.';
      notifyListeners();
      return false;
    }

    for (final SavedTestCaseModel item in result.imported) {
      _selectedIds.add(item.id);
    }
    _noticeOk = true;
    _notice = result.imported.length == 1
        ? '✅ Đã nhập "${result.imported.first.title}" (${result.imported.first.actionableStepCount} bước)!'
        : '✅ Đã khôi phục ${result.imported.length} test case vào máy!';
    notifyListeners();
    return true;
  }

  Future<void> backupAllToDiscord({
    required ReportChannelModel targetChannel,
    required String testerName,
    required String appName,
  }) async {
    final List<SavedTestCaseModel> list = allCases;
    if (list.isEmpty) {
      setNotice('Chưa có case nào để sao lưu.', ok: false);
      return;
    }
    _busy = true;
    _noticeOk = true;
    _notice =
        'Đang gửi file sao lưu ${list.length} case lên "${targetChannel.name}"...';
    notifyListeners();

    final AutoTestReportResult res = await _backupUseCase(
      targetChannel: targetChannel,
      cases: list,
      testerName: testerName,
      appName: appName,
    );
    _busy = false;
    _noticeOk = res.success;
    _notice = res.success
        ? '☁️ Đã sao lưu đủ ${list.length} case lên "${targetChannel.name}"! Hỏng/đổi máy chỉ cần Copy Link file đó dán vào "Nhập".'
        : 'Lỗi sao lưu: ${res.message}';
    notifyListeners();
  }

  String generateShareCode(SavedTestCaseModel item) {
    final String code = _shareUseCase(item);
    setNotice(
      'Đã copy mã ngắn (${code.length} ký tự) của "${item.title}"! Gửi chat để máy khác dán vào "Nhập".',
      ok: true,
    );
    return code;
  }

  Future<SavedTestCaseModel> deleteStepsFromCase({
    required SavedTestCaseModel testCase,
    required Set<int> stepIndices,
  }) {
    return _deleteStepsUseCase(testCase: testCase, stepIndices: stepIndices);
  }

  Future<void> deleteCase(String id) async {
    _selectedIds.remove(id);
    await _repository.delete(id);
  }

  void _onCasesChanged() {
    final Set<String> existingIds =
        allCases.map((SavedTestCaseModel c) => c.id).toSet();
    _selectedIds.removeWhere((String id) => !existingIds.contains(id));
    notifyListeners();
  }

  @override
  void dispose() {
    _repository.watchCases().removeListener(_onCasesChanged);
    super.dispose();
  }
}
