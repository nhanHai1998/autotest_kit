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

/// Sleek bottom sheet shown immediately when QA taps an element in Assert Pin
/// mode so they can specify HOW the autotest should judge Pass vs Fail.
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
  final TextEditingController _noteCtrl = TextEditingController();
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
    _noteCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    Navigator.of(context).pop(
      AssertRuleSelection(
        rule: _rule,
        expectedValue: _expectedCtrl.text.trim(),
        note: _noteCtrl.text.trim(),
      ),
    );
  }

  String _hintForRule() {
    switch (_rule) {
      case AssertRuleType.equals:
        return 'VD: 115.500 hoặc Đã thanh toán';
      case AssertRuleType.contains:
        return 'VD: Thành công';
      case AssertRuleType.formula:
        return 'VD: đơn giá × SL - giảm giá 10% (hoặc tồn kho cũ - 1)';
      case AssertRuleType.visible:
        return 'Không bắt buộc (chỉ kiểm tra có hiển thị)';
      case AssertRuleType.notVisible:
        return 'Chữ/mục bắt buộc phải biến mất';
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final String semId = widget.hit?.identifier ?? '';

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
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
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AutoTestColors.warningSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.verified_outlined,
                          color: AutoTestColors.warning,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'Ghim điều kiện kiểm tra Đúng / Sai',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AutoTestColors.ink,
                              ),
                            ),
                            Text(
                              semId.isNotEmpty
                                  ? 'ID: $semId'
                                  : 'Route: ${widget.route} (chưa có ID)',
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
                  if (_capturedText.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AutoTestColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AutoTestColors.border),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Text(
                            'Đang hiển thị: ',
                            style: TextStyle(
                              fontSize: 12,
                              color: AutoTestColors.inkMuted,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '"$_capturedText"',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AutoTestColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'Kiểu kiểm tra khi chạy lại Autotest',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AssertRuleType.values.map((AssertRuleType r) {
                      final bool selected = _rule == r;
                      final Color c = r == AssertRuleType.notVisible
                          ? AutoTestColors.danger
                          : (r == AssertRuleType.formula
                              ? AutoTestColors.violet
                              : AutoTestColors.primary);
                      return ChoiceChip(
                        label: Text(
                          r.labelVi,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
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
                              size: 15,
                              color: AutoTestColors.violet,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Đây là số tiền/số lượng — chạm để chuyển sang "Theo công thức" tránh hardcode!',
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
                  if (_rule != AssertRuleType.visible) ...<Widget>[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _expectedCtrl,
                      decoration: autoTestInputDecoration(
                        label: _rule == AssertRuleType.formula
                            ? 'Công thức / Quy tắc kiểm tra *'
                            : 'Giá trị kỳ vọng phải khớp *',
                        hint: _hintForRule(),
                        prefixIcon: _rule == AssertRuleType.formula
                            ? Icons.functions_rounded
                            : Icons.check_circle_outline_rounded,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    decoration: autoTestInputDecoration(
                      label: 'Ghi chú cho QA / AI (tuỳ chọn)',
                      hint: 'VD: Sai giá này là lỗi tính chiết khấu',
                      prefixIcon: Icons.notes_rounded,
                    ),
                  ),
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
                              backgroundColor: AutoTestColors.warning,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _confirm,
                            icon: const Icon(Icons.push_pin_rounded, size: 18),
                            label: const Text(
                              'Ghim kiểm tra',
                              style: TextStyle(fontWeight: FontWeight.w700),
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
