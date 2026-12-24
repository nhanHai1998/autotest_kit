import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/controllers/saved_cases_controller.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/settings/settings_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

part 'saved_cases_page_actions.dart';

/// Typed result returned when [SavedCasesPage] closes to start an action on
/// the live host app: either replaying selected cases OR replaying steps `1..N`
/// of a case and immediately branching/inserting into live recording.
class SavedCasesPageResult {
  const SavedCasesPageResult.replay(this.replayCases) : forkRecord = null;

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

  void _refresh() {
    if (mounted) setState(() {});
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
              icon: CupertinoIcons.square_stack_3d_up,
              label: isNarrow ? 'Ghép' : 'Ghép hành trình',
              color: AutoTestColors.primary,
              onPressed: _controller.busy ? null : _onComposeJourneyPressed,
            ),
            const SizedBox(width: 6),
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
            onStartReplay: _onStartReplayPressed,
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
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        minimumSize: const Size(0, 28),
                        onPressed: _controller.busy
                            ? null
                            : _controller.installSampleTemplates,
                        child: const Text(
                          '📚 Nạp mẫu testcase có sẵn (Đăng nhập, Tìm kiếm, Đơn hàng, Thanh toán, Thêm SP, Cuộn list)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AutoTestColors.violet,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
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
