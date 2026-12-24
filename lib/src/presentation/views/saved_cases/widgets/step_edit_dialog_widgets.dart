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
