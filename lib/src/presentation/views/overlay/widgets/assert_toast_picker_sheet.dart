import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';

/// Result returned when QA picks a recent toast to assert or verify.
class AssertToastSelection {
  const AssertToastSelection({
    required this.expectedText,
    required this.toastType,
    this.whenCondition = '',
  });

  final String expectedText;

  /// `any`, `success`, `error`, `warning`, or `info`.
  final String toastType;
  final String whenCondition;
}

/// Bottom sheet displaying recent captured toasts so QA can pin or verify a
/// toast notification even after it has already disappeared from the screen.
class AssertToastPickerSheet extends StatefulWidget {
  const AssertToastPickerSheet({
    super.key,
    required this.toasts,
    this.isRecording = true,
    this.initialWhenCondition = '',
  });

  final List<RecordedToastEntryModel> toasts;
  final bool isRecording;
  final String initialWhenCondition;

  static Future<AssertToastSelection?> show(
    BuildContext context, {
    required List<RecordedToastEntryModel> toasts,
    bool isRecording = true,
    String initialWhenCondition = '',
  }) {
    return showModalBottomSheet<AssertToastSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AssertToastPickerSheet(
        toasts: toasts,
        isRecording: isRecording,
        initialWhenCondition: initialWhenCondition,
      ),
    );
  }

  @override
  State<AssertToastPickerSheet> createState() => _AssertToastPickerSheetState();
}

class _AssertToastPickerSheetState extends State<AssertToastPickerSheet> {
  late final TextEditingController _textCtrl;
  String _selectedType = 'any';

  @override
  void initState() {
    super.initState();
    final RecordedToastEntryModel? first =
        widget.toasts.isNotEmpty ? widget.toasts.first : null;
    _textCtrl = TextEditingController(text: first?.message ?? '');
    _selectedType = first?.type ?? 'any';
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Color _colorForType(String type) {
    return switch (type) {
      'error' => AutoTestColors.danger,
      'warning' => AutoTestColors.warning,
      'success' => AutoTestColors.success,
      _ => AutoTestColors.primary,
    };
  }

  IconData _iconForType(String type) {
    return switch (type) {
      'error' => Icons.error_rounded,
      'warning' => Icons.warning_amber_rounded,
      'success' => Icons.check_circle_rounded,
      _ => Icons.notifications_active_rounded,
    };
  }

  String _timeAgo(DateTime ts) {
    final int sec = DateTime.now().difference(ts).inSeconds.clamp(0, 9999);
    if (sec < 60) return '${sec}s trước';
    return '${sec ~/ 60}p trước';
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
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
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AutoTestColors.warningSoft,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.notifications_active_rounded,
                          color: AutoTestColors.warning,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Toast vừa hiện (${widget.toasts.length})',
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AutoTestColors.ink,
                              ),
                            ),
                            const Text(
                              'Bắt lại thông báo kể cả khi đã tự tắt — chạm 1 dòng để chọn nhanh',
                              style: TextStyle(
                                fontSize: 11.5,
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
                  const SizedBox(height: 12),
                  if (widget.toasts.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AutoTestColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Chưa có Toast nào xuất hiện trong phiên này. Bạn vẫn có thể gõ nội dung Toast kỳ vọng ở ô dưới để ghim kiểm tra.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AutoTestColors.inkSecondary,
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 200),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: widget.toasts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (_, int i) {
                          final RecordedToastEntryModel t = widget.toasts[i];
                          final Color c = _colorForType(t.type);
                          final bool selected =
                              _textCtrl.text.trim() == t.message;
                          return InkWell(
                            borderRadius: BorderRadius.circular(11),
                            onTap: () => setState(() {
                              _textCtrl.text = t.message;
                              _selectedType = t.type;
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? c.withValues(alpha: 0.12)
                                    : AutoTestColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: selected ? c : AutoTestColors.border,
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(_iconForType(t.type), size: 17, color: c),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          t.message,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AutoTestColors.ink,
                                          ),
                                        ),
                                        Text(
                                          '${t.type.toUpperCase()} · ${_timeAgo(t.timestamp)}${t.route.isNotEmpty ? ' · ${t.route}' : ''}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            color: AutoTestColors.inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _textCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: autoTestInputDecoration(
                      label: 'Nội dung Toast phải chứa',
                      hint: 'VD: thành công, vượt tồn kho...',
                      prefixIcon: Icons.message_outlined,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: const <({String key, String label})>[
                      (key: 'any', label: 'Mọi loại'),
                      (key: 'success', label: 'Thành công'),
                      (key: 'error', label: 'Lỗi'),
                      (key: 'warning', label: 'Cảnh báo'),
                      (key: 'info', label: 'Thông tin'),
                    ].map((({String key, String label}) opt) {
                      final bool active = _selectedType == opt.key;
                      return ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        selected: active,
                        selectedColor: AutoTestColors.primarySoft,
                        label: Text(
                          opt.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color: active
                                ? AutoTestColors.primary
                                : AutoTestColors.inkSecondary,
                          ),
                        ),
                        onSelected: (_) =>
                            setState(() => _selectedType = opt.key),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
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
                            onPressed: _textCtrl.text.trim().isEmpty
                                ? null
                                : () {
                                    Navigator.of(context).pop(
                                      AssertToastSelection(
                                        expectedText: _textCtrl.text.trim(),
                                        toastType: _selectedType,
                                        whenCondition:
                                            widget.initialWhenCondition,
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: Text(
                              widget.isRecording
                                  ? 'Ghim kiểm tra Toast'
                                  : 'Xác nhận Toast đạt',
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
