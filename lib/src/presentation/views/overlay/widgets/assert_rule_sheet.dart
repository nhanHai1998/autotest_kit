import 'package:flutter/material.dart';

import '../../../../models/recorded_step_model.dart';
import '../../../../recorder/semantics_hit_tester.dart';
import '../../../theme/autotest_theme.dart';
import '../../../widgets/autotest_ui_primitives.dart';

/// Result returned when QA confirms an Assert rule in [AssertRuleSheet].
class AssertRuleSelection {
  const AssertRuleSelection({
    required this.rule,
    required this.expectedValue,
    this.note = '',
  });

  final AssertRuleType rule;
  final String expectedValue;
  final String note;
}

/// Ultra-fast 1-box bottom sheet shown when QA taps an element in Assert Pin
/// mode: pre-fills the live value so QA either taps "Ghim ngay" in 1 second
/// (when the screen is already right) or edits ONLY the expected right value.
class AssertRuleSheet extends StatefulWidget {
  const AssertRuleSheet({
    super.key,
    required this.hit,
    required this.route,
  });

  final SemanticsHitResult? hit;
  final String route;

  static Future<AssertRuleSelection?> show(
    BuildContext context, {
    required SemanticsHitResult? hit,
    required String route,
  }) {
    return showModalBottomSheet<AssertRuleSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AssertRuleSheet(hit: hit, route: route),
    );
  }

  @override
  State<AssertRuleSheet> createState() => _AssertRuleSheetState();
}

class _AssertRuleSheetState extends State<AssertRuleSheet> {
  static final RegExp _numericMoneyRe = RegExp(r'^[\d.,\s]+(₫|đ|VND|%)?$');

  late AssertRuleType _rule;
  late final TextEditingController _expectedCtrl;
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
  }

  @override
  void dispose() {
    _expectedCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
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
    final bool unchanged = _expectedCtrl.text.trim() == _capturedText &&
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
                          color: AutoTestColors.successSoft,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.verified_rounded,
                          color: AutoTestColors.success,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'Điền kết quả ĐÚNG cho vị trí này',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AutoTestColors.ink,
                              ),
                            ),
                            Text(
                              semId.isNotEmpty
                                  ? semId
                                  : 'Route: ${widget.route}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontFamily: 'monospace',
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
                  if (_rule != AssertRuleType.visible)
                    TextField(
                      controller: _expectedCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: autoTestInputDecoration(
                        label: _rule == AssertRuleType.formula
                            ? 'Công thức tính đúng'
                            : 'Giá trị ĐÚNG phải hiển thị',
                        hint: _rule == AssertRuleType.formula
                            ? 'VD: đơn giá × SL - giảm 10%'
                            : 'Đang hiện đúng thì khỏi cần sửa, bấm Ghim luôn!',
                        prefixIcon: _rule == AssertRuleType.formula
                            ? Icons.functions_rounded
                            : Icons.check_circle_outline_rounded,
                      ),
                    ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: AssertRuleType.values.map((AssertRuleType r) {
                      final bool selected = _rule == r;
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
                            _rule = r;
                            if (r == AssertRuleType.formula &&
                                _expectedCtrl.text == _capturedText) {
                              _expectedCtrl.clear();
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  if (_looksNumeric && _rule == AssertRuleType.equals) ...<Widget>[
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() {
                        _rule = AssertRuleType.formula;
                        _expectedCtrl.clear();
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AutoTestColors.violetSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          children: <Widget>[
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 14,
                              color: AutoTestColors.violet,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Số tiền thay đổi theo đơn? Chạm để chuyển sang "Theo công thức"',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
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
                              backgroundColor: AutoTestColors.success,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _confirm,
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: Text(
                              unchanged
                                  ? 'Đúng như đang hiện · Ghim ngay'
                                  : 'Ghim giá trị ĐÚNG',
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
