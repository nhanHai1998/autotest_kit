import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

part 'saved_cases_controller_actions.dart';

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

  int get currentRouteCount => allCases.where(matchesCurrentRoute).length;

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

  /// Selected cases in the order the tester ticked them (= run order).
  List<SavedTestCaseModel> get selectedCases => <SavedTestCaseModel>[
        for (final String id in _selectedIds)
          ...allCases.where((SavedTestCaseModel c) => c.id == id),
      ];

  List<SavedTestCaseModel> get filteredCases {
    final String q = _searchQuery.trim().toLowerCase();
    return allCases.where((SavedTestCaseModel c) {
      if (_filter == SavedCaseFilter.git && !c.isFromGit) return false;
      if (_filter == SavedCaseFilter.failed &&
          c.status != SavedCaseStatus.failed) {
        return false;
      }
      if (_filter == SavedCaseFilter.passed &&
          c.status != SavedCaseStatus.passed) {
        return false;
      }
      if (_onlyCurrentRoute && !matchesCurrentRoute(c)) return false;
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

  /// Moves a selected case inside the run order.
  void reorderSelected(int oldIndex, int newIndex) {
    final List<String> ids = _selectedIds.toList();
    if (oldIndex < 0 || oldIndex >= ids.length) return;
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    target = target.clamp(0, ids.length - 1);
    final String moved = ids.removeAt(oldIndex);
    ids.insert(target, moved);
    _selectedIds
      ..clear()
      ..addAll(ids);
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

  void _notify() => notifyListeners();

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
