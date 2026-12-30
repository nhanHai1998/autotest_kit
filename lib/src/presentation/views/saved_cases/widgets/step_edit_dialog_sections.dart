part of 'step_edit_dialog.dart';

extension _EditStepSections on _EditStepDialogState {
  List<Widget> _targetSections({
    required bool canChangeAction,
    required bool needsTarget,
  }) {
    return <Widget>[
      if (canChangeAction) ...<Widget>[
        const _FieldLabel('Thao tác (đổi nếu giao diện đã thay đổi)'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final MapEntry<RecordedActionType, String> e
                in _actionLabels.entries)
              ChoiceChip(
                label: Text(e.value, style: const TextStyle(fontSize: 12)),
                selected: _action == e.key,
                onSelected: (_) => _refresh(() => _action = e.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      if (_action == RecordedActionType.swipe) ...<Widget>[
        const _FieldLabel('Hướng vuốt (ngón tay)'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: <Widget>[
            for (final MapEntry<String, String> e in _dirLabels.entries)
              ChoiceChip(
                label: Text(e.value, style: const TextStyle(fontSize: 12)),
                selected: _swipeDir == e.key,
                onSelected: (_) => _refresh(() => _swipeDir = e.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      if (needsTarget) ...<Widget>[
        const _FieldLabel('Key của phần tử (Semantics ID)'),
        const SizedBox(height: 4),
        CupertinoTextField(
          controller: _keyCtrl,
          placeholder: 'VD: order_tap_them_mon',
          padding: const EdgeInsets.all(10),
          style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
        ),
        const SizedBox(height: 6),
        const Text(
          KeyNamingRule.ruleText,
          style: TextStyle(fontSize: 10.5, color: AutoTestColors.inkMuted),
        ),
        const SizedBox(height: 8),
        _IndexMatchSection(
          enabled: _useIndexMode,
          matchIndex: _matchIndex,
          keyPattern: _keyCtrl.text.trim(),
          onToggle: _toggleIndexMode,
          onSelectIndex: (int next) => _refresh(() => _matchIndex = next),
        ),
        const SizedBox(height: 10),
        const _FieldLabel('Chữ trên phần tử (dự phòng khi chưa có Key)'),
        const SizedBox(height: 4),
        CupertinoTextField(
          controller: _labelCtrl,
          placeholder: 'VD: Thêm món',
          padding: const EdgeInsets.all(10),
          style: const TextStyle(fontSize: 13),
        ),
        const SizedBox(height: 12),
      ],
    ];
  }
}
