import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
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
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AutoTestColors.warning.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Tạo điều kiện đặt chỗ (chưa cần vào Màn Cấu hình trước):',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AutoTestColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _nameCtrl,
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'VD: bat_chiet_khau_mon hoặc quyen_sua_gia',
              hintStyle: const TextStyle(
                fontSize: 11,
                color: AutoTestColors.inkMuted,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              filled: true,
              fillColor: AutoTestColors.surfaceSubtle,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AutoTestColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AutoTestColors.border),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              ChoiceChip(
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selected: _expectOn,
                selectedColor: AutoTestColors.successSoft,
                label: Text(
                  '🟢 Đang BẬT',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _expectOn
                        ? AutoTestColors.success
                        : AutoTestColors.inkSecondary,
                  ),
                ),
                onSelected: (_) => setState(() => _expectOn = true),
              ),
              ChoiceChip(
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selected: !_expectOn,
                selectedColor: AutoTestColors.warningSoft,
                label: Text(
                  '⚪ Đang TẮT',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: !_expectOn
                        ? AutoTestColors.warning
                        : AutoTestColors.inkSecondary,
                  ),
                ),
                onSelected: (_) => setState(() => _expectOn = false),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onPressed: _submit,
                child: const Text(
                  '+ Thêm',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
