import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';

/// Result of [showFillMissingKeysDialog].
class FillKeysResult {
  const FillKeysResult({required this.keys, required this.applyToOthers});

  /// `stepIndex (0-based position in the list passed in)` -> Key to set.
  final Map<int, String> keys;
  final bool applyToOthers;
}

/// Lets the Tester type the Key for every Key-less step (pre-filled with the
/// rule-generated suggestion) and explains the naming rule so the Dev wraps the
/// widgets with exactly the same Keys.
Future<FillKeysResult?> showFillMissingKeysDialog({
  required BuildContext context,
  required Map<int, RecordedStepModel> entries,
  bool offerApplyToOthers = false,
  Map<String, String> screens = const <String, String>{},
}) {
  return showAutoTestDialog<FillKeysResult>(
    context: context,
    builder: (BuildContext ctx) => _FillKeysDialog(
      entries: entries,
      offerApplyToOthers: offerApplyToOthers,
      screens: screens,
    ),
  );
}

class _FillKeysDialog extends StatefulWidget {
  const _FillKeysDialog({
    required this.entries,
    required this.offerApplyToOthers,
    required this.screens,
  });

  final Map<int, RecordedStepModel> entries;
  final bool offerApplyToOthers;
  final Map<String, String> screens;

  @override
  State<_FillKeysDialog> createState() => _FillKeysDialogState();
}

class _FillKeysDialogState extends State<_FillKeysDialog> {
  late final Map<int, String> _kinds = <int, String>{
    for (final MapEntry<int, RecordedStepModel> e in widget.entries.entries)
      e.key: KeyNamingRule.kindOf(e.value.actionType),
  };
  late final Map<int, TextEditingController> _ctrls =
      <int, TextEditingController>{
    for (final MapEntry<int, RecordedStepModel> e in widget.entries.entries)
      e.key: TextEditingController(
        text: KeyNamingRule.suggestForStep(e.value, screens: widget.screens),
      ),
  };
  bool _applyToOthers = true;

  void _setKind(int i, String kind) {
    setState(() {
      _kinds[i] = kind;
      _ctrls[i]!.text = KeyNamingRule.suggestForStep(
        widget.entries[i]!,
        screens: widget.screens,
        kind: kind,
      );
    });
  }

  @override
  void dispose() {
    for (final TextEditingController c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _allValid => _ctrls.values
      .every((TextEditingController c) => KeyNamingRule.isValid(c.text));

  void _save() {
    Navigator.of(context).pop(
      FillKeysResult(
        keys: <int, String>{
          for (final MapEntry<int, TextEditingController> e in _ctrls.entries)
            e.key: e.value.text.trim(),
        },
        applyToOthers: widget.offerApplyToOthers && _applyToOthers,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AutoTestDialog(
      title: 'Bổ sung Key cho ${widget.entries.length} bước',
      subtitle: 'Gợi ý theo quy chuẩn để Dev gắn đúng Semantics ID',
      icon: CupertinoIcons.tag_fill,
      iconColor: AutoTestColors.primary,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AutoTestColors.primarySoft,
              borderRadius: BorderRadius.circular(AutoTestRadii.sm),
            ),
            child: const Text(
              KeyNamingRule.ruleText,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: AutoTestColors.primaryDark,
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final MapEntry<int, RecordedStepModel> e
              in widget.entries.entries) ...<Widget>[
            Text(
              '#${e.value.stepIndex}  ${e.value.humanAction}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AutoTestColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: <Widget>[
                for (final MapEntry<String, String> k
                    in KeyNamingRule.kinds.entries)
                  Tooltip(
                    message: k.value,
                    child: AutoTestChip(
                      label: k.key,
                      selected: _kinds[e.key] == k.key,
                      compact: true,
                      onTap: () => _setKind(e.key, k.key),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _ctrls[e.key],
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
              decoration: autoTestInputDecoration(
                label: 'Semantics Key',
                suffixIcon: Icon(
                  KeyNamingRule.isValid(_ctrls[e.key]!.text)
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.exclamationmark_circle_fill,
                  size: 17,
                  color: KeyNamingRule.isValid(_ctrls[e.key]!.text)
                      ? AutoTestColors.success
                      : AutoTestColors.warning,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (widget.offerApplyToOthers)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AutoTestColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(AutoTestRadii.md),
              ),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Áp dụng luôn cho các case khác có cùng màn + nhãn',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AutoTestColors.ink,
                      ),
                    ),
                  ),
                  CupertinoSwitch(
                    value: _applyToOthers,
                    activeTrackColor: AutoTestColors.primary,
                    onChanged: (bool v) => setState(() => _applyToOthers = v),
                  ),
                ],
              ),
            ),
        ],
      ),
      actions: <Widget>[
        AutoTestButton(
          label: 'Huỷ',
          variant: AutoTestButtonVariant.secondary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AutoTestButton(
          label: 'Lưu Key',
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
          onPressed: _allValid ? _save : null,
        ),
      ],
    );
  }
}
