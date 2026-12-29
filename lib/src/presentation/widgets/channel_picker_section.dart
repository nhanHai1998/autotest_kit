import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'autotest_ui_primitives.dart';

/// Shared per-dev / multi-channel selector card used on both Bug Annotator and
/// Session Review screens. Supports 1-tap single-dev switching (no unchecking
/// other devs one by one!) as well as multi-channel broadcast.
class ChannelPickerSection extends StatefulWidget {
  const ChannelPickerSection({
    super.key,
    required this.title,
    required this.subtitle,
    required this.channels,
    required this.selectedIds,
    required this.onChanged,
    required this.onAddChannel,
  });

  final String title;
  final String subtitle;
  final List<ReportChannelModel> channels;
  final Set<String> selectedIds;
  final ValueChanged<Set<String>> onChanged;
  final VoidCallback onAddChannel;

  @override
  State<ChannelPickerSection> createState() => _ChannelPickerSectionState();
}

class _ChannelPickerSectionState extends State<ChannelPickerSection> {
  bool _singleDevMode = true;

  @override
  void initState() {
    super.initState();
    if (widget.selectedIds.length > 1) {
      _singleDevMode = false;
    }
  }

  void _handleTap(ReportChannelModel ch) {
    final Set<String> next = Set<String>.from(widget.selectedIds);
    if (_singleDevMode) {
      if (next.length == 1 && next.contains(ch.id)) {
        next.clear();
      } else {
        next
          ..clear()
          ..add(ch.id);
      }
    } else {
      if (!next.add(ch.id)) {
        next.remove(ch.id);
      }
    }
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final List<ReportChannelModel> channels = widget.channels;

    return AutoTestCard(
      title: widget.title,
      subtitle: widget.subtitle,
      icon: CupertinoIcons.paperplane_fill,
      iconColor: AutoTestColors.discord,
      trailing: AutoTestButton(
        label: 'Thêm kênh',
        icon: CupertinoIcons.plus_circle_fill,
        variant: AutoTestButtonVariant.plain,
        size: AutoTestButtonSize.compact,
        onPressed: widget.onAddChannel,
      ),
      child: channels.isEmpty
          ? Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Chưa gắn kênh nào — bấm "Gán ngay" để thêm Webhook cho từng Dev hoặc Jira.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AutoTestColors.inkMuted,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                AutoTestButton(
                  label: 'Gán ngay',
                  variant: AutoTestButtonVariant.tonal,
                  size: AutoTestButtonSize.compact,
                  onPressed: widget.onAddChannel,
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (channels.length > 1) ...<Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: CupertinoSlidingSegmentedControl<bool>(
                          groupValue: _singleDevMode,
                          backgroundColor: AutoTestColors.fillQuaternary,
                          thumbColor: AutoTestColors.surface,
                          onValueChanged: (bool? v) {
                            if (v == null) return;
                            setState(() {
                              _singleDevMode = v;
                              if (v && widget.selectedIds.length > 1) {
                                widget.onChanged(<String>{
                                  widget.selectedIds.first,
                                });
                              }
                            });
                          },
                          children: const <bool, Widget>{
                            true: Padding(
                              padding: EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                'Chọn 1 Dev',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AutoTestColors.ink,
                                ),
                              ),
                            ),
                            false: Padding(
                              padding: EdgeInsets.symmetric(vertical: 6),
                              child: Text(
                                'Gửi nhiều kênh',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AutoTestColors.ink,
                                ),
                              ),
                            ),
                          },
                        ),
                      ),
                      if (!_singleDevMode) ...<Widget>[
                        const SizedBox(width: 8),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 30),
                          onPressed: () {
                            if (widget.selectedIds.length == channels.length) {
                              widget.onChanged(<String>{});
                            } else {
                              widget.onChanged(
                                channels
                                    .map((ReportChannelModel c) => c.id)
                                    .toSet(),
                              );
                            }
                          },
                          child: Text(
                            widget.selectedIds.length == channels.length
                                ? 'Bỏ hết'
                                : 'Chọn hết',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AutoTestColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: channels.map((ReportChannelModel ch) {
                    final bool selected = widget.selectedIds.contains(ch.id);
                    final Color accent = AutoTestColors.accentForChannel(
                      ch.kind,
                    );
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _handleTap(ch),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? AutoTestColors.softBgForChannel(ch.kind)
                              : AutoTestColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? accent : AutoTestColors.border,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              selected
                                  ? (_singleDevMode
                                      ? CupertinoIcons.checkmark_circle_fill
                                      : CupertinoIcons.checkmark_square_fill)
                                  : (_singleDevMode
                                      ? CupertinoIcons.circle
                                      : CupertinoIcons.square),
                              size: 16,
                              color: selected ? accent : AutoTestColors.inkMuted,
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              AutoTestColors.iconForChannel(ch.kind),
                              size: 15,
                              color: selected ? accent : AutoTestColors.inkMuted,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              ch.name,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? accent
                                    : AutoTestColors.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
    );
  }
}
