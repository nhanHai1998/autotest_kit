import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Active source picker tab in [VisualConditionBuilder].
enum VisualConditionSourceTab { none, config, custom, variable, api }

/// Wrap bar of source buttons (`Cấu hình & Quyền`, `Tự tạo mới`,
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
          _buildChip(
            tab: VisualConditionSourceTab.config,
            icon: Icons.settings_suggest_rounded,
            label: 'Cấu hình & Quyền ($configCount)',
            color: AutoTestColors.success,
            softColor: AutoTestColors.successSoft,
          ),
        _buildChip(
          tab: VisualConditionSourceTab.custom,
          icon: Icons.edit_note_rounded,
          label: 'Tự tạo mới',
          color: AutoTestColors.warning,
          softColor: AutoTestColors.warningSoft,
        ),
        _buildChip(
          tab: VisualConditionSourceTab.variable,
          icon: Icons.bookmark_add_outlined,
          label: 'Biến đã nhớ ($variableCount)',
          color: AutoTestColors.primary,
          softColor: AutoTestColors.primarySoft,
        ),
        _buildChip(
          tab: VisualConditionSourceTab.api,
          icon: Icons.http_rounded,
          label: 'API vừa gọi',
          color: AutoTestColors.violet,
          softColor: AutoTestColors.violetSoft,
        ),
      ],
    );
  }

  Widget _buildChip({
    required VisualConditionSourceTab tab,
    required IconData icon,
    required String label,
    required Color color,
    required Color softColor,
  }) {
    final bool selected = activeTab == tab;
    return ActionChip(
      visualDensity: VisualDensity.compact,
      backgroundColor: selected ? softColor : AutoTestColors.surface,
      avatar: Icon(icon, size: 15, color: color),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
      onPressed: () => onToggleTab(tab),
    );
  }
}
