import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/controllers/saved_cases_controller.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/settings/settings_src.dart';

/// Typed result returned when [SavedCasesPage] closes to start an action on
/// the live host app: either replaying selected cases OR replaying steps `1..N`
/// of a case and immediately branching/inserting into live recording.
class SavedCasesPageResult {
  const SavedCasesPageResult.replay(this.replayCases)
      : forkRecord = null;

  const SavedCasesPageResult.forkRecord(this.forkRecord)
      : replayCases = const <SavedTestCaseModel>[];

  final List<SavedTestCaseModel> replayCases;
  final CaseStudioForkRecordAction? forkRecord;
}

/// On-device Saved Test Cases library (Apple iOS grouped style).
///
/// Pure presentation layer: delegates all state & business rules to
/// [SavedCasesController] and composes modular page-scoped widgets.
class SavedCasesPage extends StatefulWidget {
  const SavedCasesPage({super.key, this.controller});

  /// Optional injected controller for unit/widget testing.
  final SavedCasesController? controller;

  @override
  State<SavedCasesPage> createState() => _SavedCasesPageState();
}

class _SavedCasesPageState extends State<SavedCasesPage> {
  late final SavedCasesController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? SavedCasesController.fromKit();
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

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
      if (mounted) setState(() {});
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
              if (mounted) setState(() {});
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
      setState(() {});
      _controller.setNotice(
        'Đã chuyển tài khoản chạy sang "${picked.label}".',
        ok: true,
      );
    }
  }

  Future<void> _onShareCasePressed(SavedTestCaseModel item) async {
    final String code = _controller.generateShareCode(item);
    await Clipboard.setData(ClipboardData(text: code));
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
    if (forkAction != null && mounted) {
      Navigator.of(context).pop(SavedCasesPageResult.forkRecord(forkAction));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, _) {
        final List<SavedTestCaseModel> all = _controller.allCases;
        final List<SavedTestCaseModel> visible = _controller.filteredCases;
        final List<SavedTestCaseModel> chosen = _controller.selectedCases;
        final GitSuiteConfigModel gitConfig = AutoTestKit.settings.gitConfig;
        final TestAccountProfileModel? activeAccount =
            AutoTestKit.settings.activeTestAccount;
        final int accountCount = AutoTestKit.settings.testAccounts.length;

        final bool isNarrow = MediaQuery.sizeOf(context).width < 460;
        return AutoTestPageShell(
          title: isNarrow ? 'Kho Case' : 'Kho Case & Chạy lại',
          subtitle: gitConfig.isConfigured
              ? '${all.length} case (${_controller.gitCount} Git)'
              : '${all.length} case trên máy',
          actions: <Widget>[
            SavedCasesHeaderAction(
              icon: CupertinoIcons.arrow_2_circlepath,
              label: isNarrow
                  ? 'Git'
                  : (gitConfig.isConfigured ? 'Kéo Git' : 'Gắn Git'),
              color: AutoTestColors.violet,
              onPressed: _controller.busy ? null : _onSyncGitPressed,
            ),
            if (isNarrow) const SizedBox(width: 6),
          ],
          bottomBar: SavedCasesBottomBar(
            allCount: all.length,
            failedCount: _controller.failedCount,
            selectedCount: chosen.length,
            autoMode: AutoTestKit.replayer.preferredAutoMode,
            onToggleAutoMode: (bool next) {
              setState(() {
                AutoTestKit.replayer.preferredAutoMode = next;
              });
            },
            onClearSelection: _controller.clearSelection,
            onStartReplay: () => Navigator.of(context).pop(
              SavedCasesPageResult.replay(_controller.resolveReplayTargets()),
            ),
          ),
          body: Column(
            children: <Widget>[
              if (_controller.notice.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: AutoTestStatusBanner(
                    message: _controller.notice,
                    isSuccess: _controller.noticeOk,
                    onClose: _controller.dismissNotice,
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: <Widget>[
                    if (activeAccount != null || accountCount > 0) ...<Widget>[
                      ActiveAccountBar(
                        activeAccount: activeAccount,
                        accountCount: accountCount,
                        onTapSwitch: _onSwitchAccountPressed,
                      ),
                      const SizedBox(height: 10),
                    ],
                    SavedCasesTransferBar(
                      busy: _controller.busy,
                      hasCases: all.isNotEmpty,
                      onBackupDiscord: _onBackupPressed,
                      onImportDiscord: _onImportPressed,
                    ),
                    const SizedBox(height: 10),
                    SavedCasesFilterBar(
                      filter: _controller.filter,
                      totalCount: all.length,
                      gitCount: _controller.gitCount,
                      failedCount: _controller.failedCount,
                      passedCount: _controller.passedCount,
                      groups: _controller.availableGroups,
                      selectedGroup: _controller.selectedGroup,
                      currentRouteCount: _controller.currentRouteCount,
                      onlyCurrentRoute: _controller.onlyCurrentRoute,
                      onToggleCurrentRoute: _controller.toggleCurrentRouteOnly,
                      onFilterChanged: _controller.setFilter,
                      onGroupChanged: _controller.setSelectedGroup,
                      onSearchChanged: _controller.setSearchQuery,
                      onSelectOnlyFailed: _controller.selectOnlyFailed,
                      onSelectAllVisible: _controller.selectAllVisible,
                    ),
                    const SizedBox(height: 14),
                    if (visible.isEmpty)
                      SavedCasesEmptyState(hasAnyCases: all.isNotEmpty)
                    else
                      ...visible.map(
                        (SavedTestCaseModel item) => SavedCaseCard(
                          item: item,
                          selected: _controller.selectedIds.contains(item.id),
                          onToggleSelect: () =>
                              _controller.toggleSelection(item.id),
                          onRunSingle: () => Navigator.of(context).pop(
                            SavedCasesPageResult.replay(
                              <SavedTestCaseModel>[item],
                            ),
                          ),
                          onInspectSteps: () => _onInspectStepsPressed(item),
                          onCopyShareCode: () => _onShareCasePressed(item),
                          onPushToGit: gitConfig.isConfigured
                              ? () => _onPushCaseToGitPressed(item)
                              : null,
                          onDelete: () => _onDeleteCasePressed(item),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
