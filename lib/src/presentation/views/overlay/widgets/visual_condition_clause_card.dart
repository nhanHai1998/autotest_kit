import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// Renders a single No-Code `NẾU` condition card with a friendly Vietnamese
/// subject label, operator dropdown, and either ON/OFF toggle pills or a
/// compact value field.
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
    (op: '==', label: 'Bằng (=)'),
    (op: '!=', label: 'Khác (≠)'),
    (op: 'contains', label: 'Có chứa'),
    (op: '!contains', label: 'Không chứa'),
    (op: '>', label: 'Lớn hơn (>)'),
    (op: '>=', label: 'Lớn hơn / bằng (≥)'),
    (op: '<', label: 'Nhỏ hơn (<)'),
    (op: '<=', label: 'Nhỏ hơn / bằng (≤)'),
  ];

  @override
  Widget build(BuildContext context) {
    final bool isBoolToggle =
        clause.isBooleanLike && (clause.operator == '==' || clause.operator == '!=');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AutoTestColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AutoTestColors.primarySoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AutoTestColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  clause.friendlyLeftLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.ink,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: AutoTestColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: AutoTestColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AutoTestColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _operatorChoices
                            .any((({String op, String label}) e) =>
                                e.op == clause.operator)
                        ? clause.operator
                        : '==',
                    isDense: true,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.ink,
                    ),
                    items: _operatorChoices
                        .map(
                          (({String op, String label}) e) =>
                              DropdownMenuItem<String>(
                            value: e.op,
                            child: Text(e.label),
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
              const SizedBox(width: 6),
              Expanded(
                child: isBoolToggle
                    ? _buildBooleanToggle()
                    : _buildValueInput(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBooleanToggle() {
    final bool isOn = clause.isBooleanOn;
    return Row(
      children: <Widget>[
        Expanded(
          child: ChoiceChip(
            visualDensity: VisualDensity.compact,
            selected: isOn,
            selectedColor: AutoTestColors.successSoft,
            label: Text(
              '🟢 BẬT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isOn
                    ? AutoTestColors.success
                    : AutoTestColors.inkSecondary,
              ),
            ),
            onSelected: (_) => onChanged(
              clause.copyWith(rightValue: clause.toggledBooleanValue(on: true)),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: ChoiceChip(
            visualDensity: VisualDensity.compact,
            selected: !isOn,
            selectedColor: AutoTestColors.warningSoft,
            label: Text(
              '⚪ TẮT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: !isOn
                    ? AutoTestColors.warning
                    : AutoTestColors.inkSecondary,
              ),
            ),
            onSelected: (_) => onChanged(
              clause.copyWith(
                rightValue: clause.toggledBooleanValue(on: false),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildValueInput() {
    return TextFormField(
      key: ValueKey<String>('${clause.leftExpr}_${clause.operator}_$index'),
      initialValue: clause.rightValue,
      onChanged: (String v) => onChanged(clause.copyWith(rightValue: v)),
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        hintText: 'Giá trị...',
        hintStyle: const TextStyle(
          fontSize: 11,
          color: AutoTestColors.inkMuted,
        ),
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
    );
  }
}
