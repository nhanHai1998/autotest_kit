import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

part 'saved_cases_controller_actions.dart';

enum SavedCaseFilter { all, git, failed, passed }

/// Top-level source tab separating Tester/Discord cases from Build-bundled cases.
enum SavedCaseSourceTab {
  personalDiscord('Discord & Của tôi'),
  bundledBuild('Sẵn trong App');

  const SavedCaseSourceTab(this.labelVi);
  final String labelVi;
}

/// Ordering / grouping mode for the Saved Cases list.
enum SavedCaseSortOrder {
  groupedByFeature('Gom theo Tính năng'),
  failedFirst('Lỗi lên đầu'),
  newestFirst('Mới nhất'),
  codeAsc('Mã TC (A → Z)');

  const SavedCaseSortOrder(this.labelVi);
  final String labelVi;
}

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
    _sourceTab = _initialSourceTab();
    _repository.watchCases().addListener(_onCasesChanged);
  }

  SavedCaseSourceTab _initialSourceTab() {
    final List<SavedTestCaseModel> all = _repository.getAll();
    final bool hasPersonal =
        all.any((SavedTestCaseModel c) => c.isPersonalOrDiscord);
    if (hasPersonal || all.isEmpty) {
      return SavedCaseSourceTab.personalDiscord;
    }
    return SavedCaseSourceTab.bundledBuild;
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

  SavedCaseSourceTab _sourceTab = SavedCaseSourceTab.personalDiscord;
  SavedCaseFilter _filter = SavedCaseFilter.all;
  SavedCaseSortOrder _sortOrder = SavedCaseSortOrder.groupedByFeature;
  String _selectedGroup = '';
  String _selectedBusinessType = '';
  String _selectedSquad = '';
  String _selectedTesterCode = '';
  String _selectedEnvironment = '';
  bool _onlyMine = false;
  bool _onlyCurrentRoute = false;
  String _searchQuery = '';
  final Set<String> _selectedIds = <String>{};
  bool _busy = false;
  String _notice = '';
  bool _noticeOk = true;

  SavedCaseSourceTab get sourceTab => _sourceTab;
  SavedCaseFilter get filter => _filter;
  SavedCaseSortOrder get sortOrder => _sortOrder;
  String get selectedGroup => _selectedGroup;
  String get selectedBusinessType => _selectedBusinessType;
  String get selectedSquad => _selectedSquad;
  String get selectedTesterCode => _selectedTesterCode;
  String get selectedEnvironment => _selectedEnvironment;
  bool get onlyMine => _onlyMine;
  bool get onlyCurrentRoute => _onlyCurrentRoute;
  String get currentRoute => _currentRoute;
  String get searchQuery => _searchQuery;
  String get currentTesterCode => AutoTestKit.settings.effectiveTesterCode;
  Set<String> get selectedIds => Set<String>.unmodifiable(_selectedIds);
  bool get busy => _busy;
  String get notice => _notice;
  bool get noticeOk => _noticeOk;

  List<SavedTestCaseModel> get allCases => _repository.getAll();

  int get personalDiscordCount =>
      allCases.where((SavedTestCaseModel c) => c.isPersonalOrDiscord).length;

  int get bundledBuildCount =>
      allCases.where((SavedTestCaseModel c) => !c.isPersonalOrDiscord).length;

  /// Cases belonging to the currently active source tab (`Discord & Của tôi`
  /// vs `Sẵn trong App`).
  List<SavedTestCaseModel> get tabCases => allCases
      .where(
        (SavedTestCaseModel c) => _sourceTab == SavedCaseSourceTab.personalDiscord
            ? c.isPersonalOrDiscord
            : !c.isPersonalOrDiscord,
      )
      .toList();

  void setSourceTab(SavedCaseSourceTab next) {
    if (_sourceTab == next) return;
    _sourceTab = next;
    _selectedSquad = '';
    _selectedGroup = '';
    _selectedIds.clear();
    notifyListeners();
  }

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

  List<String> get availableGroupsForCurrentSquad {
    final Set<String> groups = <String>{};
    for (final SavedTestCaseModel c in allCases) {
      if (_selectedSquad.isNotEmpty && c.effectiveSquad != _selectedSquad) {
        continue;
      }
      if (c.groupName.isNotEmpty) groups.add(c.groupName);
    }
    return groups.toList()..sort();
  }

  int countForSquad(String squad) =>
      tabCases.where((SavedTestCaseModel c) => c.effectiveSquad == squad).length;

  int get activeFilterCount {
    var count = 0;
    if (_filter != SavedCaseFilter.all) count++;
    if (_onlyCurrentRoute) count++;
    if (_onlyMine) count++;
    if (_selectedSquad.isNotEmpty) count++;
    if (_selectedGroup.isNotEmpty) count++;
    if (_selectedBusinessType.isNotEmpty) count++;
    if (_selectedTesterCode.isNotEmpty) count++;
    if (_selectedEnvironment.isNotEmpty) count++;
    return count;
  }

  void resetAllFilters() {
    _filter = SavedCaseFilter.all;
    _onlyCurrentRoute = false;
    _onlyMine = false;
    _selectedSquad = '';
    _selectedGroup = '';
    _selectedBusinessType = '';
    _selectedTesterCode = '';
    _selectedEnvironment = '';
    notifyListeners();
  }

  List<String> get availableBusinessTypes {
    final Set<String> set = <String>{};
    for (final SavedTestCaseModel c in allCases) {
      if (c.businessType.isNotEmpty) set.add(c.businessType);
    }
    return set.toList()..sort();
  }

  List<String> get availableSquads {
    final Set<String> set = <String>{};
    for (final SavedTestCaseModel c in tabCases) {
      final String sq = c.effectiveSquad;
      if (sq.isNotEmpty) set.add(sq);
    }
    return set.toList()..sort(AutoTestKit.taxonomy.compareSquads);
  }

  List<String> get availableTesterCodes {
    final Set<String> set = <String>{};
    for (final SavedTestCaseModel c in allCases) {
      final String tc = c.effectiveTesterCode;
      if (tc.isNotEmpty) set.add(tc);
    }
    return set.toList()..sort();
  }

  List<String> get availableEnvironments {
    final Set<String> set = <String>{};
    for (final SavedTestCaseModel c in allCases) {
      if (c.environment.isNotEmpty) set.add(c.environment);
    }
    return set.toList()..sort();
  }

  int get myCasesCount {
    final String me = currentTesterCode;
    if (me.isEmpty) return 0;
    return allCases
        .where((SavedTestCaseModel c) => c.effectiveTesterCode == me)
        .length;
  }

  int get failedCount => tabCases
      .where((SavedTestCaseModel c) => c.status == SavedCaseStatus.failed)
      .length;

  int get passedCount => tabCases
      .where((SavedTestCaseModel c) => c.status == SavedCaseStatus.passed)
      .length;

  /// Selected cases in the order the tester ticked them (= run order).
  List<SavedTestCaseModel> get selectedCases => <SavedTestCaseModel>[
        for (final String id in _selectedIds)
          ...allCases.where((SavedTestCaseModel c) => c.id == id),
      ];

  List<SavedTestCaseModel> get filteredCases {
    final String q = _searchQuery.trim().toLowerCase();
    final List<SavedTestCaseModel> list = tabCases.where((SavedTestCaseModel c) {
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
      if (_onlyMine &&
          currentTesterCode.isNotEmpty &&
          c.effectiveTesterCode != currentTesterCode) {
        return false;
      }
      if (_selectedGroup.isNotEmpty && c.groupName != _selectedGroup) {
        return false;
      }
      if (_selectedBusinessType.isNotEmpty &&
          c.businessType != _selectedBusinessType) {
        return false;
      }
      if (_selectedSquad.isNotEmpty && c.effectiveSquad != _selectedSquad) {
        return false;
      }
      if (_selectedTesterCode.isNotEmpty &&
          c.effectiveTesterCode != _selectedTesterCode) {
        return false;
      }
      if (_selectedEnvironment.isNotEmpty &&
          c.environment != _selectedEnvironment) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.title.toLowerCase().contains(q) ||
          c.caseCode.toLowerCase().contains(q) ||
          c.expectedResult.toLowerCase().contains(q) ||
          c.groupName.toLowerCase().contains(q) ||
          c.businessType.toLowerCase().contains(q) ||
          c.effectiveSquad.toLowerCase().contains(q) ||
          c.effectiveTesterCode.toLowerCase().contains(q) ||
          c.environment.toLowerCase().contains(q) ||
          c.route.toLowerCase().contains(q);
    }).toList();

    int statusRank(SavedCaseStatus s) => switch (s) {
          SavedCaseStatus.failed => 0,
          SavedCaseStatus.untested => 1,
          SavedCaseStatus.passed => 2,
        };

    switch (_sortOrder) {
      case SavedCaseSortOrder.groupedByFeature:
        list.sort((SavedTestCaseModel a, SavedTestCaseModel b) {
          final int gCmp = displaySectionTitle(a)
              .toLowerCase()
              .compareTo(displaySectionTitle(b).toLowerCase());
          if (gCmp != 0) return gCmp;
          final int sCmp = statusRank(a.status).compareTo(statusRank(b.status));
          if (sCmp != 0) return sCmp;
          return a.caseCode.toLowerCase().compareTo(b.caseCode.toLowerCase());
        });
      case SavedCaseSortOrder.failedFirst:
        list.sort((SavedTestCaseModel a, SavedTestCaseModel b) {
          final int sCmp = statusRank(a.status).compareTo(statusRank(b.status));
          if (sCmp != 0) return sCmp;
          return b.createdAtIso.compareTo(a.createdAtIso);
        });
      case SavedCaseSortOrder.newestFirst:
        list.sort(
          (SavedTestCaseModel a, SavedTestCaseModel b) =>
              b.createdAtIso.compareTo(a.createdAtIso),
        );
      case SavedCaseSortOrder.codeAsc:
        list.sort(
          (SavedTestCaseModel a, SavedTestCaseModel b) =>
              a.caseCode.toLowerCase().compareTo(b.caseCode.toLowerCase()),
        );
    }
    return list;
  }

  /// Clean, branch-free section heading for grouping cases (e.g. `bill · sales_core`).
  static String displaySectionTitle(SavedTestCaseModel c) {
    final String sq = c.effectiveSquad;
    final String rawGroup = c.groupName.split('·').first.trim();
    final String feat = c.feature.isNotEmpty
        ? c.feature
        : (rawGroup.contains('/') ? rawGroup.split('/').last.trim() : rawGroup);
    if (sq.isNotEmpty && feat.isNotEmpty && sq.toLowerCase() != feat.toLowerCase()) {
      return '$sq · $feat';
    }
    if (feat.isNotEmpty) return feat;
    if (sq.isNotEmpty) return sq;
    return 'Chưa phân nhóm';
  }

  void setSortOrder(SavedCaseSortOrder next) {
    if (_sortOrder == next) return;
    _sortOrder = next;
    notifyListeners();
  }

  void selectCasesInSection(String sectionTitle) {
    for (final SavedTestCaseModel c in filteredCases) {
      if (displaySectionTitle(c) == sectionTitle) {
        _selectedIds.add(c.id);
      }
    }
    notifyListeners();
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

  void setSelectedBusinessType(String value) {
    if (_selectedBusinessType == value) return;
    _selectedBusinessType = value;
    notifyListeners();
  }

  void setSelectedSquad(String value) {
    if (_selectedSquad == value) return;
    _selectedSquad = value;
    // Clear selected feature group if it does not belong to the newly picked squad.
    if (value.isNotEmpty &&
        _selectedGroup.isNotEmpty &&
        !availableGroupsForCurrentSquad.contains(_selectedGroup)) {
      _selectedGroup = '';
    }
    notifyListeners();
  }

  void setSelectedTesterCode(String value) {
    if (_selectedTesterCode == value) return;
    _selectedTesterCode = value;
    if (value.isNotEmpty) _onlyMine = false;
    notifyListeners();
  }

  void setSelectedEnvironment(String value) {
    if (_selectedEnvironment == value) return;
    _selectedEnvironment = value;
    notifyListeners();
  }

  void toggleOnlyMine() {
    _onlyMine = !_onlyMine;
    if (_onlyMine) _selectedTesterCode = '';
    notifyListeners();
  }

  /// Creates an immediate 1-tap copy of [source] preserving all steps and
  /// tagging the current device's [currentTesterCode].
  Future<SavedTestCaseModel> duplicateCase(SavedTestCaseModel source) async {
    final DateTime now = DateTime.now();
    final String hhmm =
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final String me = currentTesterCode;
    final String nextCode = source.caseCode.isNotEmpty
        ? '${source.caseCode}_COPY_$hhmm'
        : 'TC_${me.isNotEmpty ? '${me}_' : ''}$hhmm';
    final SavedTestCaseModel copy = SavedTestCaseModel(
      id: 'case_${now.microsecondsSinceEpoch}',
      caseCode: nextCode,
      title: '${source.title} (Bản sao)',
      expectedResult: source.expectedResult,
      createdAtIso: now.toIso8601String(),
      steps: List<RecordedStepModel>.unmodifiable(source.steps),
      route: source.route,
      groupName: source.groupName,
      businessType: source.businessType,
      squad: source.squad,
      feature: source.feature,
      testerCode: me.isNotEmpty ? me : source.effectiveTesterCode,
      envVariables: source.envVariables,
      requiredRole: source.requiredRole,
    );
    await _repository.upsert(copy);
    setNotice('Đã nhân bản "${copy.title}".', ok: true);
    return copy;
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
