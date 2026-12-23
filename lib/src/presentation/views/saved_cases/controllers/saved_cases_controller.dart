import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

enum SavedCaseFilter { all, git, failed, passed }

/// Presentation controller (Clean Architecture) for `SavedCasesPage`.
///
/// Owns all UI state (filter, search query, selection, busy/notice flags) and
/// delegates every business action to single-responsibility Domain UseCases.
/// Contains zero `BuildContext` or Flutter widget dependencies.
class SavedCasesController extends ChangeNotifier {
  SavedCasesController({
    required SavedCasesRepository repository,
    required ImportSavedCasesUseCase importUseCase,
    ImportYamlCasesUseCase? importYamlUseCase,
    required BackupSavedCasesUseCase backupUseCase,
    required DeleteSavedCaseStepsUseCase deleteStepsUseCase,
    required ShareSavedCaseUseCase shareUseCase,
    ForkSavedCaseUseCase? forkCaseUseCase,
    UpdateSavedCaseStepsUseCase? updateStepsUseCase,
    SyncGitCasesUseCase? syncGitUseCase,
    PushCaseToGitUseCase? pushGitUseCase,
    String currentRoute = '',
  })  : _repository = repository,
        _importUseCase = importUseCase,
        _importYamlUseCase =
            importYamlUseCase ?? ImportYamlCasesUseCase(repository),
        _backupUseCase = backupUseCase,
        _deleteStepsUseCase = deleteStepsUseCase,
        _shareUseCase = shareUseCase,
        _forkCaseUseCase = forkCaseUseCase ?? ForkSavedCaseUseCase(repository),
        _updateStepsUseCase =
            updateStepsUseCase ?? UpdateSavedCaseStepsUseCase(repository),
        _syncGitUseCase =
            syncGitUseCase ?? SyncGitCasesUseCase(repository: repository),
        _pushGitUseCase =
            pushGitUseCase ?? PushCaseToGitUseCase(repository: repository),
        _currentRoute = currentRoute.trim() {
    _repository.watchCases().addListener(_onCasesChanged);
  }

  /// Default DI factory wired to [AutoTestKit.savedCasesRepository].
  factory SavedCasesController.fromKit() {
    final SavedCasesRepository repo = AutoTestKit.savedCasesRepository;
    return SavedCasesController(
      repository: repo,
      importUseCase: ImportSavedCasesUseCase(repo),
      importYamlUseCase: ImportYamlCasesUseCase(repo),
      backupUseCase: const BackupSavedCasesUseCase(),
      deleteStepsUseCase: DeleteSavedCaseStepsUseCase(repo),
      shareUseCase: const ShareSavedCaseUseCase(),
      syncGitUseCase: SyncGitCasesUseCase(repository: repo),
      pushGitUseCase: PushCaseToGitUseCase(repository: repo),
      currentRoute: AutoTestKit.recorder.currentRoute,
    );
  }

  final SavedCasesRepository _repository;
  final ImportSavedCasesUseCase _importUseCase;
  final ImportYamlCasesUseCase _importYamlUseCase;
  final BackupSavedCasesUseCase _backupUseCase;
  final DeleteSavedCaseStepsUseCase _deleteStepsUseCase;
  final ShareSavedCaseUseCase _shareUseCase;
  final ForkSavedCaseUseCase _forkCaseUseCase;
  final UpdateSavedCaseStepsUseCase _updateStepsUseCase;
  final SyncGitCasesUseCase _syncGitUseCase;
  final PushCaseToGitUseCase _pushGitUseCase;
  final String _currentRoute;

  SavedCaseFilter _filter = SavedCaseFilter.all;
  String _selectedGroup = '';
  bool _onlyCurrentRoute = false;
  String _searchQuery = '';
  final Set<String> _selectedIds = <String>{};
  bool _busy = false;
  String _notice = '';
  bool _noticeOk = true;

  SavedCaseFilter get filter => _filter;
  String get selectedGroup => _selectedGroup;
  bool get onlyCurrentRoute => _onlyCurrentRoute;
  String get currentRoute => _currentRoute;
  String get searchQuery => _searchQuery;
  Set<String> get selectedIds => Set<String>.unmodifiable(_selectedIds);
  bool get busy => _busy;
  String get notice => _notice;
  bool get noticeOk => _noticeOk;

  List<SavedTestCaseModel> get allCases => _repository.getAll();

  bool matchesCurrentRoute(SavedTestCaseModel c) {
    final String cur = _currentRoute.trim().toLowerCase();
    if (cur.isEmpty || cur == '/') return false;
    if (c.route.trim().toLowerCase() == cur) return true;
    return c.steps.any(
      (RecordedStepModel s) => s.route.trim().toLowerCase() == cur,
    );
  }

  int get currentRouteCount =>
      allCases.where(matchesCurrentRoute).length;

  int get gitCount =>
      allCases.where((SavedTestCaseModel c) => c.isFromGit).length;

