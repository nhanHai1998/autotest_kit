import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/controllers/saved_cases_controller.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/widgets/saved_case_phone_tile.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/widgets/saved_cases_bottom_bar.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Dedicated Phone body for `SavedCasesPage` (`width < 760`).
///
/// Prioritizes vertical reading room & one-handed ergonomics:
/// - Row 1: Search field + compact Filter button (opens right-side drawer).
/// - Row 2: 1-tap horizontal Squad pill strip (`Tất cả`, `Kho`, `Bán hàng`...).
/// - Compact 2-line `SavedCasePhoneTile` rows (6–7 cases visible at once).
class SavedCasesPhoneBody extends StatelessWidget {
  const SavedCasesPhoneBody({
    super.key,
    required this.controller,
    required this.gitConfigured,
    required this.onOpenFilterDrawer,
    required this.onImportDiscord,
    required this.onRunSingle,
    required this.onInspectSteps,
    required this.onCopyShareCode,
    required this.onDelete,
    this.onSendToDev,
    this.onPushToGit,
  });

  final SavedCasesController controller;
  final bool gitConfigured;
  final VoidCallback onOpenFilterDrawer;
  final VoidCallback onImportDiscord;
  final ValueChanged<SavedTestCaseModel> onRunSingle;
  final ValueChanged<SavedTestCaseModel> onInspectSteps;
  final ValueChanged<SavedTestCaseModel> onCopyShareCode;
  final ValueChanged<SavedTestCaseModel> onDelete;
  final ValueChanged<SavedTestCaseModel>? onSendToDev;
  final ValueChanged<SavedTestCaseModel>? onPushToGit;

