import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';

part 'step_edit_dialog_sections.dart';
part 'step_edit_dialog_widgets.dart';

/// Compact dialog allowing QA to edit a single [RecordedStepModel] inline
/// (input text, expected assertion/formula, device filter `phone`/`tablet`,
/// `optional` flag, and note) without re-recording or editing YAML on PC.
Future<RecordedStepModel?> showEditStepDialog({
  required BuildContext context,
  required RecordedStepModel step,
}) {
  return showAutoTestDialog<RecordedStepModel>(
    context: context,
    builder: (BuildContext ctx) => _EditStepDialog(step: step),
  );
}

class _EditStepDialog extends StatefulWidget {
  const _EditStepDialog({required this.step});

  final RecordedStepModel step;

  @override
  State<_EditStepDialog> createState() => _EditStepDialogState();
}

class _EditStepDialogState extends State<_EditStepDialog> {
  late final TextEditingController _textCtrl;
  late final TextEditingController _expectedCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _keyCtrl;
  late final TextEditingController _labelCtrl;
  late RecordedActionType _action;
  late String _swipeDir;
  late String _deviceFilter;
  late bool _optional;
  late bool _promptBeforeInput;
  late bool _useIndexMode;
  late int _matchIndex;
  String _originalExactKey = '';

  @override
  void initState() {
    super.initState();
    _textCtrl = TextEditingController(text: widget.step.textValue);
    _expectedCtrl = TextEditingController(text: widget.step.expectedValue);
    _noteCtrl = TextEditingController(text: widget.step.note);
    _keyCtrl = TextEditingController(text: widget.step.semanticsId);
    _labelCtrl = TextEditingController(text: widget.step.fallbackLabel);
    _action = widget.step.actionType;
    _swipeDir = widget.step.swipeDirection.isEmpty
        ? 'UP'
        : widget.step.swipeDirection.toUpperCase();
    _deviceFilter = widget.step.deviceFilter.trim().toLowerCase();
    _optional = widget.step.optional;
    _promptBeforeInput = widget.step.promptBeforeInput;
    _useIndexMode = widget.step.matchIndex != null;
    _matchIndex = widget.step.matchIndex ?? widget.step.recordedIndex ?? 0;
  }

  void _toggleIndexMode(bool enabled) {
    setState(() {
      if (enabled) {
        final String cur = _keyCtrl.text.trim();
        if (cur.isNotEmpty && _originalExactKey.isEmpty) {
          _originalExactKey = cur;
        }
        final String generalized = RecordedStepModel.generalizeItemKey(cur);
        if (generalized.isNotEmpty && generalized != cur) {
          _keyCtrl.text = generalized;
        }
        _useIndexMode = true;
      } else {
        if (_originalExactKey.isNotEmpty) {
          _keyCtrl.text = _originalExactKey;
        }
        _useIndexMode = false;
      }
    });
  }

  void _refresh(VoidCallback fn) => setState(fn);

