part of 'saved_cases_page.dart';

extension _SavedCasesPageActions on _SavedCasesPageState {
  Future<void> _onImportPressed() async {
    final ClipboardData? clip = await Clipboard.getData(Clipboard.kTextPlain);
    final String clipText = clip?.text?.trim() ?? '';

    if (_controller.isAutoImportableText(clipText) && mounted) {
      final bool ok = await _controller.importCases(clipText);
      if (ok || !mounted) return;
    }
    if (!mounted) return;

    final String initialInput =
        _controller.looksRelevantForImportInput(clipText) ? clipText : '';
    final String? pasted = await showImportCaseDialog(
      context,
      initialValue: initialInput,
    );
    if (pasted == null || pasted.isEmpty || !mounted) return;
    if (_controller.isYamlInput(pasted)) {
      final YamlImportPreview preview = _controller.previewYaml(pasted);
      if (preview.isEmpty) {
        _controller.setNotice(
          'YAML không có bước nào chạy được (kiểm tra lại lệnh / thụt lề).',
          ok: false,
        );
        return;
      }
      final bool confirmed =
          await showYamlImportPreviewDialog(context, preview: preview);
      if (!confirmed || !mounted) return;
      await _controller.commitYaml(preview);
      return;
    }
    await _controller.importCases(pasted);
  }

  Future<void> _onBackupPressed() async {
    final List<SavedTestCaseModel> all = _controller.allCases;
    if (all.isEmpty) {
      _controller.setNotice('Chưa có case nào để sao lưu.', ok: false);
      return;
    }
    final List<ReportChannelModel> discordChannels = AutoTestKit
        .settings.effectiveChannels
        .where((ReportChannelModel c) => c.kind == ReportChannelKind.discord)
        .toList();
    if (discordChannels.isEmpty) {
      _controller.setNotice(
        'Chưa gắn kênh Discord nào — vào Kết nối để gắn Webhook trước khi sao lưu.',
        ok: false,
      );
      return;
    }

    ReportChannelModel? target = discordChannels.first;
    if (discordChannels.length > 1) {
      target = await showCupertinoModalPopup<ReportChannelModel>(
        context: context,
        builder: (BuildContext ctx) => CupertinoActionSheet(
          title: Text('Sao lưu ${all.length} case lên kênh Discord nào?'),
          message: const Text(
            'Giữ nguyên trạng thái Đạt / Đang lỗi / Chưa chạy, ghi chú và công thức để tester khác hoặc máy mới tiếp tục test ngay.',
          ),
          actions: discordChannels
              .map(
                (ReportChannelModel ch) => CupertinoActionSheetAction(
                  onPressed: () => Navigator.of(ctx).pop(ch),
                  child: Text(ch.name),
                ),
              )
              .toList(),
          cancelButton: CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Huỷ'),
          ),
        ),
      );
      if (target == null || !mounted) return;
    }

