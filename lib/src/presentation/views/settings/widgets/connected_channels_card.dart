import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Card listing all connected Webhook/Jira channels with toggle, ping,
/// activate-only, edit, and remove actions.
class ConnectedChannelsCard extends StatelessWidget {
  const ConnectedChannelsCard({
    super.key,
    required this.channels,
    required this.pingingChannelId,
    required this.onToggleDefault,
    required this.onPing,
    required this.onActivateOnly,
    required this.onEdit,
    required this.onRemove,
  });

  final List<ReportChannelModel> channels;
  final String? pingingChannelId;
  final void Function(ReportChannelModel channel, bool enabled) onToggleDefault;
  final ValueChanged<ReportChannelModel> onPing;
  final ValueChanged<ReportChannelModel> onActivateOnly;
  final ValueChanged<ReportChannelModel> onEdit;
  final ValueChanged<ReportChannelModel> onRemove;

  @override
  Widget build(BuildContext context) {
    return AutoTestCard(
      title: 'Kênh đã kết nối (${channels.length})',
      subtitle: 'Lưu cục bộ trên thiết bị — tự khôi phục mỗi lần mở app',
      icon: Icons.hub_outlined,
      iconColor: AutoTestColors.success,
      child: channels.isEmpty
          ? Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
              decoration: BoxDecoration(
                color: AutoTestColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AutoTestColors.border),
              ),
              child: const Column(
                children: <Widget>[
                  Icon(
                    Icons.link_off_rounded,
                    size: 28,
                    color: AutoTestColors.inkMuted,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Chưa có kênh nào được kết nối',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AutoTestColors.ink,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Chạm vào Discord hoặc Jira ở khung trên để dán Webhook.\nBáo cáo vẫn luôn được lưu dự phòng trên máy.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AutoTestColors.inkMuted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: channels.asMap().entries.map((
                MapEntry<int, ReportChannelModel> entry,
              ) {
                final ReportChannelModel ch = entry.value;
                final bool isLast = entry.key == channels.length - 1;
                final Color accent = AutoTestColors.accentForChannel(ch.kind);
                final bool pinging = pingingChannelId == ch.id;
                return Container(
                  margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AutoTestColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: ch.enabledByDefault
                          ? accent.withValues(alpha: 0.35)
                          : AutoTestColors.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AutoTestColors.softBgForChannel(ch.kind),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              AutoTestColors.iconForChannel(ch.kind),
                              color: accent,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  ch.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AutoTestColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${ch.kind.label} · ${ch.safeSummary}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AutoTestColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CupertinoSwitch(
                            value: ch.enabledByDefault,
                            activeTrackColor: AutoTestColors.success,
                            onChanged: (bool v) => onToggleDefault(ch, v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Divider(height: 1, color: AutoTestColors.divider),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: accent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 32),
                            ),
                            onPressed: pinging ? null : () => onPing(ch),
                            icon: pinging
                                ? SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: accent,
                                    ),
                                  )
                                : const Icon(
                                    Icons.wifi_tethering_rounded,
                                    size: 16,
                                  ),
                            label: Text(
                              pinging ? 'Đang thử...' : 'Gửi thử',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          if (channels.length > 1)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: AutoTestColors.success,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: const Size(0, 32),
                              ),
                              onPressed: () => onActivateOnly(ch),
                              icon: const Icon(
                                Icons.person_pin_circle_outlined,
                                size: 15,
                              ),
                              label: const Text(
                                'Chỉ chọn kênh này',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AutoTestColors.inkSecondary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 32),
                            ),
                            onPressed: () => onEdit(ch),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text(
                              'Sửa',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AutoTestColors.danger,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 32),
                            ),
                            onPressed: () => onRemove(ch),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                            ),
                            label: const Text(
                              'Gỡ',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }
}
