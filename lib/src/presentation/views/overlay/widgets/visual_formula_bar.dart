import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';

/// One token inside the Excel-style tap-to-build visual formula bar:
/// either a tapped UI cell (`v1`, `v2`, ...), an arithmetic operator, or a
/// quick numeric constant (`1`, `100`).
class VisualFormulaToken {
  const VisualFormulaToken({
    required this.exprToken,
    required this.displayLabel,
    this.cellItem,
    this.varName = '',
  });

  final String exprToken;
  final String displayLabel;
  final VisualKeyItem? cellItem;
  final String varName;

  bool get isCell => cellItem != null && varName.isNotEmpty;
}

/// Sleek floating Excel-style formula builder rendered over the app screen
/// while QA taps individual UI cells (`v1`, `v2`, ...) and operators to build
/// any `assertFormula` rule without typing variable names manually.
class VisualFormulaBar extends StatelessWidget {
  const VisualFormulaBar({
    super.key,
    required this.targetLabel,
    required this.targetValue,
    required this.tokens,
    required this.onInsertOperator,
    required this.onBackspace,
    required this.onCancel,
    required this.onSave,
  });

  final String targetLabel;
  final String targetValue;
  final List<VisualFormulaToken> tokens;
  final ValueChanged<String> onInsertOperator;
  final VoidCallback onBackspace;
  final VoidCallback onCancel;
  final ValueChanged<String> onSave;

  static const List<({String label, String token})> _quickButtons =
      <({String label, String token})>[
    (label: '+', token: '+'),
    (label: '−', token: '-'),
    (label: '×', token: '*'),
    (label: '÷', token: '/'),
    (label: '(', token: '('),
    (label: ')', token: ')'),
    (label: '1', token: '1'),
    (label: '100', token: '100'),
  ];

  @override
  Widget build(BuildContext context) {
    final String expression =
        tokens.map((VisualFormulaToken t) => t.exprToken).join(' ');
    final Map<String, String> vars = <String, String>{
      for (final VisualFormulaToken t in tokens)
        if (t.isCell) t.varName: t.cellItem!.displayText,
    };
    final double? actualNum = FormulaEvaluator.extractNumber(targetValue);
    final double? computedNum = expression.isNotEmpty
        ? FormulaEvaluator.evaluate(expression: expression, variables: vars)
        : null;
    final bool isMatch = computedNum != null &&
        actualNum != null &&
        (computedNum - actualNum).abs() <= 0.01;
    final bool canSave = expression.isNotEmpty && computedNum != null;
    final String invalidReason = _explainInvalid(tokens, computedNum);

    String fmt(double v) =>
        v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: AutoTestColors.darkGlass.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFBF5AF2).withValues(alpha: 0.55),
              width: 1.1,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.36),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.functions_rounded,
                    size: 16,
                    color: Color(0xFFD8B4FE),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Ghép công thức: [$targetValue] =',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: onCancel,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        CupertinoIcons.xmark,
                        size: 13,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: tokens.isEmpty
                    ? Text(
                        'Chạm từng ô trên màn hình (VD: 100.000 → − → 10.000)…',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 11.5,
                        ),
                      )
                    : Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: tokens
                            .map(
                              (VisualFormulaToken t) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: t.isCell
                                      ? const Color(0xFFBF5AF2)
                                          .withValues(alpha: 0.34)
                                      : Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  t.displayLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
              ),
              if (computedNum != null) ...<Widget>[
                const SizedBox(height: 5),
                Text(
                  actualNum == null
                      ? '📊 Kết quả công thức: ${fmt(computedNum)}'
                      : isMatch
                          ? '✅ KHỚP! ($expression = ${fmt(computedNum)})'
                          : '⚠ Tạm tính: $expression = ${fmt(computedNum)} (màn hiện ${fmt(actualNum)})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isMatch
                        ? const Color(0xFF4ADE80)
                        : const Color(0xFFFBBF24),
                  ),
                ),
              ] else if (invalidReason.isNotEmpty) ...<Widget>[
                const SizedBox(height: 5),
                Text(
                  invalidReason,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFFBBF24),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: <Widget>[
                  ..._quickButtons.map(
                    (({String label, String token}) btn) => InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => onInsertOperator(btn.token),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          btn.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: tokens.isEmpty ? null : onBackspace,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AutoTestColors.danger.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.backspace_outlined,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      minimumSize: const Size(0, 34),
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      onPressed: onCancel,
                      child: const Text(
                        'Huỷ',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      minimumSize: const Size(0, 34),
                      color: canSave
                          ? AutoTestColors.success
                          : Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                      onPressed: canSave ? () => onSave(expression) : null,
                      child: const Text(
                        '✓ Lưu công thức',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _explainInvalid(
    List<VisualFormulaToken> tokens,
    double? computedNum,
  ) {
    if (tokens.isEmpty || computedNum != null) return '';
    for (final VisualFormulaToken t in tokens) {
      if (t.isCell &&
          FormulaEvaluator.extractNumber(t.cellItem!.displayText) == null) {
        return '⚠ Ô "${t.displayLabel}" không có số — bấm ⌫ để bỏ';
      }
    }
    const Set<String> ops = <String>{'+', '-', '*', '/'};
    for (var i = 0; i < tokens.length - 1; i++) {
      final String a = tokens[i].exprToken;
      final String b = tokens[i + 1].exprToken;
      final bool aIsVal = !ops.contains(a) && a != '(';
      final bool bIsVal = !ops.contains(b) && b != ')';
      if (aIsVal && bIsVal) {
        return '⚠ Thiếu phép tính (+ − × ÷) giữa 2 ô';
      }
    }
    final String last = tokens.last.exprToken;
    if (ops.contains(last) || last == '(') {
      return '⚠ Công thức chưa xong — chạm thêm ô hoặc số';
    }
    return '⚠ Công thức chưa hợp lệ (thiếu ngoặc hoặc chia cho 0)';
  }
}
