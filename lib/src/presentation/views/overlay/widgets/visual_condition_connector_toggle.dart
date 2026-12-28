import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Compact 2-way toggle (`VÀ` vs `HOẶC`) shown when 2+ visual conditions exist.
class VisualConditionConnectorToggle extends StatelessWidget {
  const VisualConditionConnectorToggle({
    super.key,
    required this.useOr,
    required this.onChanged,
  });

  final bool useOr;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _buildOption(
            label: 'VÀ (đúng tất cả)',
            selected: !useOr,
            activeBg: AutoTestColors.primarySoft,
            activeFg: AutoTestColors.primary,
            onTap: () => onChanged(false),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _buildOption(
            label: 'HOẶC (đúng 1 cái)',
            selected: useOr,
            activeBg: AutoTestColors.violetSoft,
            activeFg: AutoTestColors.violet,
            onTap: () => onChanged(true),
          ),
        ),
      ],
    );
  }

  Widget _buildOption({
    required String label,
    required bool selected,
    required Color activeBg,
    required Color activeFg,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? activeBg : AutoTestColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? activeFg : AutoTestColors.border,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: selected ? activeFg : AutoTestColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