  @override
  void dispose() {
    _textCtrl.dispose();
    _expectedCtrl.dispose();
    _noteCtrl.dispose();
    _keyCtrl.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final RecordedStepModel old = widget.step;
    final bool actionChanged = _action != old.actionType;
    final bool dirChanged = _swipeDir != old.swipeDirection.toUpperCase();
    final String key = _keyCtrl.text.trim();
    final RecordedStepModel updated = old.copyWith(
      actionType: _action,
      semanticsId: key,
      fallbackLabel: _labelCtrl.text.trim(),
      swipeDirection: _action == RecordedActionType.swipe ? _swipeDir : '',
      // A swipe whose direction/type was edited must not replay the old path.
      swipePath: (actionChanged || dirChanged) ? '' : old.swipePath,
      missingTestId: key.isEmpty &&
          (_action == RecordedActionType.tap ||
              _action == RecordedActionType.input),
      textValue: _textCtrl.text,
      expectedValue: _expectedCtrl.text,
      note: _noteCtrl.text.trim(),
      deviceFilter: _deviceFilter,
      optional: _optional,
      matchIndex: _useIndexMode ? _matchIndex : null,
      clearMatchIndex: !_useIndexMode,
      promptBeforeInput:
          _action == RecordedActionType.input && _promptBeforeInput,
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final RecordedStepModel step = widget.step;
    final bool showInputText = _action == RecordedActionType.input;
    final bool showExpected = step.actionType == RecordedActionType.assertPin;
    final bool canChangeAction = _editableActions.contains(step.actionType);
    final bool needsTarget = _action == RecordedActionType.tap ||
        _action == RecordedActionType.input ||
        step.actionType == RecordedActionType.assertPin ||
        step.actionType == RecordedActionType.captureVar;

    return AutoTestDialog(
      title: 'Sửa bước #${step.stepIndex}',
      subtitle: step.humanAction,
      icon: CupertinoIcons.slider_horizontal_3,
      iconColor: AutoTestColors.primary,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ..._targetSections(
            canChangeAction: canChangeAction,
            needsTarget: needsTarget,
          ),
            if (showInputText) ...<Widget>[
              const _FieldLabel('Giá trị nhập mới'),
              const SizedBox(height: 4),
              CupertinoTextField(
                controller: _textCtrl,
                placeholder: 'VD: 100000, Coca, 10...',
                padding: const EdgeInsets.all(10),
                style: const TextStyle(fontSize: 13.5),
              ),
              const SizedBox(height: 6),
              _QuickVarChipsRow(
                controller: _textCtrl,
                onOtpPicked: () => setState(() => _promptBeforeInput = true),
              ),
              const SizedBox(height: 10),
              _PromptBeforeInputSwitch(
                value: _promptBeforeInput,
                looksDynamic: RecordedStepModel.looksLikeDynamicInput(
                  semanticsId: _keyCtrl.text,
                  label: _labelCtrl.text,
                ),
                onChanged: (bool v) => setState(() => _promptBeforeInput = v),
              ),
              const SizedBox(height: 12),
            ],
            if (showExpected) ...<Widget>[
              const _FieldLabel('Giá trị / Công thức mong đợi'),
              const SizedBox(height: 4),
              CupertinoTextField(
                controller: _expectedCtrl,
                placeholder: 'VD: price_1 + price_2',
                padding: const EdgeInsets.all(10),
                style: const TextStyle(fontSize: 13.5),
              ),
              const SizedBox(height: 12),
            ],
            const _FieldLabel('Thiết bị áp dụng (when)'),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<String>(
                groupValue: _deviceFilter,
                onValueChanged: (String? v) {
                  if (v != null) setState(() => _deviceFilter = v);
                },
                children: const <String, Widget>{
                  '': Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text('Cả 2', style: TextStyle(fontSize: 12)),
                  ),
                  'phone': Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text('Phone', style: TextStyle(fontSize: 12)),
                  ),
                  'tablet': Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text('Tablet', style: TextStyle(fontSize: 12)),
                  ),
                },
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Bước tuỳ chọn (optional)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AutoTestColors.ink,
                        ),
                      ),
                      Text(
                        'Bỏ qua êm nếu phần tử không xuất hiện',
                        style: TextStyle(
                          fontSize: 11,
                          color: AutoTestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(
                  value: _optional,
                  activeTrackColor: AutoTestColors.primary,
                  onChanged: (bool v) => setState(() => _optional = v),
                ),
              ],
            ),
          const SizedBox(height: 12),
          const _FieldLabel('Ghi chú bước'),
          const SizedBox(height: 4),
          CupertinoTextField(
            controller: _noteCtrl,
            placeholder: 'Ghi chú thêm (không bắt buộc)',
            padding: const EdgeInsets.all(10),
            style: const TextStyle(fontSize: 13),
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
          label: 'Áp dụng',
          variant: AutoTestButtonVariant.primary,
          size: AutoTestButtonSize.compact,
          onPressed: _save,
        ),
      ],
    );
  }
}
