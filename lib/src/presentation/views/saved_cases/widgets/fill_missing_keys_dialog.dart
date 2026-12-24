import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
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
///
/// [entries] maps the position in the caller's list to the step.
Future<FillKeysResult?> showFillMissingKeysDialog({
  required BuildContext context,
  required Map<int, RecordedStepModel> entries,
  bool offerApplyToOthers = false,
  Map<String, String> screens = const <String, String>{},
}) {
  return showDialog<FillKeysResult>(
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
  bool _applyToOthers = true;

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
    return AlertDialog(
      backgroundColor: AutoTestColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        'Bổ sung Key cho ${widget.entries.length} bước',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AutoTestColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  KeyNamingRule.ruleText,
                  style: TextStyle(fontSize: 11.5, height: 1.35),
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
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: <Widget>[
                    for (final MapEntry<String, String> k
                        in KeyNamingRule.kinds.entries)
                      ChoiceChip(
                        label: Text(
                          k.key,
                          style: const TextStyle(fontSize: 11),
                        ),
                        tooltip: k.value,
                        visualDensity: VisualDensity.compact,
                        selected: _kinds[e.key] == k.key,
                        onSelected: (_) => _setKind(e.key, k.key),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                CupertinoTextField(
                  controller: _ctrls[e.key],
                  onChanged: (_) => setState(() {}),
                  padding: const EdgeInsets.all(10),
                  style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
                  suffix: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Icon(
                      KeyNamingRule.isValid(_ctrls[e.key]!.text)
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.exclamationmark_circle_fill,
                      size: 16,
                      color: KeyNamingRule.isValid(_ctrls[e.key]!.text)
                          ? AutoTestColors.success
                          : AutoTestColors.warning,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (widget.offerApplyToOthers)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _applyToOthers,
                  onChanged: (bool? v) =>
                      setState(() => _applyToOthers = v ?? true),
                  title: const Text(
                    'Áp dụng luôn cho các case khác có cùng màn + nhãn',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: _allValid ? _save : null,
          child: const Text('Lưu Key'),
        ),
      ],
    );
  }
}
