import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Prominent 2-button bar inside `SavedCasesPage` so testers immediately see
/// how to hand over or restore an in-progress test case library via Discord
/// without touching Git or hunting for cramped AppBar text links.
class SavedCasesTransferBar extends StatelessWidget {
  const SavedCasesTransferBar({
    super.key,
    required this.busy,
    required this.hasCases,
    required this.onBackupDiscord,
    required this.onImportDiscord,
  });

  final bool busy;
  final bool hasCases;
  final VoidCallback onBackupDiscord;
  final VoidCallback onImportDiscord;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AutoTestColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AutoTestColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _TransferButton(
                  icon: CupertinoIcons.cloud_upload_fill,
                  label: 'Sao lưu Discord',
                  sublabel: 'Gửi file giữ Đạt / Lỗi',
                  color: AutoTestColors.discord,
                  backgroundColor:
                      AutoTestColors.discord.withValues(alpha: 0.1),
                  onPressed: busy || !hasCases ? null : onBackupDiscord,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TransferButton(
                  icon: CupertinoIcons.tray_arrow_down_fill,
                  label: 'Nhập từ Discord',
                  sublabel: 'Dán link file JSON',
                  color: AutoTestColors.primary,
                  backgroundColor: AutoTestColors.primarySoft,
                  onPressed: busy ? null : onImportDiscord,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Đổi máy, cài lại app hoặc bàn giao kho test đang dở: giữ nguyên trạng thái Đạt / Đang lỗi / Chưa chạy & ghi chú (không cần quyền Git).',
            style: TextStyle(
              fontSize: 11,
              color: AutoTestColors.inkMuted,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferButton extends StatelessWidget {
  const _TransferButton({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.color,
    required this.backgroundColor,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String sublabel;
  final Color color;
  final Color backgroundColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;
    final Color fg = enabled ? color : AutoTestColors.inkMuted;
    final Color bg = enabled ? backgroundColor : AutoTestColors.surfaceSubtle;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: enabled
                  ? color.withValues(alpha: 0.35)
                  : AutoTestColors.border,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 19, color: fg),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    Text(
                      sublabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
      ),
    );
  }
}
