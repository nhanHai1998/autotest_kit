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

  void _openFilterSheet() {
    showAutoTestSheet<void>(
      context: context,
      builder: (_) => ListenableBuilder(
        listenable: _controller,
        builder: (BuildContext ctx, _) => SavedCasesFilterPanel(
          controller: _controller,
          isSheet: true,
        ),
      ),
    );
  }

  void _openMoreActionsSheet({
    required bool hasCases,
    required TestAccountProfileModel? activeAccount,
  }) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext ctx) => CupertinoActionSheet(
        title: const Text('Thao tác Kho Case'),
        actions: <Widget>[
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
        final int activeFilters = _controller.activeFilterCount;

        final double width = MediaQuery.sizeOf(context).width;
        final bool isNarrow = width < 460;
        final bool showSideFilter = width >= 760;

        final Widget mainColumn = Column(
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
                  if (!showSideFilter) ...<Widget>[
                    const SizedBox(width: 8),
                    AutoTestButton(
                      label: activeFilters > 0
                          ? 'Lọc ($activeFilters)'
                          : 'Lọc',
                      icon: CupertinoIcons.slider_horizontal_3,
                      variant: activeFilters > 0
                          ? AutoTestButtonVariant.primary
                          : AutoTestButtonVariant.tonal,
                      size: AutoTestButtonSize.compact,
                      onPressed: _openFilterSheet,
                    ),
                  ],
                  const SizedBox(width: 6),
                  AutoTestButton(
                    label: 'Chọn hết',
                    variant: AutoTestButtonVariant.tonal,
                    size: AutoTestButtonSize.compact,
                    onPressed:
                        visible.isEmpty ? null : _controller.selectAllVisible,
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
                      child: SavedCasesEmptyState(hasAnyCases: all.isNotEmpty),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: visible.length,
                      itemBuilder: (BuildContext ctx, int index) {
                        final SavedTestCaseModel item = visible[index];
                        return SavedCaseCard(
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
                        );
                      },
                    ),
            ),
          ],
        );

        return AutoTestPageShell(
          title: isNarrow ? 'Kho Case' : 'Kho Case & Chạy lại',
          subtitle: visible.length == all.length
              ? '${all.length} case${gitConfig.isConfigured ? ' (${_controller.gitCount} Git)' : ''}'
              : 'Đang hiện ${visible.length} / ${all.length} case',
          actions: <Widget>[
            SavedCasesHeaderAction(
              icon: CupertinoIcons.square_stack_3d_up,
              label: isNarrow ? 'Ghép' : 'Ghép hành trình',
              color: AutoTestColors.primary,
              onPressed: _controller.busy ? null : _onComposeJourneyPressed,
            ),
            SavedCasesHeaderAction(
              icon: CupertinoIcons.arrow_2_circlepath,
              label: isNarrow
                  ? 'Git'
                  : (gitConfig.isConfigured ? 'Kéo Git' : 'Gắn Git'),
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
          ),
          body: showSideFilter
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: mainColumn),
                    SavedCasesFilterPanel(controller: _controller),
                  ],
                )
              : mainColumn,
        );
      },
    );
  }
}
