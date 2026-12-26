part of 'assert_rule_sheet.dart';

extension _AssertRuleSheetSections on _AssertRuleSheetState {
  String _inputLabelForRule(AssertRuleType rule) {
    switch (rule) {
      case AssertRuleType.formula:
        return 'Công thức tính đúng';
      case AssertRuleType.notEquals:
        return 'Giá trị KHÔNG được phép bằng';
      case AssertRuleType.greaterThan:
        return 'Phải lớn hơn (>)';
      case AssertRuleType.greaterOrEqual:
        return 'Phải lớn hơn hoặc bằng (>=)';
      case AssertRuleType.lessThan:
        return 'Phải nhỏ hơn (<)';
      case AssertRuleType.lessOrEqual:
        return 'Phải nhỏ hơn hoặc bằng (<=)';
      case AssertRuleType.between:
        return 'Khoảng số hợp lệ (min..max)';
      case AssertRuleType.lengthBetween:
        return 'Độ dài ký tự (VD: 10 hoặc 3..50)';
      case AssertRuleType.matchesRegex:
        return 'Mẫu định dạng hoặc Regex';
      default:
        return 'Giá trị ĐÚNG phải hiển thị';
    }
  }

  String _inputHintForRule(AssertRuleType rule) {
    switch (rule) {
      case AssertRuleType.formula:
        return 'VD: ton_dau - sl_them';
      case AssertRuleType.greaterThan:
      case AssertRuleType.greaterOrEqual:
        return 'VD: 0, 1, 10000';
      case AssertRuleType.lessThan:
      case AssertRuleType.lessOrEqual:
        return 'VD: 100, 999999';
      case AssertRuleType.between:
        return 'VD: 0..100 hoặc 1..999';
      case AssertRuleType.lengthBetween:
        return 'VD: 10 (đúng 10) hoặc 3..50';
      case AssertRuleType.matchesRegex:
        return 'Chọn mẫu bên dưới hoặc nhập Regex';
      default:
        return 'Đang hiện đúng thì khỏi cần sửa!';
    }
  }