    await _controller.backupAllToDiscord(
      targetChannel: target,
      testerName: AutoTestKit.settings.testerName,
      appName: AutoTestKit.config.appName,
    );
  }

  Future<void> _onDeleteCasePressed(SavedTestCaseModel item) async {
    final bool? confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => CupertinoAlertDialog(
        title: const Text('Xoá test case này?'),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Xoá "${item.title}" khỏi Kho Case trên máy này?'),
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Huỷ'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _controller.deleteCase(item.id);
    }
  }

  Future<void> _onSyncGitPressed() async {
    final GitSuiteConfigModel gitConfig = AutoTestKit.settings.gitConfig;
    if (!gitConfig.isConfigured) {
      await Navigator.of(context).push<void>(
        CupertinoPageRoute<void>(
          builder: (_) => const AutoTestSettingsPage(),
        ),
      );
      if (!mounted) return;
      final GitSuiteConfigModel updated = AutoTestKit.settings.gitConfig;
      if (!updated.isConfigured) return;
      await _controller.syncFromGit(config: updated);
      return;
    }
    await _controller.syncFromGit(config: gitConfig);
  }

  Future<void> _onPushCaseToGitPressed(SavedTestCaseModel item) async {
    final GitSuiteConfigModel gitConfig = AutoTestKit.settings.gitConfig;
    if (!gitConfig.isConfigured) {
      _controller.setNotice(
        'Chưa gắn kho GitLab/GitHub — vào Kết nối để thiết lập trước.',
        ok: false,
      );
      return;
    }
    await _controller.pushCaseToGit(
      testCase: item,
      config: gitConfig,
      testerName: AutoTestKit.settings.testerName,
      activeAccount: AutoTestKit.settings.activeTestAccount,
    );
  }

  /// Lets QA send 1 or multiple already-saved cases directly to Dev (Discord,
  /// Git, or Copy) with explicit `[82]` / `[UAT]` / `Dùng chung` tagging.
  Future<void> _onSendCasesToDevPressed(List<SavedTestCaseModel> cases) async {
    if (cases.isEmpty) return;
    final List<ReportChannelModel> discordChannels = AutoTestKit
        .settings.effectiveChannels
        .where((ReportChannelModel c) => c.kind == ReportChannelKind.discord)
        .toList();
    final GitSuiteConfigModel gitConfig = AutoTestKit.settings.gitConfig;

    final String detectedEnv = SavedTestCaseModel.detectEnvironment(
      apiEntries: AutoTestKit.apiInspector.entries,
      fallbackConfigEnv: AutoTestKit.config.environment,
    );
    final SendCasesToDevSelection? picked = await showSendCasesToDevSheet(
      context: context,
      cases: cases,
      defaultEnvironment: detectedEnv,
      discordChannels: discordChannels,
      gitConfigured: gitConfig.isConfigured,
    );
    if (picked == null || !mounted) return;

    switch (picked.targetKind) {
      case SendToDevTargetKind.discord:
        final ReportChannelModel? ch = picked.channel;
        if (ch == null) return;
        await _controller.sendCasesToDiscord(
          cases: cases,
          environment: picked.environment,
          targetChannel: ch,
          testerName: AutoTestKit.settings.testerName,
          appName: AutoTestKit.config.appName,
        );
      case SendToDevTargetKind.git:
        final List<SavedTestCaseModel> stamped =
            await _controller.stampCasesEnvironment(
          cases: cases,
          environment: picked.environment,
        );
        for (final SavedTestCaseModel item in stamped) {
          if (!mounted) return;
          await _controller.pushCaseToGit(
            testCase: item,
            config: gitConfig,
            testerName: AutoTestKit.settings.testerName,
            activeAccount: AutoTestKit.settings.activeTestAccount,
          );
        }
      case SendToDevTargetKind.copyShareCode:
        final List<SavedTestCaseModel> stamped =
            await _controller.stampCasesEnvironment(
          cases: cases,
          environment: picked.environment,
        );
        if (stamped.length == 1) {
          await _onShareCasePressed(stamped.first);
        } else {
          final String bundleJson = SavedTestCaseModel.exportBundleJson(stamped);
          await Clipboard.setData(ClipboardData(text: bundleJson));
          final String envTag =
              picked.environment.isNotEmpty ? ' [${picked.environment}]' : '';
          _controller.setNotice(
            '✅ Đã copy bộ ${stamped.length} case$envTag! Dán gửi chat cho Dev — người nhận dán vào "Nhập" là nạp đủ cả bộ.',
            ok: true,
          );
        }
    }
  }

  Future<void> _onSwitchAccountPressed() async {
    final List<TestAccountProfileModel> accounts =
        AutoTestKit.settings.testAccounts;
    if (accounts.length <= 1) {
      await Navigator.of(context).push<void>(
        CupertinoPageRoute<void>(
          builder: (_) => const AutoTestSettingsPage(),
        ),
      );
      _refresh();
      return;
    }

    final String activeId = AutoTestKit.settings.activeTestAccount?.id ?? '';
    final TestAccountProfileModel? picked =
        await showCupertinoModalPopup<TestAccountProfileModel>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: const Text('Chọn tài khoản chạy loạt test'),
        message: const Text(
          r'Tự động điền ${USERNAME}, ${PASSWORD}, ${TENANT_CODE} riêng cho máy này.',
        ),
        actions: <Widget>[
          ...accounts.map(
            (TestAccountProfileModel acc) => CupertinoActionSheetAction(
              onPressed: () => Navigator.of(ctx).pop(acc),
              child: Text(
                acc.id == activeId
                    ? '✓ ${acc.label} (${acc.maskedUsername})'
                    : '${acc.label} (${acc.maskedUsername})',
              ),
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await Navigator.of(context).push<void>(
                CupertinoPageRoute<void>(
                  builder: (_) => const AutoTestSettingsPage(),
                ),
              );
              _refresh();
            },
            child: const Text('⚙ Quản lý / Thêm tài khoản...'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Đóng'),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await AutoTestKit.saveSettings(
      AutoTestKit.settings.copyWith(activeAccountId: picked.id),
    );
    if (mounted) {
      _refresh();
      _controller.setNotice(
        'Đã chuyển tài khoản chạy sang "${picked.label}".',
        ok: true,
      );
    }
  }

  /// Builds a brand-new journey from ANY part of ANY cases/templates.
  /// If the tester already ticked cases on the main list, pre-loads them into
  /// the basket so they can tweak steps or add more right away.
  Future<void> _onComposeJourneyPressed() async {
    final ComposeResult? res = await showComposeJourneySheet(
      context: context,
      availableCases: _controller.allCases,
      initialCases: _controller.selectedCases,
      confirmLabel: 'Tạo hành trình',
    );
    final SavedTestCaseModel? parent = res?.firstSource;
    if (res == null || parent == null || !mounted) return;
    final ForkCaseMetaResult? meta = await showForkCaseMetaDialog(
      context: context,
      sourceCase: parent,
      stepCount: res.steps.length,
      initialAsTemplate: false,
    );
    if (meta == null || !mounted) return;
    await _controller.forkCaseFromSteps(
      sourceCase: parent,
      steps: res.steps,
      title: meta.title,
      caseCode: meta.caseCode,
      expectedResult: meta.expectedResult,
      groupName: meta.groupName,
      asTemplate: meta.asTemplate,
    );
    _controller.clearSelection();
  }

  /// 1-tap merge: combines all currently ticked cases (from any squads/groups)
  /// into ONE single big test case in the order the tester arranges.
  Future<void> _onMergeSelectedCasesPressed() async {
    final List<SavedTestCaseModel> chosen = _controller.selectedCases;
    if (chosen.length < 2) {
      await _onComposeJourneyPressed();
      return;
    }
    final List<SavedTestCaseModel>? ordered = await showRunOrderSheet(
      context: context,
      cases: chosen,
      title: 'Ghép ${chosen.length} case thành 1 case lớn',
      subtitle: 'Kéo ☰ để xếp thứ tự trước/sau · Bấm ✕ để bỏ bớt',
      confirmLabel: 'Ghép thành 1 case',
      confirmIcon: CupertinoIcons.square_stack_3d_up,
    );
    if (ordered == null || ordered.isEmpty || !mounted) return;

    final List<RecordedStepModel> mergedSteps = <RecordedStepModel>[];
    var stepNo = 1;
    for (final SavedTestCaseModel c in ordered) {
      for (final RecordedStepModel s in c.steps) {
        mergedSteps.add(s.copyWith(stepIndex: stepNo++));
      }
    }
    if (mergedSteps.isEmpty) {
      _controller.setNotice(
        'Các case đã chọn chưa có bước nào để ghép.',
        ok: false,
      );
      return;
    }

    final SavedTestCaseModel first = ordered.first;
    final SavedTestCaseModel suggestedParent = first.copyWith(
      title: 'Ghép ${ordered.length} case: ${first.title}',
      expectedResult: ordered
          .map((SavedTestCaseModel c) => c.title)
          .join(' → '),
    );
    final ForkCaseMetaResult? meta = await showForkCaseMetaDialog(
      context: context,
      sourceCase: suggestedParent,
      stepCount: mergedSteps.length,
      initialAsTemplate: false,
    );
    if (meta == null || !mounted) return;

    await _controller.forkCaseFromSteps(
      sourceCase: first,
      steps: mergedSteps,
      title: meta.title,
      caseCode: meta.caseCode,
      expectedResult: meta.expectedResult,
      groupName: meta.groupName,
      asTemplate: meta.asTemplate,
    );
    _controller.clearSelection();
  }

  /// Silent-when-matched pre-flight check: verifies the active test account &
  /// live environment against [targets]'s requirements before starting replay.
  Future<void> _confirmPreflightAndReplay(
    List<SavedTestCaseModel> targets,
  ) async {
    if (targets.isEmpty) return;
    final AutoTestRuntimeSettings settings = AutoTestKit.settings;
    final String liveEnv = SavedTestCaseModel.detectEnvironment(
      apiEntries: AutoTestKit.apiInspector.entries,
      fallbackConfigEnv: AutoTestKit.config.environment,
    );
    final AccountPreflightResult check = AccountPreflightChecker.check(
      cases: targets,
      activeAccount: settings.activeTestAccount,
      allAccounts: settings.testAccounts,
      liveEnvironment: liveEnv,
    );
    if (check.hasMismatch) {
      final AccountPreflightDecision? decision =
          await showAccountPreflightDialog(
        context: context,
        result: check,
        activeAccount: settings.activeTestAccount,
      );
      if (decision == null ||
          decision.action == AccountPreflightAction.cancel ||
          !mounted) {
        return;
      }
      if (decision.action == AccountPreflightAction.openSettings) {
        await _onSwitchAccountPressed();
        return;
      }
      if (decision.action == AccountPreflightAction.switchAccount &&
          decision.selectedAccount != null) {
        await AutoTestKit.saveSettings(
          settings.copyWith(activeAccountId: decision.selectedAccount!.id),
        );
        if (!mounted) return;
      }
    }
    if (!mounted) return;
    Navigator.of(context).pop(SavedCasesPageResult.replay(targets));
  }

  Future<void> _onStartReplayPressed() async {
    final List<SavedTestCaseModel> chosen = _controller.selectedCases;
    if (chosen.length < 2) {
      await _confirmPreflightAndReplay(_controller.resolveReplayTargets());
      return;
    }
    // Several journeys picked: let the tester decide which one runs first.
    final List<SavedTestCaseModel>? ordered =
        await showRunOrderSheet(context: context, cases: chosen);
    if (ordered == null || !mounted) return;
    await _confirmPreflightAndReplay(ordered);
  }

  Future<void> _onShareCasePressed(SavedTestCaseModel item) async {
    final String code = _controller.generateShareCode(item);
    final String? formatted = await showShareCaseDialog(
      context: context,
      item: item,
      shareCode: code,
    );
    if (formatted == null || !mounted) return;
    await Clipboard.setData(ClipboardData(text: formatted));
    _controller.setNotice(
      '✅ Đã copy mã chia sẻ "${item.title}"! Dán gửi chat — người nhận dán vào "Nhập" là nạp ngay.',
      ok: true,
    );
  }

  Future<void> _onInspectStepsPressed(SavedTestCaseModel item) async {
    final CaseStudioForkRecordAction? forkAction =
        await SavedCaseStepsSheet.show(
      context,
      initialCase: item,
      allCases: _controller.allCases,
      onUpdateSteps: _controller.updateCaseSteps,
      onForkCase: _controller.forkCaseFromSteps,
    );
    if (forkAction == null || !mounted) return;
    if (forkAction.replayOnly) {
      final SavedTestCaseModel sliceCase = item.copyWith(
        title: '${item.title} (${forkAction.prefixSteps.length} bước chọn)',
        steps: forkAction.prefixSteps,
      );
      Navigator.of(context).pop(
        SavedCasesPageResult.replay(<SavedTestCaseModel>[sliceCase]),
      );
      return;
    }
    Navigator.of(context).pop(SavedCasesPageResult.forkRecord(forkAction));
  }
}