  List<String> get availableGroups {
    final Set<String> groups = <String>{};
    for (final SavedTestCaseModel c in allCases) {
      if (c.groupName.isNotEmpty) groups.add(c.groupName);
    }
    final List<String> sorted = groups.toList()..sort();
    return sorted;
  }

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
      if (_filter == SavedCaseFilter.git && !c.isFromGit) {
        return false;
      }
      if (_filter == SavedCaseFilter.failed &&
          c.status != SavedCaseStatus.failed) {
        return false;
      }
      if (_filter == SavedCaseFilter.passed &&
          c.status != SavedCaseStatus.passed) {
        return false;
      }
      if (_onlyCurrentRoute && !matchesCurrentRoute(c)) {
        return false;
      }
      if (_selectedGroup.isNotEmpty && c.groupName != _selectedGroup) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.title.toLowerCase().contains(q) ||
          c.caseCode.toLowerCase().contains(q) ||
          c.expectedResult.toLowerCase().contains(q) ||
          c.groupName.toLowerCase().contains(q) ||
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

  void setSelectedGroup(String group) {
    if (_selectedGroup == group) return;
    _selectedGroup = group;
    notifyListeners();
  }

  void toggleCurrentRouteOnly() {
    _onlyCurrentRoute = !_onlyCurrentRoute;
    notifyListeners();
  }

  void selectAllVisible() {
    _selectedIds
      ..clear()
      ..addAll(filteredCases.map((SavedTestCaseModel c) => c.id));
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
        t.startsWith('[') ||
        ImportYamlCasesUseCase.looksLikeYaml(t);
  }

  /// Whether pasted [raw] is Maestro YAML (needs [previewYaml] + [commitYaml]).
  bool isYamlInput(String raw) => ImportYamlCasesUseCase.looksLikeYaml(raw);

  /// Parses pasted YAML without saving anything (see [commitYaml]).
  YamlImportPreview previewYaml(String raw) => _importYamlUseCase.preview(raw);

  /// Saves the previewed YAML cases (already confirmed by QA).
  Future<bool> commitYaml(YamlImportPreview preview) async {
    if (preview.isEmpty) {
      setNotice('Không có case YAML nào chạy được để nhập.', ok: false);
      return false;
    }
    _busy = true;
    notifyListeners();
    final List<SavedTestCaseModel> saved =
        await _importYamlUseCase.commit(preview.entries);
    _busy = false;
    for (final SavedTestCaseModel item in saved) {
      _selectedIds.add(item.id);
    }
    final int warned = preview.warningCount;
    _noticeOk = warned == 0;
    _notice = '✅ Đã nhập ${saved.length} case YAML vào nhóm '
        '"${ImportYamlCasesUseCase.importGroup}"'
        '${warned > 0 ? ' (⚠️ $warned case có lệnh bị bỏ qua)' : ''}.';
    notifyListeners();
    return true;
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

  Future<SavedTestCaseModel> updateCaseSteps({
    required SavedTestCaseModel testCase,
    required List<RecordedStepModel> steps,
  }) async {
    final SavedTestCaseModel updated = await _updateStepsUseCase(
      testCase: testCase,
      steps: steps,
    );
    setNotice(
      '✅ Đã lưu thay đổi cho "${updated.title}" (${updated.steps.length} bước).',
      ok: true,
    );
    return updated;
  }

  Future<SavedTestCaseModel> forkCaseFromSteps({
    required SavedTestCaseModel sourceCase,
    required List<RecordedStepModel> steps,
    required String title,
    String caseCode = '',
    String expectedResult = '',
    String groupName = '',
    bool asTemplate = false,
  }) async {
    final SavedTestCaseModel created = await _forkCaseUseCase(
      sourceCase: sourceCase,
      steps: steps,
      title: title,
      caseCode: caseCode,
      expectedResult: expectedResult,
      groupName: groupName,
      asTemplate: asTemplate,
    );
    _selectedIds.add(created.id);
    setNotice(
      asTemplate
          ? '🧱 Đã lưu mẫu "${created.title}" (${created.steps.length} bước) vào nhóm "$kAutoTestTemplateGroup"!'
          : '✨ Đã tạo case mới "${created.title}" (${created.steps.length} bước)!',
      ok: true,
    );
    return created;
  }

  Future<bool> syncFromGit({required GitSuiteConfigModel config}) async {
    _busy = true;
    _noticeOk = true;
    _notice = 'Đang đồng bộ bộ test case từ ${config.provider.label}...';
    notifyListeners();

    final SyncGitCasesResult res = await _syncGitUseCase(config: config);
    _busy = false;
    if (!res.isSuccess) {
      _noticeOk = false;
      _notice = res.error ?? 'Đồng bộ từ ${config.provider.label} thất bại.';
      notifyListeners();
      return false;
    }

    _noticeOk = true;
    final String skippedSuffix =
        res.skippedFiles > 0 ? ' (bỏ qua ${res.skippedFiles} file không hợp lệ)' : '';
    _notice =
        'Đã đồng bộ ${res.syncedCount} test case từ ${config.provider.label} (${config.branch})$skippedSuffix.';
    notifyListeners();
    return true;
  }

  Future<bool> pushCaseToGit({
    required SavedTestCaseModel testCase,
    required GitSuiteConfigModel config,
    String testerName = '',
    TestAccountProfileModel? activeAccount,
  }) async {
    _busy = true;
    _noticeOk = true;
    _notice = 'Đang đẩy "${testCase.title}" lên ${config.provider.label}...';
    notifyListeners();

    final GitPushFileResult res = await _pushGitUseCase(
      testCase: testCase,
      config: config,
      testerName: testerName,
      activeAccount: activeAccount,
    );
    _busy = false;
    _noticeOk = res.success;
    _notice = res.message;
    notifyListeners();
    return res.success;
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
