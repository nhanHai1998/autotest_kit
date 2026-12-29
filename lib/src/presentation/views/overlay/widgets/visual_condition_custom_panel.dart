import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// Lets QA create a placeholder `NẾU` condition on the spot from ANY screen
/// (reverse flow: Tester didn't visit Settings beforehand). During interactive
/// Replay, if the variable wasn't captured yet, the runner asks QA 1 tap
/// (`BẬT` / `TẮT`) and remembers the answer for the rest of the run.
class VisualConditionCustomPanel extends StatefulWidget {
  const VisualConditionCustomPanel({
    super.key,
    required this.onCreateClause,
  });

  final ValueChanged<ConditionClauseDraft> onCreateClause;

  @override
  State<VisualConditionCustomPanel> createState() =>
      _VisualConditionCustomPanelState();
}

class _VisualConditionCustomPanelState
    extends State<VisualConditionCustomPanel> {
  final TextEditingController _nameCtrl = TextEditingController();
  bool _expectOn = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final String raw = _nameCtrl.text.trim();
    if (raw.isEmpty) return;
    final String safeKey = raw.replaceAll(RegExp(r'\s+'), '_');
    widget.onCreateClause(
      ConditionClauseDraft(
        leftExpr: safeKey,
        operator: '==',
        rightValue: _expectOn ? 'ON' : 'OFF',
      ),
    );
    _nameCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Tạo điều kiện đặt chỗ (chưa cần vào Màn Cấu hình trước):',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _nameCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: autoTestInputDecoration(
              label: 'Tên điều kiện',
              hint: 'VD: bat_chiet_khau_mon hoặc quyen_sua_gia',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AutoTestChip(
                label: 'Đang BẬT',
                icon: CupertinoIcons.checkmark_circle_fill,
                selected: _expectOn,
                color: AutoTestColors.success,
                compact: true,
                onTap: () => setState(() => _expectOn = true),
              ),
              AutoTestChip(
                label: 'Đang TẮT',
                icon: CupertinoIcons.circle,
                selected: !_expectOn,
                color: AutoTestColors.warning,
                compact: true,
                onTap: () => setState(() => _expectOn = false),
              ),
              AutoTestButton(
                label: 'Thêm',
                icon: CupertinoIcons.plus,
                variant: AutoTestButtonVariant.primary,
                size: AutoTestButtonSize.compact,
                pill: true,
                onPressed: _submit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
