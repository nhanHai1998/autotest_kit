import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// Renders a single Apple-Shortcuts-style condition card:
/// - For ON/OFF configs/permissions: shows a clean 1-line `Đang BẬT | Đang TẮT`
///   segmented control with zero technical operator dropdowns.
/// - For numbers/text: shows plain-Vietnamese comparison selector + value input.
class VisualConditionClauseCard extends StatelessWidget {
  const VisualConditionClauseCard({
    super.key,
    required this.index,
    required this.clause,
    required this.onChanged,
    required this.onRemove,
  });

  final int index;
  final ConditionClauseDraft clause;
  final ValueChanged<ConditionClauseDraft> onChanged;
  final VoidCallback onRemove;

  static const List<({String op, String label})> _operatorChoices =
      <({String op, String label})>[
    (op: '==', label: 'Bằng'),
    (op: '!=', label: 'Khác'),
    (op: 'contains', label: 'Có chứa'),
    (op: '!contains', label: 'Không chứa'),
    (op: '>', label: 'Lớn hơn'),
    (op: '>=', label: 'Từ ... trở lên'),
    (op: '<', label: 'Nhỏ hơn'),
    (op: '<=', label: 'Tối đa'),
  ];

  @override
  Widget build(BuildContext context) {
    final bool isBoolToggle = clause.isBooleanLike &&
        (clause.operator == '==' || clause.operator == '!=');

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
          Row(
            children: <Widget>[
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: AutoTestColors.primarySoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  clause.friendlyLeftLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              AutoTestIconButton(
                icon: CupertinoIcons.xmark,
                size: 24,
                iconSize: 12,
                color: AutoTestColors.inkMuted,
                backgroundColor: AutoTestColors.fillQuaternary,
                onPressed: onRemove,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (isBoolToggle)
            _buildBooleanSegmented()
          else
            Row(
              children: <Widget>[
                Flexible(
                  flex: 5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: AutoTestColors.surface,
                      borderRadius: BorderRadius.circular(AutoTestRadii.sm),
                      border: Border.all(color: AutoTestColors.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _operatorChoices.any(
                          (({String op, String label}) e) =>
                              e.op == clause.operator,
                        )
                            ? clause.operator
                            : '==',
                        isDense: true,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.ink,
                        ),
                        items: _operatorChoices
                            .map(
                              (({String op, String label}) e) =>
                                  DropdownMenuItem<String>(
                                value: e.op,
                                child: Text(
                                  e.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (String? nextOp) {
                          if (nextOp == null) return;
                          onChanged(clause.copyWith(operator: nextOp));
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 6,
                  child: _buildValueInput(),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildBooleanSegmented() {
    final bool isOn = clause.operator == '!='
        ? !clause.isBooleanOn
        : clause.isBooleanOn;
    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<bool>(
        groupValue: isOn,
        backgroundColor: AutoTestColors.fillQuaternary,
        thumbColor: AutoTestColors.surface,
        onValueChanged: (bool? v) {
          if (v == null) return;
          onChanged(
            clause.copyWith(
              operator: '==',
              rightValue: clause.toggledBooleanValue(on: v),
            ),
          );
        },
        children: <bool, Widget>{
          true: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Đang BẬT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isOn
                    ? AutoTestColors.successDark
                    : AutoTestColors.inkSecondary,
              ),
            ),
          ),
          false: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              'Đang TẮT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: !isOn
                    ? AutoTestColors.warningDark
                    : AutoTestColors.inkSecondary,
              ),
            ),
          ),
        },
      ),
    );
  }

  Widget _buildValueInput() {
    return TextFormField(
      key: ValueKey<String>('${clause.leftExpr}_${clause.operator}_$index'),
      initialValue: clause.rightValue,
      onChanged: (String v) => onChanged(clause.copyWith(rightValue: v)),
      style: const TextStyle(fontSize: 12.5),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        hintText: 'Nhập giá trị...',
        hintStyle: const TextStyle(
          fontSize: 12,
          color: AutoTestColors.inkMuted,
        ),
        filled: true,
        fillColor: AutoTestColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AutoTestRadii.sm),
          borderSide: const BorderSide(color: AutoTestColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AutoTestRadii.sm),
          borderSide: const BorderSide(color: AutoTestColors.border),
        ),
      ),
    );
  }
}
