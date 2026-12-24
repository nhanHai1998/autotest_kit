import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

part 'assert_rule_formula_helpers.dart';
part 'assert_rule_sheet_sections.dart';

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

  void _setState(VoidCallback fn) => setState(fn);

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
                  _buildHeader(semId),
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
                  _buildRuleChips(),
                  if (!_isCaptureVar &&
                      _looksNumeric &&
                      _rule == AssertRuleType.equals) ...<Widget>[
                    const SizedBox(height: 8),
                    _buildVisualFormulaShortcut(),
                  ],
                  const SizedBox(height: 16),
                  _buildActionRow(unchanged),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
