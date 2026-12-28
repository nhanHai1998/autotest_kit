import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'visual_condition_builder.dart';

/// Standalone bottom sheet for building/editing a `NẾU → THÌ` condition
/// independently from [AssertRuleSheet], accessible directly from the
/// floating Grid toolbar (`Điều kiện`) or from the `Kiểm tra` HUD.
class ConditionBuilderSheet extends StatefulWidget {
  const ConditionBuilderSheet({
    super.key,
    this.initialCondition = '',
    this.availableVariables = const <String, String>{},
    this.apiEntries = const <RecordedApiEntryModel>[],
  });

  final String initialCondition;
  final Map<String, String> availableVariables;
  final List<RecordedApiEntryModel> apiEntries;

  /// Shows the sheet and returns the confirmed condition string (empty string
  /// means cleared; `null` means cancelled).
  static Future<String?> show(
    BuildContext context, {
    String initialCondition = '',
    Map<String, String> availableVariables = const <String, String>{},
    List<RecordedApiEntryModel> apiEntries = const <RecordedApiEntryModel>[],
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ConditionBuilderSheet(
        initialCondition: initialCondition,
        availableVariables: availableVariables,
        apiEntries: apiEntries,
      ),
    );
  }

  @override
  State<ConditionBuilderSheet> createState() => _ConditionBuilderSheetState();
}

class _ConditionBuilderSheetState extends State<ConditionBuilderSheet> {
  late final TextEditingController _whenCtrl;

  @override
  void initState() {
    super.initState();
    _whenCtrl = TextEditingController(text: widget.initialCondition);
  }

  @override
  void dispose() {
    _whenCtrl.dispose();
    super.dispose();
  }

  ConditionEvaluationResult? _evaluate() {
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

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final ConditionEvaluationResult? condEval = _evaluate();
    final bool hasCond = _whenCtrl.text.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        decoration: const BoxDecoration(
          color: AutoTestColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AutoTestColors.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AutoTestColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.alt_route_rounded,
                        size: 18,
                        color: AutoTestColors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Điều kiện NẾU → THÌ',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AutoTestColors.ink,
                            ),
                          ),
                          Text(
                            'Tự động gắn cho mọi bước Kiểm tra bạn chạm tiếp theo',
                            style: TextStyle(
                              fontSize: 11,
                              color: AutoTestColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                VisualConditionBuilder(
                  controller: _whenCtrl,
                  availableVariables: widget.availableVariables,
                  apiEntries: widget.apiEntries,
                  onChanged: () => setState(() {}),
                ),
                if (condEval != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: condEval.matched
                          ? AutoTestColors.successSoft
                          : AutoTestColors.warningSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      condEval.matched
                          ? '🟢 Hiện tại ĐÚNG: ${condEval.summary}'
                          : '⏭ Hiện tại chưa thỏa (sẽ tự bỏ qua): ${condEval.summary}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: condEval.matched
                            ? AutoTestColors.success
                            : AutoTestColors.warning,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    if (hasCond) ...<Widget>[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(''),
                        child: const Text(
                          'Tắt',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        onPressed: () =>
                            Navigator.of(context).pop(_whenCtrl.text.trim()),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: Text(
                          hasCond ? 'Áp dụng điều kiện' : 'Đóng',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
    );
  }
}
