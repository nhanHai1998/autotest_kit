import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/config/config_src.dart';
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

/// On-device Saved Test Cases library (Apple iOS / iPadOS split-view style).
///
/// On tablets (`width >= 760`), renders a clean 2-column layout with a lazy
/// `ListView.builder` on the left and a dedicated vertical Filter sidebar on
/// the right. On narrow phones, the same Filter panel opens as an iOS sheet.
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

  void _openRightFilterDrawer() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Đóng bộ lọc',
      barrierColor: Colors.black.withValues(alpha: 0.36),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (BuildContext ctx, _, __) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Colors.transparent,
          child: ListenableBuilder(
            listenable: _controller,
            builder: (BuildContext _, __) => SavedCasesFilterPanel(
              controller: _controller,
              isDrawer: true,
            ),
          ),
        ),
      ),
      transitionBuilder: (
        BuildContext ctx,
        Animation<double> anim,
        _,
        Widget child,
      ) {
        final CurvedAnimation curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  void _openMoreActionsSheet({
    required bool hasCases,
    required TestAccountProfileModel? activeAccount,
    bool includeGitSync = false,
    bool gitConfigured = false,
  }) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: const Text('Thao tác Kho Case'),
        actions: <Widget>[
          if (hasCases)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                final List<SavedTestCaseModel> targets =
                    _controller.selectedCases.isNotEmpty
                        ? _controller.selectedCases
                        : _controller.filteredCases;
                _onSendCasesToDevPressed(targets);
              },
              child: Text(
                _controller.selectedCases.isNotEmpty
                    ? 'Gửi ${_controller.selectedCases.length} case đang chọn cho Dev'
                    : 'Gửi bộ case cho Dev (Discord / Git / 82-UAT)',
              ),
            ),
          if (includeGitSync)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _onSyncGitPressed();
              },
              child: Text(
                gitConfigured
                    ? 'Đồng bộ kéo case từ Git'
                    : 'Gắn kho Git AutoTest',
              ),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _onImportPressed();
            },
            child: const Text('Nhập Case (Link Discord / Mã / YAML)'),
          ),
          if (hasCases)
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                _onBackupPressed();
              },
              child: const Text('Sao lưu toàn bộ Kho Case'),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _controller.installSampleTemplates();
            },
            child: const Text('Nạp bộ Test Case mẫu có sẵn'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _onSwitchAccountPressed();
            },
            child: Text(
              activeAccount != null
                  ? 'Tài khoản test: ${activeAccount.label}'
                  : 'Cài đặt Tài khoản test',
            ),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Đóng'),
        ),
      ),
    );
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

        final double width = MediaQuery.sizeOf(context).width;
        final bool isPhone = width < 760;

        if (isPhone) {
          return AutoTestPageShell(
            title: 'Kho Case',
            subtitle: visible.length == all.length
                ? '${all.length} case'
                : '${visible.length} / ${all.length} case',
            actions: <Widget>[
              if (_controller.sourceTab == SavedCaseSourceTab.personalDiscord)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: AutoTestButton(
                    label: 'Nhập Discord',
                    icon: CupertinoIcons.tray_arrow_down_fill,
                    color: AutoTestColors.discord,
                    variant: AutoTestButtonVariant.tonal,
                    size: AutoTestButtonSize.compact,
                    pill: true,
                    onPressed: _controller.busy ? null : _onImportPressed,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: AutoTestIconButton(
                  tooltip: 'Thêm lựa chọn',
                  icon: CupertinoIcons.ellipsis,
                  size: 38,
                  iconSize: 18,
                  color: AutoTestColors.ink,
                  backgroundColor: AutoTestColors.fillTertiary,
                  onPressed: _controller.busy
                      ? null
                      : () => _openMoreActionsSheet(
                            hasCases: all.isNotEmpty,
                            activeAccount: activeAccount,
                            includeGitSync: true,
                            gitConfigured: gitConfig.isConfigured,
                          ),
                ),
              ),
            ],
            bottomBar: chosen.isEmpty
                ? null
                : SavedCasesPhoneBottomBar(
                    selectedCount: chosen.length,
                    autoMode: AutoTestKit.replayer.preferredAutoMode,
                    onToggleAutoMode: (bool next) {
                      setState(() {
                        AutoTestKit.replayer.preferredAutoMode = next;
                      });
                    },
                    onClearSelection: _controller.clearSelection,
                    onStartReplay: _onStartReplayPressed,
                    onMergeSelected: chosen.length >= 2
                        ? _onMergeSelectedCasesPressed
                        : null,
                  ),
            body: SavedCasesPhoneBody(
              controller: _controller,
              gitConfigured: gitConfig.isConfigured,
              onOpenFilterDrawer: _openRightFilterDrawer,
              onImportDiscord: _onImportPressed,
              onRunSingle: (SavedTestCaseModel item) =>
                  _confirmPreflightAndReplay(<SavedTestCaseModel>[item]),
              onInspectSteps: _onInspectStepsPressed,
              onCopyShareCode: _onShareCasePressed,
              onSendToDev: (SavedTestCaseModel item) =>
                  _onSendCasesToDevPressed(<SavedTestCaseModel>[item]),
              onPushToGit: gitConfig.isConfigured
                  ? _onPushCaseToGitPressed
                  : null,
              onDelete: _onDeleteCasePressed,
            ),
          );
        }

        // Tablet / wide desktop layout (`width >= 760`): 2-column split view.
        final Widget tabletMainColumn = Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
              child: SavedCasesSourceSegmentedBar(controller: _controller),
            ),
            if (_controller.notice.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: AutoTestStatusBanner(
                  message: _controller.notice,
                  isSuccess: _controller.noticeOk,
                  onClose: _controller.dismissNotice,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: AutoTestSearchField(
                      placeholder: 'Tìm tên case, mã TC, squad, @tester...',
                      onChanged: _controller.setSearchQuery,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AutoTestButton(
                    label: 'Chọn hết',
                    variant: AutoTestButtonVariant.tonal,
                    size: AutoTestButtonSize.compact,
                    onPressed: visible.isEmpty
                        ? null
                        : _controller.selectAllVisible,
                  ),
                  if (_controller.failedCount > 0) ...<Widget>[
                    const SizedBox(width: 6),
                    AutoTestButton(
                      label: 'Lỗi (${_controller.failedCount})',
                      color: AutoTestColors.danger,
                      variant: AutoTestButtonVariant.tonal,
                      size: AutoTestButtonSize.compact,
                      onPressed: _controller.selectOnlyFailed,
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: _controller.sourceTab ==
                                  SavedCaseSourceTab.personalDiscord &&
                              _controller.personalDiscordCount == 0
                          ? SavedCasesDiscordEmptyCard(
                              onImportDiscord: _onImportPressed,
                            )
                          : SavedCasesEmptyState(hasAnyCases: all.isNotEmpty),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: visible.length,
                      itemBuilder: (BuildContext ctx, int index) {
                        final SavedTestCaseModel item = visible[index];
                        final bool grouped = _controller.sortOrder ==
                            SavedCaseSortOrder.groupedByFeature;
                        final String secTitle =
                            SavedCasesController.displaySectionTitle(item);
                        final bool showHeader = grouped &&
                            (index == 0 ||
                                SavedCasesController.displaySectionTitle(
                                      visible[index - 1],
                                    ) !=
                                    secTitle);
                        final Widget card = SavedCaseCard(
                          item: item,
                          selected: _controller.selectedIds.contains(item.id),
                          onToggleSelect: () =>
                              _controller.toggleSelection(item.id),
                          onRunSingle: () => _confirmPreflightAndReplay(
                            <SavedTestCaseModel>[item],
                          ),
                          onInspectSteps: () => _onInspectStepsPressed(item),
                          onCopyShareCode: () => _onShareCasePressed(item),
                          onDuplicate: () => _controller.duplicateCase(item),
                          onSendToDev: () => _onSendCasesToDevPressed(
                            <SavedTestCaseModel>[item],
                          ),
                          onPushToGit: gitConfig.isConfigured
                              ? () => _onPushCaseToGitPressed(item)
                              : null,
                          onDelete: () => _onDeleteCasePressed(item),
                        );
                        if (!showHeader) return card;
                        var groupCount = 0;
                        for (var j = index; j < visible.length; j++) {
                          if (SavedCasesController.displaySectionTitle(
                                visible[j],
                              ) ==
                              secTitle) {
                            groupCount++;
                          } else {
                            break;
                          }
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                4,
                                index == 0 ? 4 : 14,
                                2,
                                6,
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      '${secTitle.toUpperCase()} ($groupCount)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AutoTestColors.inkMuted,
                                        letterSpacing: 0.35,
                                      ),
                                    ),
                                  ),
                                  AutoTestButton(
                                    label: 'Chọn nhóm',
                                    variant: AutoTestButtonVariant.plain,
                                    size: AutoTestButtonSize.compact,
                                    onPressed: () => _controller
                                        .selectCasesInSection(secTitle),
                                  ),
                                ],
                              ),
                            ),
                            card,
                          ],
                        );
                      },
                    ),
            ),
          ],
        );

        return AutoTestPageShell(
          title: 'Kho Case & Chạy lại',
          subtitle: visible.length == all.length
              ? '${all.length} case${gitConfig.isConfigured ? ' (${_controller.gitCount} Git)' : ''}'
              : 'Đang hiện ${visible.length} / ${all.length} case',
          actions: <Widget>[
            SavedCasesHeaderAction(
              icon: CupertinoIcons.square_stack_3d_up,
              label: 'Ghép hành trình',
              color: AutoTestColors.primary,
              onPressed: _controller.busy ? null : _onComposeJourneyPressed,
            ),
            SavedCasesHeaderAction(
              icon: CupertinoIcons.arrow_2_circlepath,
              label: gitConfig.isConfigured ? 'Kéo Git' : 'Gắn Git',
              color: AutoTestColors.violet,
              onPressed: _controller.busy ? null : _onSyncGitPressed,
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: AutoTestIconButton(
                tooltip: 'Thêm thao tác',
                icon: CupertinoIcons.ellipsis,
                color: AutoTestColors.ink,
                backgroundColor: AutoTestColors.fillTertiary,
                onPressed: _controller.busy
                    ? null
                    : () => _openMoreActionsSheet(
                          hasCases: all.isNotEmpty,
                          activeAccount: activeAccount,
                        ),
              ),
            ),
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
            onMergeSelected:
                chosen.length >= 2 ? _onMergeSelectedCasesPressed : null,
          ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: tabletMainColumn),
              SavedCasesFilterPanel(controller: _controller),
            ],
          ),
        );
      },
    );
  }
}
