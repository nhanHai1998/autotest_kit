import 'package:flutter/cupertino.dart';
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

/// iOS bottom sheet displaying recent captured toasts so QA can pin or verify a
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
    return showAutoTestSheet<AssertToastSelection>(
      context: context,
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
      'error' => CupertinoIcons.exclamationmark_circle_fill,
      'warning' => CupertinoIcons.exclamationmark_triangle_fill,
      'success' => CupertinoIcons.check_mark_circled_solid,
      _ => CupertinoIcons.bell_fill,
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
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: AutoTestSheetContainer(
        title: 'Toast vừa hiện (${widget.toasts.length})',
        subtitle: 'Chạm 1 dòng để chọn nhanh nội dung kiểm tra',
        leadingIcon: CupertinoIcons.bell_fill,
        leadingColor: AutoTestColors.warning,
        backgroundColor: AutoTestColors.surface,
        footer: Row(
          children: <Widget>[
            Expanded(
              child: AutoTestButton(
                label: 'Huỷ',
                variant: AutoTestButtonVariant.secondary,
                expanded: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: AutoTestButton(
                label: widget.isRecording
                    ? 'Ghim kiểm tra Toast'
                    : 'Xác nhận Toast đạt',
                icon: CupertinoIcons.checkmark,
                color: AutoTestColors.success,
                variant: AutoTestButtonVariant.primary,
                expanded: true,
                onPressed: _textCtrl.text.trim().isEmpty
                    ? null
                    : () {
                        Navigator.of(context).pop(
                          AssertToastSelection(
                            expectedText: _textCtrl.text.trim(),
                            toastType: _selectedType,
                            whenCondition: widget.initialWhenCondition,
                          ),
                        );
                      },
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
              if (widget.toasts.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AutoTestColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AutoTestRadii.md),
                  ),
                  child: const Text(
                    'Chưa có Toast nào xuất hiện trong phiên này. Bạn vẫn có thể gõ nội dung Toast kỳ vọng ở ô dưới để ghim kiểm tra.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AutoTestColors.inkSecondary,
                      height: 1.4,
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 210),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: widget.toasts.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, int i) {
                      final RecordedToastEntryModel t = widget.toasts[i];
                      final Color c = _colorForType(t.type);
                      final bool selected =
                          _textCtrl.text.trim() == t.message;
                      return CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        onPressed: () => setState(() {
                          _textCtrl.text = t.message;
                          _selectedType = t.type;
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? c.withValues(alpha: 0.12)
                                : AutoTestColors.surfaceSubtle,
                            borderRadius:
                                BorderRadius.circular(AutoTestRadii.md),
                            border: Border.all(
                              color: selected ? c : Colors.transparent,
                              width: 1.3,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(_iconForType(t.type), size: 18, color: c),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      t.message,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AutoTestColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${t.type.toUpperCase()} · ${_timeAgo(t.timestamp)}${t.route.isNotEmpty ? ' · ${t.route}' : ''}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AutoTestColors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selected)
                                Icon(
                                  CupertinoIcons.checkmark_circle_fill,
                                  size: 18,
                                  color: c,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 14),
              TextField(
                controller: _textCtrl,
                onChanged: (_) => setState(() {}),
                decoration: autoTestInputDecoration(
                  label: 'Nội dung Toast phải chứa',
                  hint: 'VD: thành công, vượt tồn kho...',
                  prefixIcon: CupertinoIcons.chat_bubble_text,
                ),
              ),
              const SizedBox(height: 10),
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
                  return AutoTestChip(
                    label: opt.label,
                    selected: _selectedType == opt.key,
                    compact: true,
                    onTap: () => setState(() => _selectedType = opt.key),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
