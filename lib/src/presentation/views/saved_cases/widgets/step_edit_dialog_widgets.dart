part of 'step_edit_dialog.dart';

const Set<RecordedActionType> _editableActions = <RecordedActionType>{
  RecordedActionType.tap,
  RecordedActionType.input,
  RecordedActionType.swipe,
  RecordedActionType.dismissKeyboard,
  RecordedActionType.dismissOverlay,
};

const Map<RecordedActionType, String> _actionLabels =
    <RecordedActionType, String>{
  RecordedActionType.tap: 'Chạm',
  RecordedActionType.input: 'Nhập chữ',
  RecordedActionType.swipe: 'Vuốt',
  RecordedActionType.dismissKeyboard: 'Ẩn bàn phím',
  RecordedActionType.dismissOverlay: 'Đóng popup',
};

const Map<String, String> _dirLabels = <String, String>{
  'UP': 'Lên',
  'DOWN': 'Xuống',
  'LEFT': 'Trái',
  'RIGHT': 'Phải',
};

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AutoTestColors.inkSecondary,
      ),
    );
  }
}

class _PromptBeforeInputSwitch extends StatelessWidget {
  const _PromptBeforeInputSwitch({
    required this.value,
    required this.looksDynamic,
    required this.onChanged,
  });

  final bool value;
  final bool looksDynamic;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: value
            ? AutoTestColors.violet.withValues(alpha: 0.10)
            : AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: value
              ? AutoTestColors.violet.withValues(alpha: 0.45)
              : AutoTestColors.border,
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  '⌨️ Hỏi Tester nhập lúc chạy (OTP / Đổi MK)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AutoTestColors.ink,
                  ),
                ),
                Text(
                  looksDynamic
                      ? '💡 Ô này giống OTP / mật khẩu mới — nên bật để đổi giá trị mỗi lần chạy'
                      : 'Tự dừng tại bước này để nhập mới hoặc sửa giá trị lần trước',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AutoTestColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          CupertinoSwitch(
            value: value,
            activeTrackColor: AutoTestColors.violet,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Friendly toggle + position picker letting testers pick an item by visual
/// order (`#1`, `#2`, `#3`, `Cuối`, or custom `#N`) instead of a hardcoded ID
/// that breaks when the original product/order is deleted.
class _IndexMatchSection extends StatelessWidget {
  const _IndexMatchSection({
    required this.enabled,
    required this.matchIndex,
    required this.keyPattern,
    required this.onToggle,
    required this.onSelectIndex,
  });

  final bool enabled;
  final int matchIndex;
  final String keyPattern;
  final ValueChanged<bool> onToggle;
  final ValueChanged<int> onSelectIndex;

  String _describeIndex(int idx) {
    if (idx == -1) return 'Mục cuối';
    if (idx < -1) return 'Mục cuối ${idx + 1}';
    if (idx == 0) return 'Mục đầu (#1)';
    return 'Mục #${idx + 1}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: enabled
            ? AutoTestColors.primarySoft.withValues(alpha: 0.55)
            : AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: enabled
              ? AutoTestColors.primary.withValues(alpha: 0.45)
              : AutoTestColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const <Widget>[
                    Text(
                      'Chọn theo thứ tự (Index) thay vì ID cố định',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AutoTestColors.ink,
                      ),
                    ),
                    Text(
                      'Bấm dòng #1, #2, hoặc dòng cuối — không lỗi nếu SP cũ bị xoá',
                      style: TextStyle(
                        fontSize: 11,
                        color: AutoTestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              CupertinoSwitch(
                value: enabled,
                activeTrackColor: AutoTestColors.primary,
                onChanged: onToggle,
              ),
            ],
          ),
          if (enabled) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final (String label, int val) in const <(String, int)>[
                  ('Mục đầu (#1)', 0),
                  ('Mục #2', 1),
                  ('Mục #3', 2),
                  ('Mục cuối', -1),
                ])
                  AutoTestChip(
                    label: label,
                    selected: matchIndex == val,
                    color: AutoTestColors.primary,
                    compact: true,
                    onTap: () => onSelectIndex(val),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Vị trí:',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.inkSecondary,
                    ),
                  ),
                ),
                AutoTestIconButton(
                  icon: CupertinoIcons.minus,
                  size: 26,
                  iconSize: 13,
                  color: AutoTestColors.ink,
                  backgroundColor: AutoTestColors.surface,
                  onPressed: matchIndex > 0
                      ? () => onSelectIndex(matchIndex - 1)
                      : null,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    matchIndex == -1 ? 'Cuối' : '#${matchIndex + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.primary,
                    ),
                  ),
                ),
                AutoTestIconButton(
                  icon: CupertinoIcons.plus,
                  size: 26,
                  iconSize: 13,
                  color: AutoTestColors.ink,
                  backgroundColor: AutoTestColors.surface,
                  onPressed: () =>
                      onSelectIndex(matchIndex < 0 ? 0 : matchIndex + 1),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              keyPattern.isNotEmpty
                  ? 'Khi chạy sẽ bấm ${_describeIndex(matchIndex)} khớp mẫu "$keyPattern".'
                  : 'Khi chạy sẽ bấm ${_describeIndex(matchIndex)} khớp theo chữ dự phòng.',
              style: const TextStyle(
                fontSize: 11,
                color: AutoTestColors.inkSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickVarChipsRow extends StatelessWidget {
  const _QuickVarChipsRow({
    required this.controller,
    required this.onOtpPicked,
  });

  final TextEditingController controller;
  final VoidCallback onOtpPicked;

  void _set(String next) {
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        _QuickVarChip(
          label: '+ \${RUN_ID} (Chống trùng)',
          onTap: () {
            final String cur = controller.text;
            if (cur.contains(r'${RUN_ID}')) return;
            _set(cur.isEmpty ? r'Auto_${RUN_ID}' : '${cur}_\${RUN_ID}');
          },
        ),
        _QuickVarChip(label: r'${USERNAME}', onTap: () => _set(r'${USERNAME}')),
        _QuickVarChip(label: r'${PASSWORD}', onTap: () => _set(r'${PASSWORD}')),
        _QuickVarChip(
          label: r'${OTP}',
          onTap: () {
            _set(r'${OTP}');
            onOtpPicked();
          },
        ),
      ],
    );
  }
}

class _QuickVarChip extends StatelessWidget {
  const _QuickVarChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AutoTestColors.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AutoTestColors.primary.withValues(alpha: 0.30),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AutoTestColors.primary,
          ),
        ),
      ),
    );
  }
}