  @override
  Widget build(BuildContext context) {
    final List<SavedTestCaseModel> all = controller.allCases;
    final List<SavedTestCaseModel> visible = controller.filteredCases;
    final List<String> squads = controller.availableSquads;
    final int activeFilters = controller.activeFilterCount;
    final bool selectionMode = controller.selectedIds.isNotEmpty;

    return Column(
      children: <Widget>[
        // Top iOS 18+ Sliding Segmented Control separating Discord/Personal vs Build-bundled
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: SavedCasesSourceSegmentedBar(controller: controller),
        ),
        if (controller.notice.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: AutoTestStatusBanner(
              message: controller.notice,
              isSuccess: controller.noticeOk,
              onClose: controller.dismissNotice,
            ),
          ),
        // Row 1: Search + Filter Drawer trigger
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: AutoTestSearchField(
                  placeholder: 'Tìm tên case, mã TC, @tester...',
                  onChanged: controller.setSearchQuery,
                ),
              ),
              const SizedBox(width: 8),
              _PhoneFilterButton(
                activeCount: activeFilters,
                onTap: onOpenFilterDrawer,
              ),
            ],
          ),
        ),
        // Row 2: 1-tap horizontal Squad pill strip
        if (squads.isNotEmpty)
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: squads.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (BuildContext ctx, int idx) {
                  if (idx == 0) {
                    return Center(
                      child: AutoTestChip(
                        label: 'Tất cả (${controller.tabCases.length})',
                        selected: controller.selectedSquad.isEmpty,
                        color: AutoTestColors.primary,
                        compact: true,
                        onTap: () => controller.setSelectedSquad(''),
                      ),
                    );
                  }
                final String sq = squads[idx - 1];
                final int cnt = controller.countForSquad(sq);
                return Center(
                  child: AutoTestChip(
                    label: '$sq ($cnt)',
                    selected: controller.selectedSquad == sq,
                    color: AutoTestColors.primary,
                    compact: true,
                    onTap: () => controller.setSelectedSquad(
                      controller.selectedSquad == sq ? '' : sq,
                    ),
                  ),
                );
              },
            ),
          ),
        // Slim contextual strip ONLY when filters, failures, or selection exist
        if (activeFilters > 0 ||
            controller.failedCount > 0 ||
            selectionMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    selectionMode
                        ? 'Đã chọn ${controller.selectedIds.length}'
                        : '${visible.length}/${all.length} case',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.inkMuted,
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      if (activeFilters > 0)
                        AutoTestButton(
                          label: 'Bỏ lọc',
                          color: AutoTestColors.danger,
                          variant: AutoTestButtonVariant.plain,
                          size: AutoTestButtonSize.compact,
                          onPressed: controller.resetAllFilters,
                        ),
                      if (controller.failedCount > 0)
                        AutoTestButton(
                          label: 'Lỗi (${controller.failedCount})',
                          color: AutoTestColors.danger,
                          variant: AutoTestButtonVariant.tonal,
                          size: AutoTestButtonSize.compact,
                          onPressed: controller.selectOnlyFailed,
                        ),
                      AutoTestButton(
                        label: 'Chọn hết',
                        variant: AutoTestButtonVariant.tonal,
                        size: AutoTestButtonSize.compact,
                        onPressed: visible.isEmpty
                            ? null
                            : controller.selectAllVisible,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        // Main case list
        Expanded(
          child: visible.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: controller.sourceTab ==
                              SavedCaseSourceTab.personalDiscord &&
                          controller.personalDiscordCount == 0
                      ? SavedCasesDiscordEmptyCard(
                          onImportDiscord: onImportDiscord,
                        )
                      : SavedCasesEmptyState(hasAnyCases: all.isNotEmpty),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: visible.length,
                  itemBuilder: (BuildContext ctx, int index) {
                    final SavedTestCaseModel item = visible[index];
                    final bool grouped = controller.sortOrder ==
                        SavedCaseSortOrder.groupedByFeature;
                    final String secTitle =
                        SavedCasesController.displaySectionTitle(item);
                    final bool showHeader = grouped &&
                        (index == 0 ||
                            SavedCasesController.displaySectionTitle(
                                  visible[index - 1],
                                ) !=
                                secTitle);

                    final Widget tile = SavedCasePhoneTile(
                      item: item,
                      selected: controller.selectedIds.contains(item.id),
                      selectionMode: selectionMode,
                      onToggleSelect: () => controller.toggleSelection(item.id),
                      onRunSingle: () => onRunSingle(item),
                      onInspectSteps: () => onInspectSteps(item),
                      onCopyShareCode: () => onCopyShareCode(item),
                      onDuplicate: () => controller.duplicateCase(item),
                      onSendToDev: onSendToDev != null
                          ? () => onSendToDev!(item)
                          : null,
                      onPushToGit: gitConfigured && onPushToGit != null
                          ? () => onPushToGit!(item)
                          : null,
                      onDelete: () => onDelete(item),
                    );
                    if (!showHeader) return tile;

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
                            index == 0 ? 4 : 12,
                            0,
                            4,
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${secTitle.toUpperCase()} ($groupCount)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AutoTestColors.inkMuted,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                              AutoTestButton(
                                label: 'Chọn nhóm',
                                variant: AutoTestButtonVariant.plain,
                                size: AutoTestButtonSize.compact,
                                onPressed: () =>
                                    controller.selectCasesInSection(secTitle),
                              ),
                            ],
                          ),
                        ),
                        tile,
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Compact 1-row Phone bottom bar shown ONLY when at least 1 case is selected.
class SavedCasesPhoneBottomBar extends StatelessWidget {
  const SavedCasesPhoneBottomBar({
    super.key,
    required this.selectedCount,
    required this.autoMode,
    required this.onToggleAutoMode,
    required this.onClearSelection,
    required this.onStartReplay,
    this.onMergeSelected,
  });

  final int selectedCount;
  final bool autoMode;
  final ValueChanged<bool> onToggleAutoMode;
  final VoidCallback onClearSelection;
  final VoidCallback onStartReplay;
  final VoidCallback? onMergeSelected;

  @override
  Widget build(BuildContext context) {
    final bool canMerge = selectedCount >= 2 && onMergeSelected != null;
    return Row(
      children: <Widget>[
        AutoTestIconButton(
          icon: CupertinoIcons.xmark,
          size: 38,
          iconSize: 15,
          color: AutoTestColors.inkSecondary,
          backgroundColor: AutoTestColors.fillTertiary,
          tooltip: 'Bỏ chọn tất cả',
          onPressed: onClearSelection,
        ),
        const SizedBox(width: 6),
        // Compact 1-tap mode toggle (Auto vs Ask)
        AutoTestIconButton(
          icon: autoMode
              ? CupertinoIcons.bolt_fill
              : CupertinoIcons.hand_raised,
          size: 38,
          iconSize: 16,
          color: autoMode ? AutoTestColors.primary : AutoTestColors.inkSecondary,
          backgroundColor: autoMode
              ? AutoTestColors.primarySoft
              : AutoTestColors.fillTertiary,
          tooltip: autoMode
              ? 'Đang bật: Chạy thông suốt'
              : 'Đang bật: Hỏi sau mỗi case',
          onPressed: () => onToggleAutoMode(!autoMode),
        ),
        if (canMerge) ...<Widget>[
          const SizedBox(width: 6),
          AutoTestButton(
            label: 'Ghép',
            icon: CupertinoIcons.square_stack_3d_up,
            color: AutoTestColors.violet,
            variant: AutoTestButtonVariant.tonal,
            size: AutoTestButtonSize.regular,
            onPressed: onMergeSelected,
          ),
        ],
        const SizedBox(width: 6),
        Expanded(
          child: AutoTestButton(
            label: 'Chạy ($selectedCount)',
            icon: autoMode
                ? CupertinoIcons.bolt_fill
                : CupertinoIcons.play_fill,
            color: autoMode ? AutoTestColors.primary : AutoTestColors.success,
            variant: AutoTestButtonVariant.primary,
            size: AutoTestButtonSize.regular,
            expanded: true,
            onPressed: onStartReplay,
          ),
        ),
      ],
    );
  }
}

class _PhoneFilterButton extends StatelessWidget {
  const _PhoneFilterButton({
    required this.activeCount,
    required this.onTap,
  });

  final int activeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool hasFilters = activeCount > 0;
    return AutoTestButton(
      label: hasFilters ? 'Lọc ($activeCount)' : 'Lọc',
      icon: CupertinoIcons.slider_horizontal_3,
      variant: hasFilters
          ? AutoTestButtonVariant.primary
          : AutoTestButtonVariant.tonal,
      size: AutoTestButtonSize.regular,
      pill: true,
      onPressed: onTap,
    );
  }
}