  Widget _buildHeader(String semId) {
    final bool isTextField = widget.hit?.isTextField ?? false;
    return Row(
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: _isCaptureVar
                ? AutoTestColors.primarySoft
                : AutoTestColors.successSoft,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            _isCaptureVar
                ? Icons.bookmark_add_rounded
                : (isTextField
                    ? Icons.edit_note_rounded
                    : Icons.verified_rounded),
            color: _isCaptureVar
                ? AutoTestColors.primary
                : AutoTestColors.success,
            size: 21,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _isCaptureVar
                    ? 'Nhớ số này để tính công thức sau'
                    : (widget.isRecording
                        ? 'Kiểm tra mục này phải ĐÚNG'
                        : (isTextField
                            ? 'Validate ô nhập nhanh'
                            : 'Validate chỉ số nhanh')),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AutoTestColors.ink,
                ),
              ),
              Text(
                _isCaptureVar
                    ? 'Giá trị đang thấy: "$_capturedText" (${semId.isNotEmpty ? semId : widget.route})'
                    : 'Đang hiện: "${_capturedText.isEmpty ? '(rỗng)' : _capturedText}" · ${semId.isNotEmpty ? semId : widget.route}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AutoTestColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded, color: AutoTestColors.inkMuted),
        ),
      ],
    );
  }

  Widget _buildInputBoundaryShortcut() {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Navigator.of(context).pop(
          const AssertRuleSelection(
            rule: AssertRuleType.notEmpty,
            expectedValue: '',
            startInputBoundary: true,
          ),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AutoTestColors.violetSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AutoTestColors.violet.withValues(alpha: 0.35),
          ),
        ),
        child: const Row(
          children: <Widget>[
            Icon(Icons.science_rounded, size: 18, color: AutoTestColors.violet),
            SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '🧪 Tự động test validate ô nhập (Test biên)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.violet,
                    ),
                  ),
                  Text(
                    'Tự bơm rỗng, số âm, chữ, số quá lớn để kiểm tra app chặn/báo lỗi',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AutoTestColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AutoTestColors.violet,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveVerdictBanner(AssertEvaluationResult eval) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: eval.passed
            ? AutoTestColors.successSoft
            : AutoTestColors.dangerSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: (eval.passed ? AutoTestColors.success : AutoTestColors.danger)
              .withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            eval.passed ? Icons.check_circle_rounded : Icons.error_rounded,
            size: 16,
            color: eval.passed ? AutoTestColors.success : AutoTestColors.danger,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              eval.message,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: eval.passed
                    ? AutoTestColors.success
                    : AutoTestColors.danger,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickNumericHelpers() {
    final List<String> suggestions = switch (_rule) {
      AssertRuleType.greaterThan => <String>['0', '1', '1000'],
      AssertRuleType.greaterOrEqual => <String>['0', '1'],
      AssertRuleType.lessThan => <String>['100', '1000'],
      AssertRuleType.lessOrEqual => <String>['100', '999'],
      AssertRuleType.between => <String>['0..100', '1..999', '0..1000000'],
      AssertRuleType.lengthBetween => <String>['10', '3..50', '1..255'],
      _ => const <String>[],
    };
    if (suggestions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Wrap(
        spacing: 6,
        runSpacing: 5,
        children: suggestions.map((String s) {
          return ActionChip(
            visualDensity: VisualDensity.compact,
            backgroundColor: AutoTestColors.primarySoft,
            label: Text(
              s,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AutoTestColors.primary,
              ),
            ),
            onPressed: () {
              _expectedCtrl.text = s;
              _setState(() {});
            },
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRegexPresetHelpers() {
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Wrap(
        spacing: 6,
        runSpacing: 5,
        children: AssertRuleEvaluator.formatPresets.entries.map((
          MapEntry<String, ({String label, String pattern})> e,
        ) {
          final bool active =
              _expectedCtrl.text.trim().toLowerCase() == e.key;
          return ChoiceChip(
            visualDensity: VisualDensity.compact,
            selected: active,
            selectedColor: AutoTestColors.primarySoft,
            label: Text(
              e.value.label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active
                    ? AutoTestColors.primary
                    : AutoTestColors.inkSecondary,
              ),
            ),
            onSelected: (_) {
              _expectedCtrl.text = e.key;
              _setState(() {});
            },
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCapturedVarCompareHelpers() {
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'So sánh với biến đã nhớ từ màn trước (VD: tên SP, ĐVT, kho):',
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
              (MapEntry<String, String> e) => ActionChip(
                visualDensity: VisualDensity.compact,
                backgroundColor: AutoTestColors.primarySoft,
                label: Text(
                  '\${${e.key}} (${e.value})',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AutoTestColors.primary,
                  ),
                ),
                onPressed: () {
                  _expectedCtrl.text = '\${${e.key}}';
                  _setState(() {});
                },
              ),
            ).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleChips() {
    final List<AssertRuleType> uiRules = AssertRuleType.values
        .where((AssertRuleType r) => r.isUiRule)
        .toList();

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        ChoiceChip(
          visualDensity: VisualDensity.compact,
          label: Text(
            (widget.hit?.toggleState != null)
                ? '📌 Nhớ trạng thái (ON/OFF)'
                : '📌 Nhớ giá trị (biến)',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: _isCaptureVar ? FontWeight.w700 : FontWeight.w500,
              color: _isCaptureVar
                  ? AutoTestColors.primary
                  : AutoTestColors.inkSecondary,
            ),
          ),
          selected: _isCaptureVar,
          selectedColor: AutoTestColors.primary.withValues(alpha: 0.12),
          side: BorderSide(
            color:
                _isCaptureVar ? AutoTestColors.primary : AutoTestColors.border,
          ),
          onSelected: (_) => _setState(() => _isCaptureVar = true),
        ),
        ...uiRules.map((AssertRuleType r) {
          final bool selected = !_isCaptureVar && _rule == r;
          final Color c = r == AssertRuleType.notVisible
              ? AutoTestColors.danger
              : (r == AssertRuleType.formula || r.isNumericRule
                  ? AutoTestColors.violet
                  : AutoTestColors.primary);
          return ChoiceChip(
            visualDensity: VisualDensity.compact,
            label: Text(
              r.labelVi,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? c : AutoTestColors.inkSecondary,
              ),
            ),
            selected: selected,
            selectedColor: c.withValues(alpha: 0.12),
            side: BorderSide(color: selected ? c : AutoTestColors.border),
            onSelected: (_) {
              _setState(() {
                _isCaptureVar = false;
                _rule = r;
                if (r == AssertRuleType.formula &&
                    _expectedCtrl.text == _capturedText) {
                  _expectedCtrl.clear();
                } else if (r == AssertRuleType.between &&
                    _expectedCtrl.text == _capturedText) {
                  _expectedCtrl.text = '0..100';
                } else if (r == AssertRuleType.greaterThan &&
                    _expectedCtrl.text == _capturedText) {
                  _expectedCtrl.text = '0';
                } else if (r == AssertRuleType.greaterOrEqual &&
                    _expectedCtrl.text == _capturedText) {
                  _expectedCtrl.text = '1';
                } else if (r == AssertRuleType.lengthBetween &&
                    _expectedCtrl.text == _capturedText) {
                  _expectedCtrl.text = '1..50';
                } else if (r == AssertRuleType.matchesRegex &&
                    _expectedCtrl.text == _capturedText) {
                  _expectedCtrl.text = 'digits';
                }
              });
            },
          );
        }),
      ],
    );
  }

  Widget _buildVisualFormulaShortcut() {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        Navigator.of(context).pop(
          const AssertRuleSelection(
            rule: AssertRuleType.formula,
            expectedValue: '',
            startVisualFormula: true,
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AutoTestColors.violetSoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Row(
          children: <Widget>[
            Icon(Icons.touch_app_rounded, size: 15, color: AutoTestColors.violet),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                '🧮 Ghép công thức kiểu Excel: Chạm từng ô trên màn hình',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AutoTestColors.violet,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionRow(bool unchanged, {AssertEvaluationResult? liveEval}) {
    final bool standaloneFailed =
        !widget.isRecording && liveEval != null && !liveEval.passed;

    return Row(
      children: <Widget>[
        Expanded(
          child: SizedBox(
            height: 44,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AutoTestColors.inkSecondary,
                side: const BorderSide(color: AutoTestColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Huỷ'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (standaloneFailed) ...<Widget>[
          Expanded(
            child: SizedBox(
              height: 44,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AutoTestColors.danger,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _confirm(reportAsBug: true),
                icon: const Icon(Icons.bug_report_rounded, size: 17),
                label: const Text(
                  'Báo lỗi',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          flex: standaloneFailed ? 1 : 2,
          child: SizedBox(
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _isCaptureVar
                    ? AutoTestColors.primary
                    : (standaloneFailed
                        ? AutoTestColors.warning
                        : AutoTestColors.success),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _confirm,
              icon: Icon(
                _isCaptureVar
                    ? Icons.bookmark_added_rounded
                    : (standaloneFailed
                        ? Icons.flag_rounded
                        : Icons.check_rounded),
                size: 18,
              ),
              label: Text(
                _isCaptureVar
                    ? 'Lưu biến "${_varNameCtrl.text.trim()}"'
                    : (widget.isRecording
                        ? (unchanged
                            ? 'Đúng như đang hiện · Ghim ngay'
                            : 'Ghim giá trị ĐÚNG')
                        : (standaloneFailed
                            ? 'Đánh dấu lỗi'
                            : 'Đạt · Đánh dấu')),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
