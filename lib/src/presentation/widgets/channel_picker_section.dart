import 'package:flutter/material.dart';

import '../../models/report_channel_model.dart';
import '../theme/autotest_theme.dart';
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
      icon: Icons.hub_outlined,
      iconColor: AutoTestColors.discord,
      trailing: TextButton.icon(
        onPressed: widget.onAddChannel,
        icon: const Icon(Icons.add_link_rounded, size: 16),
        label: const Text('Thêm Dev/Kênh', style: TextStyle(fontSize: 12)),
      ),
      child: channels.isEmpty
          ? Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Chưa gắn kênh nào — bấm "Gán ngay" để thêm Webhook cho từng Dev hoặc Jira.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AutoTestColors.inkMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: widget.onAddChannel,
                  child: const Text('Gán ngay'),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (channels.length > 1) ...<Widget>[
                  Row(
                    children: <Widget>[
                      _ModePill(
                        label: 'Chọn 1 Dev',
                        selected: _singleDevMode,
                        onTap: () => setState(() {
                          _singleDevMode = true;
                          if (widget.selectedIds.length > 1) {
                            widget.onChanged(<String>{
                              widget.selectedIds.first,
                            });
                          }
                        }),
                      ),
                      const SizedBox(width: 6),
                      _ModePill(
                        label: 'Gửi nhiều kênh',
                        selected: !_singleDevMode,
                        onTap: () => setState(() => _singleDevMode = false),
                      ),
                      const Spacer(),
                      if (!_singleDevMode)
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 28),
                          ),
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
                                ? 'Bỏ chọn hết'
                                : 'Chọn hết',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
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
                                      ? Icons.radio_button_checked_rounded
                                      : Icons.check_box_rounded)
                                  : (_singleDevMode
                                      ? Icons.radio_button_off_rounded
                                      : Icons.check_box_outline_blank_rounded),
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

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? AutoTestColors.primarySoft
              : AutoTestColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AutoTestColors.primary : AutoTestColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? AutoTestColors.primary
                : AutoTestColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