/// Modern iOS 18+ sliding segmented tab bar separating **Discord & Của tôi**
/// from **Sẵn trong App** (build-bundled & Git cases).
class SavedCasesSourceSegmentedBar extends StatelessWidget {
  const SavedCasesSourceSegmentedBar({
    super.key,
    required this.controller,
  });

  final SavedCasesController controller;

  @override
  Widget build(BuildContext context) {
    final int discordCount = controller.personalDiscordCount;
    final int bundledCount = controller.bundledBuildCount;

    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<SavedCaseSourceTab>(
        groupValue: controller.sourceTab,
        backgroundColor: AutoTestColors.fillTertiary,
        thumbColor: AutoTestColors.surface,
        padding: const EdgeInsets.all(3),
        onValueChanged: (SavedCaseSourceTab? next) {
          if (next != null) controller.setSourceTab(next);
        },
        children: <SavedCaseSourceTab, Widget>{
          SavedCaseSourceTab.personalDiscord: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  CupertinoIcons.chat_bubble_2_fill,
                  size: 14,
                  color: controller.sourceTab ==
                          SavedCaseSourceTab.personalDiscord
                      ? AutoTestColors.discord
                      : AutoTestColors.inkMuted,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Discord & Của tôi ($discordCount)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: controller.sourceTab ==
                              SavedCaseSourceTab.personalDiscord
                          ? AutoTestColors.ink
                          : AutoTestColors.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SavedCaseSourceTab.bundledBuild: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  CupertinoIcons.cube_box_fill,
                  size: 14,
                  color: controller.sourceTab == SavedCaseSourceTab.bundledBuild
                      ? AutoTestColors.primary
                      : AutoTestColors.inkMuted,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Sẵn trong App ($bundledCount)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: controller.sourceTab ==
                              SavedCaseSourceTab.bundledBuild
                          ? AutoTestColors.ink
                          : AutoTestColors.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        },
      ),
    );
  }
}

/// Friendly iOS 18 empty card for the `Discord & Của tôi` tab so non-technical
/// testers immediately know how to import a case link from Discord.
class SavedCasesDiscordEmptyCard extends StatelessWidget {
  const SavedCasesDiscordEmptyCard({
    super.key,
    required this.onImportDiscord,
  });

  final VoidCallback onImportDiscord;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 360),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AutoTestColors.surface,
          borderRadius: BorderRadius.circular(AutoTestRadii.xl),
          border: Border.all(color: AutoTestColors.border, width: 0.7),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 54,
              height: 54,
              decoration: const BoxDecoration(
                color: AutoTestColors.discordSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                CupertinoIcons.chat_bubble_2_fill,
                size: 26,
                color: AutoTestColors.discord,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Chưa có case Discord / tự ghi nào',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AutoTestColors.ink,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Bấm nút bên dưới để dán link file từ Discord, hoặc bấm nút "Ghi test" ngoài màn hình để tự tạo case mới.\n\n(Các case đóng gói lúc build nằm riêng ở tab "Sẵn trong App".)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AutoTestColors.inkMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            AutoTestButton(
              label: 'Nhập case từ Discord',
              icon: CupertinoIcons.tray_arrow_down_fill,
              color: AutoTestColors.discord,
              variant: AutoTestButtonVariant.primary,
              size: AutoTestButtonSize.large,
              pill: true,
              expanded: true,
              onPressed: onImportDiscord,
            ),
          ],
        ),
      ),
    );
  }
}
