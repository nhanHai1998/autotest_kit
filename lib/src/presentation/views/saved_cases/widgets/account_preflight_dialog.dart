import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

enum AccountPreflightAction { cancel, proceedAnyway, switchAccount, openSettings }

class AccountPreflightDecision {
  const AccountPreflightDecision(this.action, {this.selectedAccount});

  final AccountPreflightAction action;
  final TestAccountProfileModel? selectedAccount;
}

/// Non-intrusive warning dialog shown ONLY when a case's required environment,
/// role, or business type does not match the currently active test account.
Future<AccountPreflightDecision?> showAccountPreflightDialog({
  required BuildContext context,
  required AccountPreflightResult result,
  required TestAccountProfileModel? activeAccount,
}) {
  return showAutoTestDialog<AccountPreflightDecision>(
    context: context,
    builder: (BuildContext ctx) => AutoTestDialog(
      title: 'Kiểm tra tài khoản trước khi chạy',
      subtitle: result.requiredSummary,
      icon: CupertinoIcons.person_crop_circle_badge_exclam,
      iconColor: AutoTestColors.warning,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final String r in result.reasons)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    '• ',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.warningDark,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      r,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AutoTestColors.ink,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (result.matchingAccounts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            const Text(
              'ĐỔI NHANH SANG TÀI KHOẢN KHỚP:',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AutoTestColors.inkMuted,
                letterSpacing: 0.35,
              ),
            ),
            const SizedBox(height: 6),
            for (final TestAccountProfileModel acc in result.matchingAccounts)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: AutoTestColors.primarySoft.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => Navigator.of(ctx).pop(
                      AccountPreflightDecision(
                        AccountPreflightAction.switchAccount,
                        selectedAccount: acc,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            CupertinoIcons.person_fill,
                            size: 15,
                            color: AutoTestColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  acc.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AutoTestColors.primary,
                                  ),
                                ),
                                Text(
                                  <String>[
                                    if (acc.environment.isNotEmpty)
                                      acc.environment,
                                    if (acc.role.isNotEmpty) acc.role,
                                    if (acc.maskedUsername.isNotEmpty)
                                      acc.maskedUsername,
                                  ].join(' · '),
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
                          const Icon(
                            CupertinoIcons.play_fill,
                            size: 13,
                            color: AutoTestColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
      actions: <Widget>[
        AutoTestButton(
          label: 'Huỷ',
          variant: AutoTestButtonVariant.secondary,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(ctx).pop(
            const AccountPreflightDecision(AccountPreflightAction.cancel),
          ),
        ),
        if (result.matchingAccounts.isEmpty)
          AutoTestButton(
            label: 'Chọn TK',
            variant: AutoTestButtonVariant.tonal,
            size: AutoTestButtonSize.compact,
            onPressed: () => Navigator.of(ctx).pop(
              const AccountPreflightDecision(
                AccountPreflightAction.openSettings,
              ),
            ),
          ),
        AutoTestButton(
          label: 'Vẫn chạy',
          variant: AutoTestButtonVariant.primary,
          color: AutoTestColors.warning,
          size: AutoTestButtonSize.compact,
          onPressed: () => Navigator.of(ctx).pop(
            const AccountPreflightDecision(
              AccountPreflightAction.proceedAnyway,
            ),
          ),
        ),
      ],
    ),
  );
}
