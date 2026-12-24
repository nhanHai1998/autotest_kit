part of 'assert_rule_sheet.dart';

extension _AssertRuleSheetSections on _AssertRuleSheetState {
  Widget _buildHeader(String semId) {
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
            _isCaptureVar ? Icons.bookmark_add_rounded : Icons.verified_rounded,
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
                    : 'Kiểm tra mục này phải ĐÚNG',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AutoTestColors.ink,
                ),
              ),
              Text(
                _isCaptureVar
                    ? 'Giá trị đang thấy: "$_capturedText" (${semId.isNotEmpty ? semId : widget.route})'
                    : 'Chạy lại tự động mà sai hoặc mất mục này → báo LỖI ngay (${semId.isNotEmpty ? semId : widget.route})',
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

  Widget _buildRuleChips() {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        ChoiceChip(
          visualDensity: VisualDensity.compact,
          label: Text(
            '📌 Nhớ số (biến)',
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
            color: _isCaptureVar ? AutoTestColors.primary : AutoTestColors.border,
          ),
          onSelected: (_) => _setState(() => _isCaptureVar = true),
        ),
        ...AssertRuleType.values.map((AssertRuleType r) {
          final bool selected = !_isCaptureVar && _rule == r;
          final Color c = r == AssertRuleType.notVisible
              ? AutoTestColors.danger
              : (r == AssertRuleType.formula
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

  Widget _buildActionRow(bool unchanged) {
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
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _isCaptureVar
                    ? AutoTestColors.primary
                    : AutoTestColors.success,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _confirm,
              icon: Icon(
                _isCaptureVar
                    ? Icons.bookmark_added_rounded
                    : Icons.check_rounded,
                size: 18,
              ),
              label: Text(
                _isCaptureVar
                    ? 'Lưu biến "${_varNameCtrl.text.trim()}"'
                    : (unchanged
                        ? 'Đúng như đang hiện · Ghim ngay'
                        : 'Ghim giá trị ĐÚNG'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
