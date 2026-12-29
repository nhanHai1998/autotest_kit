import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/controllers/saved_cases_controller.dart';

/// Filter segmented control + search box + quick "Chọn lỗi" button for
/// `SavedCasesPage`.
class SavedCasesFilterBar extends StatelessWidget {
  const SavedCasesFilterBar({
    super.key,
    required this.filter,
    required this.totalCount,
    required this.gitCount,
    required this.failedCount,
    required this.passedCount,
    required this.groups,
    required this.selectedGroup,
    required this.onFilterChanged,
    required this.onGroupChanged,
    required this.onSearchChanged,
    required this.onSelectOnlyFailed,
    required this.onSelectAllVisible,
    this.currentRouteCount = 0,
    this.onlyCurrentRoute = false,
    this.onToggleCurrentRoute,
    this.myCasesCount = 0,
    this.currentTesterCode = '',
    this.onlyMine = false,
    this.onToggleOnlyMine,
    this.businessTypes = const <String>[],
    this.selectedBusinessType = '',
    this.onBusinessTypeChanged,
    this.squads = const <String>[],
    this.selectedSquad = '',
    this.onSquadChanged,
    this.testerCodes = const <String>[],
    this.selectedTesterCode = '',
    this.onTesterCodeChanged,
  });

  final SavedCaseFilter filter;
  final int totalCount;
  final int gitCount;
  final int failedCount;
  final int passedCount;
  final List<String> groups;
  final String selectedGroup;
  final ValueChanged<SavedCaseFilter> onFilterChanged;
  final ValueChanged<String> onGroupChanged;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSelectOnlyFailed;
  final VoidCallback onSelectAllVisible;
  final int currentRouteCount;
  final bool onlyCurrentRoute;
  final VoidCallback? onToggleCurrentRoute;
  final int myCasesCount;
  final String currentTesterCode;
  final bool onlyMine;
  final VoidCallback? onToggleOnlyMine;
  final List<String> businessTypes;
  final String selectedBusinessType;
  final ValueChanged<String>? onBusinessTypeChanged;
  final List<String> squads;
  final String selectedSquad;
  final ValueChanged<String>? onSquadChanged;
  final List<String> testerCodes;
  final String selectedTesterCode;
  final ValueChanged<String>? onTesterCodeChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<SavedCaseFilter>(
            groupValue: filter,
            backgroundColor: const Color(0xFFE5E5EA),
            thumbColor: AutoTestColors.surface,
            onValueChanged: (SavedCaseFilter? v) {
              if (v != null) onFilterChanged(v);
            },
            children: <SavedCaseFilter, Widget>{
              SavedCaseFilter.all: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  'Tất cả ($totalCount)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.ink,
                  ),
                ),
              ),
              SavedCaseFilter.git: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  'Git ($gitCount)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.violet,
                  ),
                ),
              ),
              SavedCaseFilter.failed: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  'Lỗi ($failedCount)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.danger,
                  ),
                ),
              ),
              SavedCaseFilter.passed: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  'Đạt ($passedCount)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.success,
                  ),
                ),
              ),
            },
          ),
        ),
        if (groups.isNotEmpty || currentRouteCount > 0) ...<Widget>[
          const SizedBox(height: 8),
          SizedBox(
            height: 30,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                if (currentRouteCount > 0 &&
                    onToggleCurrentRoute != null) ...<Widget>[
                  _GroupFilterChip(
                    label: '📍 Màn này ($currentRouteCount)',
                    selected: onlyCurrentRoute,
                    onTap: onToggleCurrentRoute!,
                  ),
                  const SizedBox(width: 6),
                ],
                if (myCasesCount > 0 && onToggleOnlyMine != null) ...<Widget>[
                  _GroupFilterChip(
                    label: '👤 Của tôi ($myCasesCount)',
                    selected: onlyMine,
                    onTap: onToggleOnlyMine!,
                  ),
                  const SizedBox(width: 6),
                ],
                _GroupFilterChip(
                  label: 'Mọi nhóm',
                  selected: selectedGroup.isEmpty && !onlyCurrentRoute,
                  onTap: () {
                    if (onlyCurrentRoute && onToggleCurrentRoute != null) {
                      onToggleCurrentRoute!();
                    }
                    onGroupChanged('');
                  },
                ),
                ...groups.map(
                  (String g) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: _GroupFilterChip(
                      label: g,
                      selected: selectedGroup == g,
                      onTap: () => onGroupChanged(selectedGroup == g ? '' : g),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (businessTypes.isNotEmpty ||
            squads.isNotEmpty ||
            testerCodes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          SizedBox(
            height: 30,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                for (final String bt in businessTypes) ...<Widget>[
                  _GroupFilterChip(
                    label: '🏪 $bt',
                    selected: selectedBusinessType == bt,
                    onTap: () => onBusinessTypeChanged?.call(
                      selectedBusinessType == bt ? '' : bt,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                for (final String sq in squads) ...<Widget>[
                  _GroupFilterChip(
                    label: '🧩 $sq',
                    selected: selectedSquad == sq,
                    onTap: () => onSquadChanged?.call(
                      selectedSquad == sq ? '' : sq,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                for (final String tc in testerCodes) ...<Widget>[
                  _GroupFilterChip(
                    label: '@$tc',
                    selected: selectedTesterCode == tc,
                    onTap: () => onTesterCodeChanged?.call(
                      selectedTesterCode == tc ? '' : tc,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: CupertinoSearchTextField(
                placeholder: 'Tìm theo tên case, mã TC, nhóm hoặc màn hình...',
                onChanged: onSearchChanged,
              ),
            ),
            const SizedBox(width: 6),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              minimumSize: const Size(0, 34),
              color: AutoTestColors.primarySoft,
              borderRadius: BorderRadius.circular(10),
              onPressed: onSelectAllVisible,
              child: const Text(
                'Chọn hết',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AutoTestColors.primary,
                ),
              ),
            ),
            if (failedCount > 0) ...<Widget>[
              const SizedBox(width: 6),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                minimumSize: const Size(0, 34),
                color: AutoTestColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
                onPressed: onSelectOnlyFailed,
                child: const Text(
                  'Chọn lỗi',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.danger,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _GroupFilterChip extends StatelessWidget {
  const _GroupFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      minimumSize: const Size(0, 28),
      color: selected ? AutoTestColors.violet : AutoTestColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(99),
      onPressed: onTap,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: selected ? AutoTestColors.surface : AutoTestColors.inkSecondary,
        ),
      ),
    );
  }
}
