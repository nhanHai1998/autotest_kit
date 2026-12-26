part of 'assert_rule_sheet.dart';

extension _AssertRuleFormulaHelpers on _AssertRuleSheetState {
  Widget _buildFormulaHelpers() {
    final String rawExpr = _expectedCtrl.text.trim();
    final String expr = AssertRuleEvaluator.expandDynamicReferences(
      raw: rawExpr,
      variables: widget.availableVariables,
      apiEntries: widget.apiEntries,
    );
    final double? liveActual = FormulaEvaluator.extractNumber(_capturedText);
    final double? evaluated = expr.isNotEmpty
        ? FormulaEvaluator.evaluate(
            expression: expr,
            variables: widget.availableVariables,
          )
        : null;
    final bool hasPreview = evaluated != null;
    final bool previewMatch = hasPreview &&
        liveActual != null &&
        (evaluated - liveActual).abs() <= 0.01;

    String fmt(double v) =>
        v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AutoTestColors.violet,
              backgroundColor: AutoTestColors.violetSoft,
              side: BorderSide(
                color: AutoTestColors.violet.withValues(alpha: 0.4),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              padding: const EdgeInsets.symmetric(vertical: 9),
            ),
            onPressed: () {
              Navigator.of(context).pop(
                const AssertRuleSelection(
                  rule: AssertRuleType.formula,
                  expectedValue: '',
                  startVisualFormula: true,
                ),
              );
            },
            icon: const Icon(Icons.touch_app_rounded, size: 17),
            label: const Text(
              '🧮 Ghép công thức kiểu Excel (chạm từng ô trên màn)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (widget.availableVariables.isNotEmpty) ...<Widget>[
          const Text(
            'Biến đã nhớ (chạm để chèn):',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.inkMuted,
            ),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: widget.availableVariables.entries
                .map(
                  (MapEntry<String, String> e) => ActionChip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: AutoTestColors.primarySoft,
                    label: Text(
                      '${e.key} = ${e.value}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AutoTestColors.primary,
                      ),
                    ),
                    onPressed: () => _insertToken(e.key),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 7),
        ],
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: _AssertRuleSheetState._operators
              .map(
                (String op) => ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    op,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => _insertToken(op),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        const Text(
          'Mẫu công thức gợi ý (chạm để điền nhanh):',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AutoTestColors.inkMuted,
          ),
        ),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 5,
          children: _AssertRuleSheetState._formulaTemplates
              .map(
                (({String expr, String label}) tpl) => ActionChip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: AutoTestColors.violetSoft,
                  label: Text(
                    '${tpl.expr} (${tpl.label})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.violet,
                    ),
                  ),
                  onPressed: () {
                    _expectedCtrl.text = tpl.expr;
                    _setState(() {});
                  },
                ),
              )
              .toList(),
        ),
        if (hasPreview) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: previewMatch
                  ? AutoTestColors.successSoft
                  : AutoTestColors.warningSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              liveActual == null
                  ? '📊 Tạm tính: $expr = ${fmt(evaluated)}'
                  : previewMatch
                      ? '✅ Khớp số đang hiện! ($expr = ${fmt(evaluated)})'
                      : '⚠ Tạm tính: $expr = ${fmt(evaluated)} (màn đang hiện ${fmt(liveActual)})',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: previewMatch
                    ? AutoTestColors.success
                    : AutoTestColors.warning,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
