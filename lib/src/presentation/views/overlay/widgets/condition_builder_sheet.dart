import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'visual_condition_builder.dart';

/// Standalone iOS bottom sheet for building/editing a `NẾU → THÌ` condition
/// independently from [AssertRuleSheet], accessible directly from the
/// floating Grid toolbar (`Điều kiện`) or from the `Kiểm tra` HUD.
class ConditionBuilderSheet extends StatefulWidget {
  const ConditionBuilderSheet({
    super.key,
    this.initialCondition = '',
    this.availableVariables = const <String, String>{},
    this.apiEntries = const <RecordedApiEntryModel>[],
    this.preCapturedScreenItems = const <VisualKeyItem>[],
  });

  final String initialCondition;
  final Map<String, String> availableVariables;
  final List<RecordedApiEntryModel> apiEntries;
  final List<VisualKeyItem> preCapturedScreenItems;

  /// Shows the sheet and returns the confirmed condition string (empty string
  /// means cleared; `null` means cancelled).
  static Future<String?> show(
    BuildContext context, {
    String initialCondition = '',
    Map<String, String> availableVariables = const <String, String>{},
    List<RecordedApiEntryModel> apiEntries = const <RecordedApiEntryModel>[],
    List<VisualKeyItem> preCapturedScreenItems = const <VisualKeyItem>[],
  }) async {
    final List<VisualKeyItem> captured = preCapturedScreenItems.isNotEmpty
        ? preCapturedScreenItems
        : await AutoTestKit.recorder.captureVisualKeyItemsAsync();
    if (!context.mounted) return null;
    return showAutoTestSheet<String>(
      context: context,
      builder: (_) => ConditionBuilderSheet(
        initialCondition: initialCondition,
        availableVariables: availableVariables,
        apiEntries: apiEntries,
        preCapturedScreenItems: captured,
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
      child: AutoTestSheetContainer(
        title: 'Chỉ kiểm tra khi...',
        subtitle: 'Nếu điều kiện sai, máy tự bỏ qua bước này (không báo lỗi)',
        leadingIcon: CupertinoIcons.arrow_branch,
        leadingColor: AutoTestColors.violet,
        backgroundColor: AutoTestColors.surface,
        footer: Row(
          children: <Widget>[
            if (hasCond) ...<Widget>[
              AutoTestButton(
                label: 'Tắt',
                variant: AutoTestButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(''),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: AutoTestButton(
                label: hasCond ? 'Áp dụng điều kiện' : 'Đóng',
                icon: CupertinoIcons.checkmark,
                variant: AutoTestButtonVariant.primary,
                expanded: true,
                onPressed: () =>
                    Navigator.of(context).pop(_whenCtrl.text.trim()),
              ),
            ),
          ],
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              VisualConditionBuilder(
                controller: _whenCtrl,
                availableVariables: widget.availableVariables,
                apiEntries: widget.apiEntries,
                preCapturedScreenItems: widget.preCapturedScreenItems,
                onChanged: () => setState(() {}),
              ),
              if (condEval != null) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: condEval.matched
                        ? AutoTestColors.successSoft
                        : AutoTestColors.warningSoft,
                    borderRadius: BorderRadius.circular(AutoTestRadii.md),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        condEval.matched
                            ? CupertinoIcons.check_mark_circled_solid
                            : CupertinoIcons.forward_end_fill,
                        size: 16,
                        color: condEval.matched
                            ? AutoTestColors.success
                            : AutoTestColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          condEval.matched
                              ? 'Hiện tại ĐÚNG: ${condEval.summary}'
                              : 'Hiện tại chưa thỏa (sẽ tự bỏ qua): ${condEval.summary}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: condEval.matched
                                ? AutoTestColors.successDark
                                : AutoTestColors.warningDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
