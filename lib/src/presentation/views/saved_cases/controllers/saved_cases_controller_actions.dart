part of 'saved_cases_controller.dart';

/// Import, backup, Git sync/push, and case mutation actions for
/// [SavedCasesController].
extension SavedCasesControllerActions on SavedCasesController {
  bool isAutoImportableText(String raw) {
    final String t = raw.trim();
    return t.contains('autotestkit://case') ||
        t.startsWith('https://cdn.discordapp.com/') ||
        t.startsWith('https://media.discordapp.net/');
  }

  bool looksRelevantForImportInput(String raw) {
    final String t = raw.trim();
    return t.startsWith('http://') ||
        t.startsWith('https://') ||
        t.contains('autotestkit://case') ||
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
    _notify();
    final List<SavedTestCaseModel> saved =
        await _importYamlUseCase.commit(preview.entries);
    _busy = false;
    _sourceTab = SavedCaseSourceTab.personalDiscord;
    for (final SavedTestCaseModel item in saved) {
      _selectedIds.add(item.id);
    }
    final int warned = preview.warningCount;
    _noticeOk = warned == 0;
    _notice = '✅ Đã nhập ${saved.length} case YAML vào nhóm '
        '"${ImportYamlCasesUseCase.importGroup}"'
        '${warned > 0 ? ' (⚠️ $warned case có lệnh bị bỏ qua)' : ''}.';
    _notify();
    return true;
  }

  Future<bool> importCases(String rawInput) async {
    _busy = true;
    _noticeOk = true;
    _notice = 'Đang tải & nhập Case...';
    _notify();

    final ImportSavedCasesResult result = await _importUseCase(rawInput);
    _busy = false;
    if (!result.isSuccess) {
      _noticeOk = false;
      _notice = result.error ?? 'Nhập case thất bại.';
      _notify();
      return false;
    }

    _sourceTab = SavedCaseSourceTab.personalDiscord;
    for (final SavedTestCaseModel item in result.imported) {
      _selectedIds.add(item.id);
    }
    _noticeOk = true;
    _notice = result.imported.length == 1
        ? '✅ Đã nhập "${result.imported.first.title}" (${result.imported.first.actionableStepCount} bước)!'
        : '✅ Đã khôi phục ${result.imported.length} test case vào máy!';
    _notify();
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
    _notify();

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
    _notify();
  }

  /// Sends a specific subset of saved cases (1 or many) directly to a Discord
  /// channel stamped with [environment] (`82` / `UAT` / `''`), and updates
  /// each case's stored environment tag locally.
  Future<void> sendCasesToDiscord({
    required List<SavedTestCaseModel> cases,
    required String environment,
    required ReportChannelModel targetChannel,
    required String testerName,
    required String appName,
  }) async {
    if (cases.isEmpty) return;
    final List<SavedTestCaseModel> stamped = await stampCasesEnvironment(
      cases: cases,
      environment: environment,
    );
    final String normEnv = SavedTestCaseModel.normalizeEnvironment(environment);
    final String envLabel = normEnv.isNotEmpty ? '[$normEnv] ' : '';
    _busy = true;
    _noticeOk = true;
    _notice =
        'Đang gửi ${stamped.length} case ${envLabel}lên "${targetChannel.name}"...';
    _notify();

    final AutoTestReportResult res = await _backupUseCase(
      targetChannel: targetChannel,
      cases: stamped,
      testerName: testerName,
      appName: normEnv.isNotEmpty ? '$appName · [$normEnv]' : appName,
    );
    _busy = false;
    _noticeOk = res.success;
    _notice = res.success
        ? '✅ Đã gửi ${stamped.length} case ${envLabel}cho Dev qua "${targetChannel.name}"!'
        : '❌ Gửi cho Dev thất bại: ${res.message}';
    _notify();
  }

  /// Updates the environment tag (`82` / `UAT` / `''`) on [cases] in store.
  Future<List<SavedTestCaseModel>> stampCasesEnvironment({
    required List<SavedTestCaseModel> cases,
    required String environment,
  }) async {
    final String normEnv = SavedTestCaseModel.normalizeEnvironment(environment);
    final List<SavedTestCaseModel> out = <SavedTestCaseModel>[];
    for (final SavedTestCaseModel c in cases) {
      final SavedTestCaseModel next =
          c.environment == normEnv ? c : c.copyWith(environment: normEnv);
      if (next != c) await _repository.upsert(next);
      out.add(next);
    }
    return out;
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

  /// Installs the built-in sample templates (idempotent: existing ones stay).
  Future<int> installSampleTemplates() async {
    final Set<String> have =
        allCases.map((SavedTestCaseModel c) => c.id).toSet();
    var added = 0;
    for (final SavedTestCaseModel t in AutoTestSampleTemplates.build()) {
      if (have.contains(t.id)) continue;
      await _repository.upsert(t);
      added++;
    }
    setNotice(
      added == 0
          ? 'Các mẫu có sẵn đã được nạp trước đó (nhóm "$kAutoTestTemplateGroup").'
          : '✅ Đã nạp $added mẫu theo màn vào nhóm "$kAutoTestTemplateGroup".',
      ok: true,
    );
    return added;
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
    _notify();

    final SyncGitCasesResult res = await _syncGitUseCase(config: config);
    _busy = false;
    if (!res.isSuccess) {
      _noticeOk = false;
      _notice = res.error ?? 'Đồng bộ từ ${config.provider.label} thất bại.';
      _notify();
      return false;
    }

    _noticeOk = true;
    final String skippedSuffix = res.skippedFiles > 0
        ? ' (bỏ qua ${res.skippedFiles} file không hợp lệ)'
        : '';
    _notice =
        'Đã đồng bộ ${res.syncedCount} test case từ ${config.provider.label} (${config.branch})$skippedSuffix.';
    _notify();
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
    _notify();

    final GitPushFileResult res = await _pushGitUseCase(
      testCase: testCase,
      config: config,
      testerName: testerName,
      activeAccount: activeAccount,
    );
    _busy = false;
    _noticeOk = res.success;
    _notice = res.message;
    _notify();
    return res.success;
  }

  Future<void> deleteCase(String id) async {
    _selectedIds.remove(id);
    await _repository.delete(id);
  }
}
