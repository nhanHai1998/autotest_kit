import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// Chip picker for remembered cross-screen UI variables (`ON`/`OFF` or values).
class VisualConditionVariablePicker extends StatelessWidget {
  const VisualConditionVariablePicker({
    super.key,
    required this.variables,
    required this.onPickClause,
  });

  final Map<String, String> variables;
  final ValueChanged<ConditionClauseDraft> onPickClause;

  @override
  Widget build(BuildContext context) {
    if (variables.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AutoTestColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AutoTestColors.border),
        ),
        child: const Text(
          'Chưa có biến nào. Ở màn Cấu hình/Phân quyền, bấm 🛡 Kiểm tra → chạm công tắc → chọn "Nhớ trạng thái (ON/OFF)".',
          style: TextStyle(fontSize: 11, color: AutoTestColors.inkMuted),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AutoTestColors.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Wrap(
        spacing: 5,
        runSpacing: 5,
        children: variables.entries.map((MapEntry<String, String> e) {
          final bool isOn = e.value.toUpperCase() == 'ON';
          final bool isOff = e.value.toUpperCase() == 'OFF';
          final String label = isOn
              ? '${e.key}: 🟢 BẬT'
              : (isOff ? '${e.key}: ⚪ TẮT' : '${e.key} = ${e.value}');
          return ActionChip(
            visualDensity: VisualDensity.compact,
            backgroundColor: AutoTestColors.primarySoft,
            label: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AutoTestColors.primary,
              ),
            ),
            onPressed: () => onPickClause(
              ConditionClauseDraft(
                leftExpr: e.key,
                operator: '==',
                rightValue: e.value,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
