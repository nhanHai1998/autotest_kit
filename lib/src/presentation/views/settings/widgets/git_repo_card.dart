import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Card inside `AutoTestSettingsPage` for binding a GitLab (self-hosted or
/// gitlab.com) or GitHub test case repository.
class GitRepoCard extends StatelessWidget {
  const GitRepoCard({
    super.key,
    required this.config,
    required this.testing,
    required this.onConfigure,
    required this.onTestConnection,
    required this.onClear,
  });

  final GitSuiteConfigModel config;
  final bool testing;
  final VoidCallback onConfigure;
  final VoidCallback onTestConnection;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final bool connected = config.isConfigured;
    return AutoTestCard(
      title: 'Kho Test Case Git (GitLab / GitHub)',
      subtitle:
          'Tuỳ chọn — thường do Dev cấu hình sẵn khi build. Tester có thể dùng Sao lưu/Nhập ở Kho Case mà không cần quyền Git.',
      icon: Icons.source_outlined,
      iconColor: AutoTestColors.warning,
      trailing: AutoTestBadge(
        label: connected ? config.provider.label : 'Chưa gắn',
        color: connected ? AutoTestColors.success : AutoTestColors.inkMuted,
        backgroundColor: connected
            ? AutoTestColors.successSoft
            : AutoTestColors.surfaceSubtle,
        showDot: connected,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (connected) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: AutoTestColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: AutoTestColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    config.shortSummary,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Host: ${config.normalizedBaseUrl} · Token: ${config.accessToken.isNotEmpty ? 'Đã gắn' : 'Public'}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AutoTestColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AutoTestColors.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: onConfigure,
                icon: Icon(
                  connected ? Icons.edit_outlined : Icons.link_rounded,
                  size: 16,
                ),
                label: Text(
                  connected ? 'Sửa cấu hình Git' : 'Gắn kho GitLab / GitHub',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (connected) ...<Widget>[
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AutoTestColors.success,
                    side: BorderSide(
                      color: AutoTestColors.success.withValues(alpha: 0.45),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: testing ? null : onTestConnection,
                  icon: testing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering_rounded, size: 16),
                  label: Text(
                    testing ? 'Đang kiểm tra...' : 'Kiểm tra kết nối',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: testing ? null : onClear,
                  style: TextButton.styleFrom(
                    foregroundColor: AutoTestColors.danger,
                  ),
                  icon: const Icon(Icons.link_off_rounded, size: 16),
                  label: const Text(
                    'Gỡ',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
