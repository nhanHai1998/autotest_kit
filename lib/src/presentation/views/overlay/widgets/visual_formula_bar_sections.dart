part of 'visual_formula_bar.dart';

class _VisualFormulaKeypad extends StatelessWidget {
  const _VisualFormulaKeypad({
    required this.quickButtons,
    required this.hasTokens,
    required this.onInsertOperator,
    required this.onBackspace,
  });

  final List<({String label, String token})> quickButtons;
  final bool hasTokens;
  final ValueChanged<String> onInsertOperator;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: <Widget>[
        ...quickButtons.map(
          (({String label, String token}) btn) => InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onInsertOperator(btn.token),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
          onTap: hasTokens ? onBackspace : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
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
    );
  }
}

class _VisualFormulaActionRow extends StatelessWidget {
  const _VisualFormulaActionRow({
    required this.canSave,
    required this.onCancel,
    required this.onSave,
  });

  final bool canSave;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Row(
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
            onPressed: canSave ? onSave : null,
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
    );
  }
}

String _explainInvalidFormula(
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
