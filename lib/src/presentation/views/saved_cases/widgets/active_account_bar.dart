import 'package:flutter/cupertino.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Compact 1-row bar at the top of `SavedCasesPage` showing which isolated
/// [TestAccountProfileModel] will be injected for `${USERNAME}` / `${PASSWORD}`
/// during batch replay, with 1-tap switching.
class ActiveAccountBar extends StatelessWidget {
  const ActiveAccountBar({
    super.key,
    required this.activeAccount,
    required this.accountCount,
    required this.onTapSwitch,
  });

  final TestAccountProfileModel? activeAccount;
  final int accountCount;
  final VoidCallback onTapSwitch;

  @override
  Widget build(BuildContext context) {
    final bool hasAccount = activeAccount != null;
    final Color accent =
        hasAccount ? AutoTestColors.primary : AutoTestColors.warning;
    final Color bg =
        hasAccount ? AutoTestColors.primarySoft : AutoTestColors.warningSoft;

    return GestureDetector(
      onTap: onTapSwitch,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              hasAccount
                  ? CupertinoIcons.person_crop_circle_fill
                  : CupertinoIcons.exclamationmark_shield_fill,
              size: 18,
              color: accent,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    hasAccount
                        ? 'Tài khoản chạy: ${activeAccount!.label}'
                        : 'Chưa gắn tài khoản kiểm thử',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.ink,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    hasAccount
                        ? activeAccount!.summaryLine
                        : 'Thêm tài khoản để tự điền \${USERNAME}/\${PASSWORD} khi chạy loạt',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AutoTestColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: AutoTestColors.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Text(
                hasAccount
                    ? (accountCount > 1 ? 'Đổi ($accountCount)' : 'Quản lý')
                    : 'Thiết lập',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
