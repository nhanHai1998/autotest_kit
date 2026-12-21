import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Result returned when QA confirms an Assert rule in [AssertRuleSheet].
class AssertRuleSelection {
  const AssertRuleSelection({
    required this.rule,
    required this.expectedValue,
    this.note = '',
    this.isCaptureVar = false,
    this.variableName = '',
    this.startVisualFormula = false,
  });

  final AssertRuleType rule;
  final String expectedValue;
  final String note;
  final bool isCaptureVar;
  final String variableName;
  final bool startVisualFormula;
}

/// Ultra-fast 1-box bottom sheet shown when QA taps an element in Assert Pin
/// mode: pre-fills the live value so QA either taps "Ghim ngay" in 1 second
/// (when the screen is already right), pins a variable (`Nhớ số`), or picks a
/// ready-made `Công thức` with clickable variable chips & live preview.
class AssertRuleSheet extends StatefulWidget {
  const AssertRuleSheet({
    super.key,
    required this.hit,
    required this.route,
    this.availableVariables = const <String, String>{},
  });

  final SemanticsHitResult? hit;
  final String route;
  final Map<String, String> availableVariables;

  static Future<AssertRuleSelection?> show(
    BuildContext context, {
    required SemanticsHitResult? hit,
    required String route,
    Map<String, String> availableVariables = const <String, String>{},
  }) {
    return showModalBottomSheet<AssertRuleSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AssertRuleSheet(
        hit: hit,
        route: route,
        availableVariables: availableVariables,
      ),
    );
  }

  @override
  State<AssertRuleSheet> createState() => _AssertRuleSheetState();
}

class _AssertRuleSheetState extends State<AssertRuleSheet> {
  static final RegExp _numericMoneyRe = RegExp(r'^[\d.,\s]+(₫|đ|VND|%)?$');

  static const List<({String expr, String label})> _formulaTemplates =
      <({String expr, String label})>[
    (expr: 'ton_dau - sl_them', label: 'Trừ tồn / SL tổng'),
    (expr: 'ton_dau + sl_them', label: 'Cộng thêm SL / tiền'),
    (expr: 'gia * sl - giam_gia', label: 'Tính thành tiền'),
  ];

  static const List<String> _operators = <String>[
    '+',
    '-',
    '*',
    '/',
    '(',
    ')',
  ];

  late AssertRuleType _rule;
  bool _isCaptureVar = false;
  late final TextEditingController _expectedCtrl;
  late final TextEditingController _varNameCtrl;
  late final String _capturedText;
  late final bool _looksNumeric;

  @override
  void initState() {
    super.initState();
    final SemanticsHitResult? h = widget.hit;
    _capturedText = (h?.value.isNotEmpty ?? false)
        ? h!.value.trim()
        : (h?.label.trim() ?? '');
    _looksNumeric =
        _capturedText.isNotEmpty && _numericMoneyRe.hasMatch(_capturedText);
    _rule = _capturedText.isNotEmpty
        ? AssertRuleType.equals
        : AssertRuleType.visible;
    _expectedCtrl = TextEditingController(text: _capturedText);
    final int nextIdx = widget.availableVariables.length + 1;
    _varNameCtrl = TextEditingController(text: 'bien_$nextIdx');
  }

  @override
  void dispose() {
    _expectedCtrl.dispose();
    _varNameCtrl.dispose();
    super.dispose();
  }

  void _insertToken(String token) {
    final String cur = _expectedCtrl.text;
    final String next = cur.isEmpty
        ? token
        : (cur.endsWith(' ') ? '$cur$token' : '$cur $token');
    _expectedCtrl
      ..text = next
      ..selection = TextSelection.collapsed(offset: next.length);
    setState(() {});
  }

  void _confirm() {
    if (_isCaptureVar) {
      final String varName = _varNameCtrl.text
          .trim()
          .replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
      if (varName.isEmpty) return;
      Navigator.of(context).pop(
        AssertRuleSelection(
          rule: AssertRuleType.equals,
          expectedValue: _capturedText,
          isCaptureVar: true,
          variableName: varName,
        ),
      );
      return;
    }
    Navigator.of(context).pop(
      AssertRuleSelection(
        rule: _rule,
        expectedValue: _expectedCtrl.text.trim(),
      ),
    );
  }

  Widget _buildFormulaHelpers() {
    final String expr = _expectedCtrl.text.trim();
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
          children: _operators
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
          children: _formulaTemplates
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
                    setState(() {});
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

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final String semId = widget.hit?.identifier ?? '';
    final bool unchanged = !_isCaptureVar &&
        _expectedCtrl.text.trim() == _capturedText &&
        _capturedText.isNotEmpty &&
        _rule == AssertRuleType.equals;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          margin: const EdgeInsets.fromLTRB(8, 24, 8, 0),
          decoration: const BoxDecoration(
            color: AutoTestColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AutoTestColors.border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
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
                              : Icons.verified_rounded,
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
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_isCaptureVar)
                    TextField(
                      controller: _varNameCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: autoTestInputDecoration(
                        label: 'Đặt tên biến (không dấu)',
                        hint: 'VD: ton_dau, sl_them, gia, tong_truoc',
                        prefixIcon: Icons.bookmark_outline_rounded,
                      ),
                    )
                  else if (_rule != AssertRuleType.visible)
                    TextField(
                      controller: _expectedCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: autoTestInputDecoration(
                        label: _rule == AssertRuleType.formula
                            ? 'Công thức tính đúng'
                            : 'Giá trị ĐÚNG phải hiển thị',
                        hint: _rule == AssertRuleType.formula
                            ? 'VD: ton_dau - sl_them'
                            : 'Đang hiện đúng thì khỏi cần sửa, bấm Ghim luôn!',
                        prefixIcon: _rule == AssertRuleType.formula
                            ? Icons.functions_rounded
                            : Icons.check_circle_outline_rounded,
                      ),
                    ),
                  if (!_isCaptureVar && _rule == AssertRuleType.formula)
                    _buildFormulaHelpers(),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          '📌 Nhớ số (biến)',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: _isCaptureVar
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _isCaptureVar
                                ? AutoTestColors.primary
                                : AutoTestColors.inkSecondary,
                          ),
                        ),
                        selected: _isCaptureVar,
                        selectedColor:
                            AutoTestColors.primary.withValues(alpha: 0.12),
                        side: BorderSide(
                          color: _isCaptureVar
                              ? AutoTestColors.primary
                              : AutoTestColors.border,
                        ),
                        onSelected: (_) {
                          setState(() => _isCaptureVar = true);
                        },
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
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? c : AutoTestColors.inkSecondary,
                            ),
                          ),
                          selected: selected,
                          selectedColor: c.withValues(alpha: 0.12),
                          side: BorderSide(
                            color: selected ? c : AutoTestColors.border,
                          ),
                          onSelected: (_) {
                            setState(() {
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
                  ),
                  if (!_isCaptureVar &&
                      _looksNumeric &&
                      _rule == AssertRuleType.equals) ...<Widget>[
                    const SizedBox(height: 8),
                    InkWell(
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AutoTestColors.violetSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          children: <Widget>[
                            Icon(
                              Icons.touch_app_rounded,
                              size: 15,
                              color: AutoTestColors.violet,
                            ),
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
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AutoTestColors.inkSecondary,
                              side: const BorderSide(
                                color: AutoTestColors.border,
                              ),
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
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
        ),
      ),
    );
  }
}
