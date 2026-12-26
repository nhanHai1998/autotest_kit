part of 'assert_rule_sheet.dart';

extension _AssertRuleConditionSection on _AssertRuleSheetState {
  ConditionEvaluationResult? _evaluateCondition() {
    final String cond = _whenCtrl.text.trim();
    if (cond.isEmpty) return null;
    return StepConditionEvaluator.evaluate(
      condition: cond,
      variables: widget.availableVariables,
      apiEntries: widget.apiEntries,
    );
  }

  List<RecordedApiEntryModel> _recentJsonApis() {
    final Set<String> seenPaths = <String>{};
    final List<RecordedApiEntryModel> out = <RecordedApiEntryModel>[];
    for (final RecordedApiEntryModel e in widget.apiEntries) {
      if (e.responseBodyJson.trim().isEmpty) continue;
      if (seenPaths.add(e.path)) {
        out.add(e);
        if (out.length >= 6) break;
      }
    }
    return out;
  }

  Widget _buildConditionSection(ConditionEvaluationResult? condEval) {
    final bool hasCond = _whenCtrl.text.trim().isNotEmpty;
    final List<RecordedApiEntryModel> apis = _recentJsonApis();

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
            onTap: () => _setState(() => _showConditionEditor = !_showConditionEditor),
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
                    hasCond
                        ? 'Điều kiện: ${_whenCtrl.text.trim()}'
                        : '🔀 Chỉ kiểm tra khi... (NẾU từ màn khác / API)',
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
                    onTap: () => _setState(() {
                      _whenCtrl.clear();
                      _selectedApiForCond = null;
                    }),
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
            TextField(
              controller: _whenCtrl,
              onChanged: (_) => _setState(() {}),
              decoration: autoTestInputDecoration(
                label: 'Biểu thức điều kiện (hỗ trợ &&)',
                hint: 'VD: cfg_vat == ON hoặc api(/config).data.vat == true',
                prefixIcon: Icons.filter_alt_outlined,
              ),
            ),
            if (widget.availableVariables.isNotEmpty) ...<Widget>[
              const SizedBox(height: 7),
              const Text(
                'Biến trạng thái đã nhớ (xuyên màn / qua Logout):',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.inkMuted,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: widget.availableVariables.entries.map(
                  (MapEntry<String, String> e) {
                    return ActionChip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: AutoTestColors.surface,
                      label: Text(
                        '${e.key} == ${e.value}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.primary,
                        ),
                      ),
                      onPressed: () {
                        _whenCtrl.text = '${e.key} == ${e.value}';
                        _setState(() {});
                      },
                    );
                  },
                ).toList(),
              ),
            ],
            if (apis.isNotEmpty) ...<Widget>[
              const SizedBox(height: 7),
              const Text(
                'Hoặc bắt điều kiện từ API vừa gọi:',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.inkMuted,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: apis.map((RecordedApiEntryModel api) {
                  final bool picked = _selectedApiForCond?.seq == api.seq;
                  return ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    selected: picked,
                    selectedColor: AutoTestColors.violetSoft,
                    label: Text(
                      api.path,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight:
                            picked ? FontWeight.w700 : FontWeight.w500,
                        color: picked
                            ? AutoTestColors.violet
                            : AutoTestColors.inkSecondary,
                      ),
                    ),
                    onSelected: (_) => _setState(() {
                      _selectedApiForCond = picked ? null : api;
                    }),
                  );
                }).toList(),
              ),
              if (_selectedApiForCond != null) ...<Widget>[
                const SizedBox(height: 6),
                _buildApiFieldChips(_selectedApiForCond!),
              ],
            ],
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

  Widget _buildApiFieldChips(RecordedApiEntryModel api) {
    final List<({String path, String value, bool isList})> fields =
        StepConditionEvaluator.extractApiFields(api, maxFields: 14);
    if (fields.isEmpty) {
      return const Text(
        'API này không có trường JSON đơn giản để gợi ý (bạn có thể gõ tay).',
        style: TextStyle(fontSize: 10.5, color: AutoTestColors.inkMuted),
      );
    }
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: fields.map((({String path, String value, bool isList}) f) {
        final String expr = f.isList
            ? 'api(${api.path}).${f.path} contains ${f.value.split(',').first.trim()}'
            : 'api(${api.path}).${f.path} == ${f.value}';
        return ActionChip(
          visualDensity: VisualDensity.compact,
          backgroundColor: AutoTestColors.violetSoft,
          label: Text(
            '${f.path}: ${f.value}',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AutoTestColors.violet,
            ),
          ),
          onPressed: () {
            _whenCtrl.text = expr;
            _setState(() {});
          },
        );
      }).toList(),
    );
  }
}
