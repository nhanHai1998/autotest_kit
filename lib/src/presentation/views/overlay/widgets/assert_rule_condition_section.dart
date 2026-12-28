part of 'assert_rule_sheet.dart';

extension _AssertRuleConditionSection on _AssertRuleSheetState {
  ConditionEvaluationResult? _evaluateCondition() {
    final String cond = _whenCtrl.text.trim();
    if (cond.isEmpty) return null;
    final Map<String, String> mergedVars = <String, String>{
      ...AutoTestKit.resolveAppConfigVariables(),
      ...widget.availableVariables,
    };
    return StepConditionEvaluator.evaluate(
      condition: cond,
      variables: mergedVars,
      apiEntries: widget.apiEntries,
    );
  }

  String _headerSummaryText() {
    final String raw = _whenCtrl.text.trim();
    if (raw.isEmpty) {
      return '🔀 Chỉ kiểm tra khi... (NẾU từ màn khác / API)';
    }
    final ({
      List<ConditionClauseDraft> clauses,
      bool useOr,
      bool isComplex,
    }) parsed = ConditionExpressionBuilder.parse(raw);
    if (!parsed.isComplex && parsed.clauses.isNotEmpty) {
      final String joiner = parsed.useOr ? ' HOẶC ' : ' VÀ ';
      final String brief = parsed.clauses
          .map((ConditionClauseDraft c) => c.toVietnamesePhrase())
          .join(joiner);
      return 'NẾU $brief';
    }
    return 'NẾU: $raw';
  }

  Widget _buildConditionSection(ConditionEvaluationResult? condEval) {
    final bool hasCond = _whenCtrl.text.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: hasCond
            ? AutoTestColors.primarySoft.withValues(alpha: 0.65)
            : AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasCond
              ? AutoTestColors.primary.withValues(alpha: 0.35)
              : AutoTestColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () =>
                _setState(() => _showConditionEditor = !_showConditionEditor),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.alt_route_rounded,
                  size: 16,
                  color: AutoTestColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _headerSummaryText(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.primary,
                    ),
                  ),
                ),
                if (hasCond)
                  InkWell(
                    onTap: () => _setState(() => _whenCtrl.clear()),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: AutoTestColors.inkMuted,
                      ),
                    ),
                  ),
                Icon(
                  _showConditionEditor
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: AutoTestColors.inkMuted,
                ),
              ],
            ),
          ),
          if (_showConditionEditor) ...<Widget>[
            const SizedBox(height: 8),
            VisualConditionBuilder(
              controller: _whenCtrl,
              availableVariables: widget.availableVariables,
              apiEntries: widget.apiEntries,
              onChanged: () => _setState(() {}),
            ),
          ],
          if (condEval != null) ...<Widget>[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: condEval.matched
                    ? AutoTestColors.successSoft
                    : AutoTestColors.warningSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                condEval.matched
                    ? '🟢 Điều kiện ĐÚNG: ${condEval.summary}'
                    : '⏭ Chưa thỏa điều kiện (sẽ bỏ qua): ${condEval.summary}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: condEval.matched
                      ? AutoTestColors.success
                      : AutoTestColors.warning,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
