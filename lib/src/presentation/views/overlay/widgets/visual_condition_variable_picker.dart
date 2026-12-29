import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// iOS chip picker for remembered cross-screen UI variables (`ON`/`OFF` or values).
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
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AutoTestColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(AutoTestRadii.md),
        ),
        child: const Text(
          'Chưa có biến nào. Ở màn Cấu hình/Phân quyền, bấm Kiểm tra → chạm công tắc → chọn "Nhớ trạng thái (ON/OFF)".',
          style: TextStyle(
            fontSize: 11.5,
            color: AutoTestColors.inkMuted,
            height: 1.35,
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
      ),
      child: Wrap(
        spacing: 5,
        runSpacing: 5,
        children: variables.entries.map((MapEntry<String, String> e) {
          final bool isOn = e.value.toUpperCase() == 'ON';
          final bool isOff = e.value.toUpperCase() == 'OFF';
          final String label = isOn
              ? '${e.key}: BẬT'
              : (isOff ? '${e.key}: TẮT' : '${e.key} = ${e.value}');
          return AutoTestChip(
            label: label,
            selected: isOn,
            color: AutoTestColors.primary,
            compact: true,
            onTap: () => onPickClause(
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
