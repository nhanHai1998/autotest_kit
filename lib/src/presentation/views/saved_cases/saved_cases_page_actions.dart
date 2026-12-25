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
  Future<void> _onComposeJourneyPressed() async {
    final ComposeResult? res = await showComposeJourneySheet(
      context: context,
      availableCases: _controller.allCases,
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
  }

  Future<void> _onStartReplayPressed() async {
    final List<SavedTestCaseModel> chosen = _controller.selectedCases;
    if (chosen.length < 2) {
      Navigator.of(context).pop(
        SavedCasesPageResult.replay(_controller.resolveReplayTargets()),
      );
      return;
    }
    // Several journeys picked: let the tester decide which one runs first.
    final List<SavedTestCaseModel>? ordered =
        await showRunOrderSheet(context: context, cases: chosen);
    if (ordered == null || !mounted) return;
    Navigator.of(context).pop(SavedCasesPageResult.replay(ordered));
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
