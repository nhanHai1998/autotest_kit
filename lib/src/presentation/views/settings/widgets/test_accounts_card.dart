import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Card inside `AutoTestSettingsPage` for managing per-device test login
/// accounts & environment variables (`${USERNAME}`, `${PASSWORD}`,
/// `${TENANT_CODE}`, custom variables).
///
/// Each QA device saves its own isolated account(s) so concurrent testers
/// running the exact same GitLab test suite never collide on one session.
class TestAccountsCard extends StatelessWidget {
  const TestAccountsCard({
    super.key,
    required this.accounts,
    required this.activeAccountId,
    required this.onAdd,
    required this.onSelect,
    required this.onEdit,
    required this.onRemove,
  });

  final List<TestAccountProfileModel> accounts;
  final String activeAccountId;
  final VoidCallback onAdd;
  final ValueChanged<TestAccountProfileModel> onSelect;
  final ValueChanged<TestAccountProfileModel> onEdit;
  final ValueChanged<TestAccountProfileModel> onRemove;

  @override
  Widget build(BuildContext context) {
    final String effectiveActiveId = activeAccountId.isNotEmpty
        ? activeAccountId
        : (accounts.isNotEmpty ? accounts.first.id : '');

    return AutoTestCard(
      title: 'Tài khoản kiểm thử (Chạy đồng loạt)',
      subtitle:
          'Mỗi máy lưu tài khoản riêng cho \${USERNAME}/\${PASSWORD} để chạy đồng thời không bị đá phiên',
      icon: Icons.manage_accounts_outlined,
      iconColor: AutoTestColors.primary,
      trailing: AutoTestBadge(
        label: accounts.isEmpty
            ? 'Chưa lưu'
            : '${accounts.length} tài khoản',
        color: accounts.isEmpty
            ? AutoTestColors.warning
            : AutoTestColors.success,
        backgroundColor: accounts.isEmpty
            ? AutoTestColors.warningSoft
            : AutoTestColors.successSoft,
        showDot: accounts.isNotEmpty,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (accounts.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: AutoTestColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: AutoTestColors.border),
              ),
              child: const Text(
                'Chưa có tài khoản test nào. Thêm 1 hoặc nhiều tài khoản (VD: Thu ngân 1, Admin Staging...) để tự động điền khi chạy loạt case và tự ẩn mật khẩu thành \${PASSWORD} khi đẩy lên Git.',
                style: TextStyle(
                  fontSize: 12,
                  color: AutoTestColors.inkMuted,
                  height: 1.4,
                ),
              ),
            )
          else
            ...accounts.map((TestAccountProfileModel acc) {
              final bool isActive = acc.id == effectiveActiveId;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => onSelect(acc),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: isActive
                          ? AutoTestColors.primarySoft
                          : AutoTestColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: isActive
                            ? AutoTestColors.primary.withValues(alpha: 0.45)
                            : AutoTestColors.border,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          isActive
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 18,
                          color: isActive
                              ? AutoTestColors.primary
                              : AutoTestColors.inkMuted,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      acc.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AutoTestColors.ink,
                                      ),
                                    ),
                                  ),
                                  if (isActive) ...<Widget>[
                                    const SizedBox(width: 6),
                                    const AutoTestBadge(
                                      label: 'Đang dùng',
                                      color: AutoTestColors.primary,
                                      backgroundColor: AutoTestColors.surface,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                acc.summaryLine,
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
                        IconButton(
                          tooltip: 'Sửa tài khoản',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => onEdit(acc),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 17,
                            color: AutoTestColors.inkSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Xoá tài khoản',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => onRemove(acc),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 17,
                            color: AutoTestColors.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 6),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AutoTestColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onAdd,
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
            label: const Text(
              'Thêm tài khoản kiểm thử',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
