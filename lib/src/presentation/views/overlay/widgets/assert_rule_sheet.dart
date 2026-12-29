import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'condition_builder_sheet.dart';

part 'assert_rule_condition_section.dart';
part 'assert_rule_formula_helpers.dart';
part 'assert_rule_sheet_sections.dart';

/// Result returned when QA confirms an Assert rule in [AssertRuleSheet].
class AssertRuleSelection {
  const AssertRuleSelection({
    required this.rule,
    required this.expectedValue,
    this.whenCondition = '',
    this.note = '',
    this.isCaptureVar = false,
    this.variableName = '',
    this.startVisualFormula = false,
    this.startInputBoundary = false,
    this.reportAsBug = false,
    this.liveEvaluation,
  });

  final AssertRuleType rule;
  final String expectedValue;
  final String whenCondition;
  final String note;
  final bool isCaptureVar;
  final String variableName;
  final bool startVisualFormula;
  final bool startInputBoundary;
  final bool reportAsBug;
  final AssertEvaluationResult? liveEvaluation;
}

/// Ultra-fast bottom sheet shown when QA taps an element in Check / Assert Pin
/// mode: pre-fills the live value, evaluates numeric/format rules immediately
/// (instant Pass/Fail verdict), supports variable capture (`Nhớ số`),
/// Excel-style Visual Formula, and Input Boundary Auto-Validation (`Test biên`).
class AssertRuleSheet extends StatefulWidget {
  const AssertRuleSheet({
    super.key,
    required this.hit,
    required this.route,
    this.availableVariables = const <String, String>{},
    this.apiEntries = const <RecordedApiEntryModel>[],
    this.initialWhenCondition = '',
    this.isRecording = true,
  });

  final SemanticsHitResult? hit;
  final String route;
  final Map<String, String> availableVariables;
  final List<RecordedApiEntryModel> apiEntries;
  final String initialWhenCondition;
  final bool isRecording;

  static Future<AssertRuleSelection?> show(
    BuildContext context, {
    required SemanticsHitResult? hit,
    required String route,
    Map<String, String> availableVariables = const <String, String>{},
    List<RecordedApiEntryModel> apiEntries = const <RecordedApiEntryModel>[],
    String initialWhenCondition = '',
    bool isRecording = true,
  }) {
    return showAutoTestSheet<AssertRuleSelection>(
      context: context,
      builder: (_) => AssertRuleSheet(
        hit: hit,
        route: route,
        availableVariables: availableVariables,
        apiEntries: apiEntries,
        initialWhenCondition: initialWhenCondition,
        isRecording: isRecording,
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
    (expr: 'sl_combo * sl_tp', label: 'Xuất kho Combo / NVL'),
    (expr: 'ton_dau - sl_ban * dinh_muc', label: 'Tồn kho sau bán Combo/NVL'),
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
  late final TextEditingController _whenCtrl;
  late final String _capturedText;
  late final bool _looksNumeric;

  @override
  void initState() {
    super.initState();
    final SemanticsHitResult? h = widget.hit;
    _capturedText = h?.toggleState != null
        ? (h!.toggleState! ? 'ON' : 'OFF')
        : ((h?.value.isNotEmpty ?? false)
            ? h!.value.trim()
            : (h?.label.trim() ?? ''));
    _looksNumeric =
        _capturedText.isNotEmpty && _numericMoneyRe.hasMatch(_capturedText);
    final bool isHiddenCatalogTarget = h != null && h.area <= 0;
    _rule = isHiddenCatalogTarget
        ? AssertRuleType.notVisible
        : (_capturedText.isNotEmpty
            ? AssertRuleType.equals
            : AssertRuleType.visible);
    _expectedCtrl = TextEditingController(text: _capturedText);
    final int nextIdx = widget.availableVariables.length + 1;
    _varNameCtrl = TextEditingController(
      text: h?.toggleState != null ? 'cfg_$nextIdx' : 'bien_$nextIdx',
    );
    _whenCtrl = TextEditingController(text: widget.initialWhenCondition);
  }

  @override
  void dispose() {
    _expectedCtrl.dispose();
    _varNameCtrl.dispose();
    _whenCtrl.dispose();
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

  AssertEvaluationResult _evaluateLive() {
    final String target = (widget.hit?.identifier.isNotEmpty ?? false)
        ? widget.hit!.identifier
        : widget.route;
    return AssertRuleEvaluator.evaluate(
      rule: _rule,
      actualText: _capturedText,
      expectedValue: _expectedCtrl.text.trim(),
      targetDisplay: target,
      variables: widget.availableVariables,
      apiEntries: widget.apiEntries,
      elementFound: widget.hit != null,
    );
  }

  void _confirm({bool reportAsBug = false}) {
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
    final AssertEvaluationResult eval = _evaluateLive();
    Navigator.of(context).pop(
      AssertRuleSelection(
        rule: _rule,
        expectedValue: _expectedCtrl.text.trim(),
        whenCondition: _whenCtrl.text.trim(),
        reportAsBug: reportAsBug,
        liveEvaluation: eval,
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
    final bool isTextField = widget.hit?.isTextField ?? false;
    final ConditionEvaluationResult? condEval =
        _isCaptureVar ? null : _evaluateCondition();
    final AssertEvaluationResult? liveEval =
        _isCaptureVar ? null : _evaluateLive();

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
                  if (isTextField && !_isCaptureVar) ...<Widget>[
                    const SizedBox(height: 10),
                    _buildInputBoundaryShortcut(),
                  ],
                  const SizedBox(height: 12),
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
                  else if (_rule.needsExpectedInput)
                    TextField(
                      controller: _expectedCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: autoTestInputDecoration(
                        label: _inputLabelForRule(_rule),
                        hint: _inputHintForRule(_rule),
                        prefixIcon: _rule == AssertRuleType.formula
                            ? Icons.functions_rounded
                            : Icons.check_circle_outline_rounded,
                      ),
                    ),
                  if (!_isCaptureVar && _rule == AssertRuleType.formula)
                    _buildFormulaHelpers(),
                  if (!_isCaptureVar &&
                      (_rule == AssertRuleType.equals ||
                          _rule == AssertRuleType.contains) &&
                      widget.availableVariables.isNotEmpty)
                    _buildCapturedVarCompareHelpers(),
                  if (!_isCaptureVar && _rule == AssertRuleType.matchesRegex)
                    _buildRegexPresetHelpers(),
                  if (!_isCaptureVar &&
                      (_rule.isNumericRule ||
                          _rule == AssertRuleType.lengthBetween))
                    _buildQuickNumericHelpers(),
                  if (!_isCaptureVar) ...<Widget>[
                    const SizedBox(height: 8),
                    _buildConditionSection(condEval),
                  ],
                  if (liveEval != null && _rule != AssertRuleType.formula) ...<Widget>[
                    const SizedBox(height: 8),
                    _buildLiveVerdictBanner(liveEval),
                  ],
                  const SizedBox(height: 10),
                  _buildRuleChips(),
                  if (widget.isRecording &&
                      !_isCaptureVar &&
                      _looksNumeric &&
                      _rule == AssertRuleType.equals) ...<Widget>[
                    const SizedBox(height: 8),
                    _buildVisualFormulaShortcut(),
                  ],
                  const SizedBox(height: 16),
                  _buildActionRow(unchanged, liveEval: liveEval),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
