import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/controllers/saved_cases_controller.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Clean iOS-styled vertical Filter Panel used as a docked right-hand sidebar
/// on tablets (`width >= 760`) and as a modal bottom sheet on narrow phones.
///
/// Organizes filters into crystal-clear sections (Trạng thái, Lọc nhanh,
/// Squad, Tính năng, Loại hình, Tester) so even a 1,500+ case library stays
/// effortless to scan and filter.
class SavedCasesFilterPanel extends StatelessWidget {
  const SavedCasesFilterPanel({
    super.key,
    required this.controller,
    this.isDrawer = false,
  });

  final SavedCasesController controller;
  final bool isDrawer;

  @override
  Widget build(BuildContext context) {
    final int activeCount = controller.activeFilterCount;
    final List<String> squads = controller.availableSquads;
    final List<String> features = controller.availableGroupsForCurrentSquad;
    final List<String> bizTypes = controller.availableBusinessTypes;
    final List<String> testers = controller.availableTesterCodes;
    final List<String> envs = controller.availableEnvironments;

    final Widget body = ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: <Widget>[
        // 0. Sắp xếp
        const _SectionLabel('SẮP XẾP'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: SavedCaseSortOrder.values.map((SavedCaseSortOrder order) {
            return AutoTestChip(
              label: order.labelVi,
              selected: controller.sortOrder == order,
              color: AutoTestColors.primary,
              compact: true,
              onTap: () => controller.setSortOrder(order),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // 1. Trạng thái
        const _SectionLabel('TRẠNG THÁI'),
        const SizedBox(height: 6),
        _StatusOptionRow(
          label: 'Tất cả',
          count: controller.allCases.length,
          selected: controller.filter == SavedCaseFilter.all,
          color: AutoTestColors.primary,
          onTap: () => controller.setFilter(SavedCaseFilter.all),
        ),
        _StatusOptionRow(
          label: 'Đang lỗi',
          count: controller.failedCount,
          selected: controller.filter == SavedCaseFilter.failed,
          color: AutoTestColors.danger,
          onTap: () => controller.setFilter(SavedCaseFilter.failed),
        ),
        _StatusOptionRow(
          label: 'Đã đạt',
          count: controller.passedCount,
          selected: controller.filter == SavedCaseFilter.passed,
          color: AutoTestColors.success,
          onTap: () => controller.setFilter(SavedCaseFilter.passed),
        ),
        if (controller.gitCount > 0)
          _StatusOptionRow(
            label: 'Từ Git',
            count: controller.gitCount,
            selected: controller.filter == SavedCaseFilter.git,
            color: AutoTestColors.violet,
            onTap: () => controller.setFilter(SavedCaseFilter.git),
          ),

        // 2. Lọc nhanh
        if (controller.currentRouteCount > 0 ||
            controller.myCasesCount > 0) ...<Widget>[
          const SizedBox(height: 16),
          const _SectionLabel('LỌC NHANH'),
          const SizedBox(height: 6),
          if (controller.currentRouteCount > 0)
            _QuickSwitchRow(
              icon: CupertinoIcons.location_fill,
              iconColor: AutoTestColors.primary,
              label: 'Chỉ màn đang mở (${controller.currentRouteCount})',
              value: controller.onlyCurrentRoute,
              onChanged: (_) => controller.toggleCurrentRouteOnly(),
            ),
          if (controller.myCasesCount > 0)
            _QuickSwitchRow(
              icon: CupertinoIcons.person_fill,
              iconColor: AutoTestColors.violet,
              label:
                  'Của tôi @${controller.currentTesterCode} (${controller.myCasesCount})',
              value: controller.onlyMine,
              onChanged: (_) => controller.toggleOnlyMine(),
            ),
        ],

        // 3. Squad / Phân hệ
        if (squads.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _SectionLabel('SQUAD / PHÂN HỆ (${squads.length})'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: squads.map((String sq) {
              final int cnt = controller.countForSquad(sq);
              return AutoTestChip(
                label: '$sq ($cnt)',
                selected: controller.selectedSquad == sq,
                color: AutoTestColors.primary,
                compact: true,
                onTap: () => controller.setSelectedSquad(
                  controller.selectedSquad == sq ? '' : sq,
                ),
              );
            }).toList(),
          ),
        ],

        // 4. Tính năng (scoped to selected Squad when picked!)
        if (features.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _CollapsibleFilterSection(
            title: controller.selectedSquad.isNotEmpty
                ? 'TÍNH NĂNG · ${controller.selectedSquad.toUpperCase()} (${features.length})'
                : 'TÍNH NĂNG (${features.length})',
            collapsible: isDrawer,
            initiallyExpanded: !isDrawer ||
                controller.selectedSquad.isNotEmpty ||
                controller.selectedGroup.isNotEmpty,
            activeSummary: controller.selectedGroup.isNotEmpty
                ? _cleanFeatureLabel(controller.selectedGroup)
                : null,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: features.map((String g) {
                final String cleanLabel = _cleanFeatureLabel(g);
                return AutoTestChip(
                  label: cleanLabel,
                  selected: controller.selectedGroup == g,
                  color: AutoTestColors.violet,
                  compact: true,
                  onTap: () => controller.setSelectedGroup(
                    controller.selectedGroup == g ? '' : g,
                  ),
                );
              }).toList(),
            ),
          ),
        ],

        // 5. Loại hình
        if (bizTypes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _CollapsibleFilterSection(
            title: 'LOẠI HÌNH (${bizTypes.length})',
            collapsible: isDrawer,
            initiallyExpanded:
                !isDrawer || controller.selectedBusinessType.isNotEmpty,
            activeSummary: controller.selectedBusinessType.isNotEmpty
                ? controller.selectedBusinessType
                : null,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: bizTypes.map((String bt) {
                return AutoTestChip(
                  label: bt,
                  selected: controller.selectedBusinessType == bt,
                  color: AutoTestColors.teal,
                  compact: true,
                  onTap: () => controller.setSelectedBusinessType(
                    controller.selectedBusinessType == bt ? '' : bt,
                  ),
                );
              }).toList(),
            ),
          ),
        ],

        // 6. Mã Tester
        if (testers.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _CollapsibleFilterSection(
            title: 'MÃ TESTER (${testers.length})',
            collapsible: isDrawer,
            initiallyExpanded:
                !isDrawer || controller.selectedTesterCode.isNotEmpty,
            activeSummary: controller.selectedTesterCode.isNotEmpty
                ? '@${controller.selectedTesterCode}'
                : null,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: testers.map((String tc) {
                return AutoTestChip(
                  label: '@$tc',
                  selected: controller.selectedTesterCode == tc,
                  color: AutoTestColors.warning,
                  compact: true,
                  onTap: () => controller.setSelectedTesterCode(
                    controller.selectedTesterCode == tc ? '' : tc,
                  ),
                );
              }).toList(),
            ),
          ),
        ],

        // 7. Môi trường (82 / UAT / PROD)
        if (envs.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _CollapsibleFilterSection(
            title: 'MÔI TRƯỜNG (${envs.length})',
            collapsible: isDrawer,
            initiallyExpanded:
                !isDrawer || controller.selectedEnvironment.isNotEmpty,
            activeSummary: controller.selectedEnvironment.isNotEmpty
                ? controller.selectedEnvironment
                : null,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: envs.map((String env) {
                return AutoTestChip(
                  label: env,
                  selected: controller.selectedEnvironment == env,
                  color: AutoTestColors.teal,
                  compact: true,
                  onTap: () => controller.setSelectedEnvironment(
                    controller.selectedEnvironment == env ? '' : env,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );

    // Shared right-hand panel (docked sidebar on tablet, slide-over drawer on phone)
    final double panelWidth = isDrawer
        ? (MediaQuery.sizeOf(context).width * 0.82).clamp(260.0, 320.0)
        : 286.0;

    return Container(
      width: panelWidth,
      decoration: const BoxDecoration(
        color: AutoTestColors.surface,
        border: Border(
          left: BorderSide(color: AutoTestColors.divider, width: 0.5),
        ),
      ),
      child: SafeArea(
        left: false,
        top: isDrawer,
        bottom: isDrawer,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
              child: Row(
                children: <Widget>[
                  const Icon(
                    CupertinoIcons.slider_horizontal_3,
                    size: 16,
                    color: AutoTestColors.primary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Text(
                          'Bộ lọc',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.ink,
                            letterSpacing: -0.25,
                          ),
                        ),
                        if (isDrawer)
                          Text(
                            'Hiện ${controller.filteredCases.length}/${controller.allCases.length} case',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AutoTestColors.inkMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (activeCount > 0)
                    AutoTestButton(
                      label: 'Đặt lại ($activeCount)',
                      variant: AutoTestButtonVariant.plain,
                      size: AutoTestButtonSize.compact,
                      color: AutoTestColors.danger,
                      onPressed: controller.resetAllFilters,
                    ),
                  if (isDrawer) ...<Widget>[
                    const SizedBox(width: 4),
                    AutoTestIconButton(
                      icon: CupertinoIcons.xmark,
                      size: 28,
                      iconSize: 13.5,
                      color: AutoTestColors.inkSecondary,
                      backgroundColor: AutoTestColors.fillTertiary,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(
              height: 0.5,
              thickness: 0.5,
              color: AutoTestColors.divider,
            ),
            Expanded(child: body),
            if (isDrawer) ...<Widget>[
              const Divider(
                height: 0.5,
                thickness: 0.5,
                color: AutoTestColors.divider,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: AutoTestButton(
                  label: 'Xem ${controller.filteredCases.length} case',
                  variant: AutoTestButtonVariant.primary,
                  size: AutoTestButtonSize.large,
                  expanded: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Strips noisy `· branch_name` suffixes from group labels so feature chips
  /// stay crisp and readable.
  static String _cleanFeatureLabel(String rawGroup) {
    final String noBranch = rawGroup.split('·').first.trim();
    if (noBranch.contains('/')) {
      return noBranch.split('/').last.trim();
    }
    return noBranch.isNotEmpty ? noBranch : rawGroup;
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AutoTestColors.inkMuted,
        letterSpacing: 0.4,
      ),
    );
  }
}

/// Accordion filter section used in the Phone Drawer so long chip lists
/// (Features, Business Types, Testers) stay tidy until needed.
class _CollapsibleFilterSection extends StatefulWidget {
  const _CollapsibleFilterSection({
    required this.title,
    required this.collapsible,
    required this.initiallyExpanded,
    required this.child,
    this.activeSummary,
  });

  final String title;
  final bool collapsible;
  final bool initiallyExpanded;
  final String? activeSummary;
  final Widget child;

  @override
  State<_CollapsibleFilterSection> createState() =>
      _CollapsibleFilterSectionState();
}

class _CollapsibleFilterSectionState extends State<_CollapsibleFilterSection> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  void didUpdateWidget(covariant _CollapsibleFilterSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Auto-expand when parent flips `initiallyExpanded` from false -> true
    // (e.g. user selects a Squad and Feature list narrows to that Squad).
    if (!oldWidget.initiallyExpanded && widget.initiallyExpanded) {
      _expanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.collapsible) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SectionLabel(widget.title),
          const SizedBox(height: 8),
          widget.child,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                Expanded(child: _SectionLabel(widget.title)),
                if (!_expanded && widget.activeSummary != null) ...<Widget>[
                  Flexible(
                    child: Text(
                      widget.activeSummary!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Icon(
                  _expanded
                      ? CupertinoIcons.chevron_up
                      : CupertinoIcons.chevron_down,
                  size: 13,
                  color: AutoTestColors.inkMuted,
                ),
              ],
            ),
          ),
        ),
        if (_expanded) ...<Widget>[
          const SizedBox(height: 6),
          widget.child,
        ],
      ],
    );
  }
}

class _StatusOptionRow extends StatelessWidget {
  const _StatusOptionRow({
    required this.label,
    required this.count,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.12)
              : AutoTestColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(AutoTestRadii.sm),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: selected ? color : AutoTestColors.inkPlaceholder,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? color : AutoTestColors.ink,
                ),
              ),
            ),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? color : AutoTestColors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickSwitchRow extends StatelessWidget {
  const _QuickSwitchRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AutoTestRadii.sm),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 15, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AutoTestColors.ink,
              ),
            ),
          ),
          Transform.scale(
            scale: 0.78,
            child: CupertinoSwitch(
              value: value,
              activeTrackColor: iconColor,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
