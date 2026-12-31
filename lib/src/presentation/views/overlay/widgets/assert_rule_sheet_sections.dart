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
        AutoTestIconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: CupertinoIcons.xmark,
          size: 30,
          iconSize: 14,
          color: AutoTestColors.inkSecondary,
          backgroundColor: AutoTestColors.fillQuaternary,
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
          return AutoTestChip(
            label: s,
            selected: _expectedCtrl.text.trim() == s,
            compact: true,
            onTap: () {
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
          return AutoTestChip(
            label: e.value.label,
            selected: active,
            compact: true,
            onTap: () {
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
              (MapEntry<String, String> e) => AutoTestChip(
                label: '\${${e.key}} (${e.value})',
                selected: _expectedCtrl.text.trim() == '\${${e.key}}',
                compact: true,
                onTap: () {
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

  void _selectRule(AssertRuleType r) {
    _setState(() {
      _isCaptureVar = false;
      _rule = r;
      if (r == AssertRuleType.formula && _expectedCtrl.text == _capturedText) {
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
  }

  void _openRulePickerSheet() {
    const List<AssertRuleType> basicRules = <AssertRuleType>[
      AssertRuleType.equals,
      AssertRuleType.contains,
      AssertRuleType.visible,
      AssertRuleType.notVisible,
    ];
    final List<AssertRuleType> advancedRules = AssertRuleType.values
        .where((AssertRuleType r) => r.isUiRule && !basicRules.contains(r))
        .toList();

    showAutoTestSheet<void>(
      context: context,
      builder: (BuildContext ctx) => AutoTestSheetContainer(
        title: 'Chọn kiểu kiểm tra',
        subtitle: 'Mặc định "Bằng chính xác" là đủ cho hầu hết các bước',
        leadingIcon: CupertinoIcons.checkmark_shield_fill,
        leadingColor: AutoTestColors.primary,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 6),
                child: Text(
                  'HAY DÙNG NHẤT',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.inkMuted,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: AutoTestColors.surface,
                  borderRadius: BorderRadius.circular(AutoTestRadii.lg),
                  border: Border.all(color: AutoTestColors.border, width: 0.6),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (var i = 0; i < basicRules.length; i++) ...<Widget>[
                      if (i > 0)
                        const Padding(
                          padding: EdgeInsets.only(left: 16),
                          child: Divider(
                            height: 0.6,
                            thickness: 0.6,
                            color: AutoTestColors.border,
                          ),
                        ),
                      _buildRuleOptionRow(
                        ctx: ctx,
                        label: basicRules[i].labelVi,
                        selected: !_isCaptureVar && _rule == basicRules[i],
                        accent: basicRules[i] == AssertRuleType.notVisible
                            ? AutoTestColors.danger
                            : AutoTestColors.primary,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _selectRule(basicRules[i]);
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 6),
                child: Text(
                  'NÂNG CAO (SỐ, ĐỊNH DẠNG, BIẾN, CÔNG THỨC)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.inkMuted,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: AutoTestColors.surface,
                  borderRadius: BorderRadius.circular(AutoTestRadii.lg),
                  border: Border.all(color: AutoTestColors.border, width: 0.6),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _buildRuleOptionRow(
                      ctx: ctx,
                      label: (widget.hit?.toggleState != null)
                          ? 'Nhớ trạng thái (ON/OFF)'
                          : 'Nhớ giá trị để dùng sau (biến)',
                      selected: _isCaptureVar,
                      accent: AutoTestColors.primary,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _setState(() => _isCaptureVar = true);
                      },
                    ),
                    for (final AssertRuleType r in advancedRules) ...<Widget>[
                      const Padding(
                        padding: EdgeInsets.only(left: 16),
                        child: Divider(
                          height: 0.6,
                          thickness: 0.6,
                          color: AutoTestColors.border,
                        ),
                      ),
                      _buildRuleOptionRow(
                        ctx: ctx,
                        label: r.labelVi,
                        selected: !_isCaptureVar && _rule == r,
                        accent: (r == AssertRuleType.formula || r.isNumericRule)
                            ? AutoTestColors.violet
                            : AutoTestColors.primary,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _selectRule(r);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRuleOptionRow({
    required BuildContext ctx,
    required String label,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AutoTestRadii.lg),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? accent : AutoTestColors.ink,
                ),
              ),
            ),
            if (selected)
              Icon(
                CupertinoIcons.checkmark_alt,
                size: 18,
                color: accent,
              ),
          ],
        ),
      ),
    );
  }

  /// Sleek single iOS 18 selector row replacing the old 14+ chip wall.
  Widget _buildRuleChips() {
    final String activeLabel = _isCaptureVar
        ? ((widget.hit?.toggleState != null)
            ? 'Nhớ trạng thái (ON/OFF)'
            : 'Nhớ giá trị (biến)')
        : _rule.labelVi;
    final Color accent = _isCaptureVar
        ? AutoTestColors.primary
        : (_rule == AssertRuleType.notVisible
            ? AutoTestColors.danger
            : (_rule == AssertRuleType.formula || _rule.isNumericRule
                ? AutoTestColors.violet
                : AutoTestColors.primary));

    return Material(
      color: AutoTestColors.fillTertiary,
      borderRadius: BorderRadius.circular(AutoTestRadii.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AutoTestRadii.md),
        onTap: _openRulePickerSheet,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              const Text(
                'Kiểu kiểm tra',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AutoTestColors.inkSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  activeLabel,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                CupertinoIcons.chevron_up_chevron_down,
                size: 15,
                color: AutoTestColors.inkMuted,
              ),
            ],
          ),
        ),
      ),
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
          child: AutoTestButton(
            label: 'Huỷ',
            variant: AutoTestButtonVariant.secondary,
            expanded: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        const SizedBox(width: 8),
        if (standaloneFailed) ...<Widget>[
          Expanded(
            child: AutoTestButton(
              label: 'Báo lỗi',
              icon: CupertinoIcons.ant_fill,
              variant: AutoTestButtonVariant.destructive,
              expanded: true,
              onPressed: () => _confirm(reportAsBug: true),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          flex: standaloneFailed ? 1 : 2,
          child: AutoTestButton(
            label: _isCaptureVar
                ? 'Lưu biến "${_varNameCtrl.text.trim()}"'
                : (widget.isRecording
                    ? (unchanged
                        ? 'Đúng như đang hiện · Ghim ngay'
                        : 'Ghim giá trị ĐÚNG')
                    : (standaloneFailed
                        ? 'Đánh dấu lỗi'
                        : 'Đạt · Đánh dấu')),
            icon: _isCaptureVar
                ? CupertinoIcons.bookmark_fill
                : (standaloneFailed
                    ? CupertinoIcons.flag_fill
                    : CupertinoIcons.checkmark),
            color: _isCaptureVar
                ? AutoTestColors.primary
                : (standaloneFailed
                    ? AutoTestColors.warning
                    : AutoTestColors.success),
            variant: AutoTestButtonVariant.primary,
            expanded: true,
            onPressed: _confirm,
          ),
        ),
      ],
    );
  }
}
