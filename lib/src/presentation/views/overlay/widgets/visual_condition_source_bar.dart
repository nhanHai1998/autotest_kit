import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Active source picker tab in [VisualConditionBuilder].
enum VisualConditionSourceTab { none, config, screenUi, custom, variable, api }

/// Wrap bar of iOS source chips (`Cấu hình & Quyền`, `Tự tạo mới`,
/// `Biến đã nhớ`, `API vừa gọi`) to append a new visual condition row.
class VisualConditionSourceBar extends StatelessWidget {
  const VisualConditionSourceBar({
    super.key,
    required this.activeTab,
    required this.configCount,
    required this.variableCount,
    required this.onToggleTab,
  });

  final VisualConditionSourceTab activeTab;
  final int configCount;
  final int variableCount;
  final ValueChanged<VisualConditionSourceTab> onToggleTab;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        if (configCount > 0)
          AutoTestChip(
            label: 'Cấu hình & Quyền ($configCount)',
            icon: CupertinoIcons.slider_horizontal_3,
            selected: activeTab == VisualConditionSourceTab.config,
            color: AutoTestColors.success,
            compact: true,
            onTap: () => onToggleTab(VisualConditionSourceTab.config),
          ),
        AutoTestChip(
          label: 'Nút đang hiện / bị ẩn',
          icon: CupertinoIcons.eye_fill,
          selected: activeTab == VisualConditionSourceTab.screenUi,
          color: AutoTestColors.teal,
          compact: true,
          onTap: () => onToggleTab(VisualConditionSourceTab.screenUi),
        ),
        AutoTestChip(
          label: 'Tự tạo mới',
          icon: CupertinoIcons.plus_circle_fill,
          selected: activeTab == VisualConditionSourceTab.custom,
          color: AutoTestColors.warning,
          compact: true,
          onTap: () => onToggleTab(VisualConditionSourceTab.custom),
        ),
        AutoTestChip(
          label: 'Biến đã nhớ ($variableCount)',
          icon: CupertinoIcons.bookmark_fill,
          selected: activeTab == VisualConditionSourceTab.variable,
          color: AutoTestColors.primary,
          compact: true,
          onTap: () => onToggleTab(VisualConditionSourceTab.variable),
        ),
        AutoTestChip(
          label: 'API vừa gọi',
          icon: CupertinoIcons.globe,
          selected: activeTab == VisualConditionSourceTab.api,
          color: AutoTestColors.violet,
          compact: true,
          onTap: () => onToggleTab(VisualConditionSourceTab.api),
        ),
      ],
    );
  }
}
