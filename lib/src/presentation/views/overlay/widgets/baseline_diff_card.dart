import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Compact iOS-styled card inside `KeyXrayOverlay` showing live diff results
/// between the current screen's Semantics Key map and its saved Baseline.
class BaselineDiffCard extends StatelessWidget {
  const BaselineDiffCard({
    super.key,
    required this.diff,
    required this.onUpdateBaseline,
    required this.onClose,
  });

  final ScreenMapDiffModel diff;
  final VoidCallback onUpdateBaseline;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AutoTestColors.surface,
      borderRadius: BorderRadius.circular(18),
      elevation: 10,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AutoTestColors.border),
        ),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
              child: Row(
                children: <Widget>[
                  Icon(
                    diff.hasRegression
                        ? CupertinoIcons.exclamationmark_triangle_fill
                        : CupertinoIcons.checkmark_shield_fill,
                    size: 20,
                    color: diff.hasRegression
                        ? AutoTestColors.danger
                        : AutoTestColors.success,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'So sánh Map Key Bản chuẩn',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.ink,
                          ),
                        ),
                        Text(
                          '${diff.screenKey} · ${diff.summaryLine}',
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
                  AutoTestIconButton(
                    onPressed: onClose,
                    icon: CupertinoIcons.xmark,
                    size: 28,
                    iconSize: 13.5,
                    color: AutoTestColors.inkSecondary,
                    backgroundColor: AutoTestColors.fillTertiary,
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AutoTestColors.border),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: <Widget>[
                  if (!diff.hasBaseline)
                    const Text(
                      'Màn này chưa có Bản chuẩn. Bấm "Lưu làm Bản chuẩn" bên dưới để chốt map Key hiện tại làm mốc so sánh cho các bản build sau.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AutoTestColors.inkSecondary,
                        height: 1.45,
                      ),
                    )
                  else ...<Widget>[
                    if (!diff.hasRegression && diff.addedKeys.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AutoTestColors.successSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '✅ Khớp 100% Bản chuẩn (${diff.currentKeyCount} Key, không mất Key, không lệch chữ).',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AutoTestColors.success,
                          ),
                        ),
                      ),
                    if (diff.missingKeys.isNotEmpty) ...<Widget>[
                      _SectionTitle(
                        label: '🔴 Mất Key (${diff.missingKeys.length})',
                        color: AutoTestColors.danger,
                      ),
                      const SizedBox(height: 6),
                      ...diff.missingKeys.map(
                        (String k) => _DiffItemRow(
                          badge: 'Mất',
                          badgeColor: AutoTestColors.danger,
                          badgeBg: AutoTestColors.dangerSoft,
                          title: k,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (diff.changedLabels.isNotEmpty) ...<Widget>[
                      _SectionTitle(
                        label:
                            '🟡 Đổi / Mất chữ (${diff.changedLabels.length})',
                        color: AutoTestColors.warning,
                      ),
                      const SizedBox(height: 6),
                      ...diff.changedLabels.map(
                        (ScreenLabelChangeModel ch) => _DiffItemRow(
                          badge: 'Đổi chữ',
                          badgeColor: AutoTestColors.warning,
                          badgeBg: AutoTestColors.warningSoft,
                          title: ch.key,
                          subtitle:
                              'Chuẩn: "${ch.baselineLabel}" → Mới: "${ch.currentLabel.isEmpty ? '(trống)' : ch.currentLabel}"',
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (diff.addedKeys.isNotEmpty) ...<Widget>[
                      _SectionTitle(
                        label: '🟢 Key mới thêm (${diff.addedKeys.length})',
                        color: AutoTestColors.success,
                      ),
                      const SizedBox(height: 6),
                      ...diff.addedKeys.map(
                        (String k) => _DiffItemRow(
                          badge: 'Mới',
                          badgeColor: AutoTestColors.success,
                          badgeBg: AutoTestColors.successSoft,
                          title: k,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const Divider(height: 0.5, thickness: 0.5, color: AutoTestColors.divider),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: AutoTestButton(
                      label: 'Đóng',
                      variant: AutoTestButtonVariant.secondary,
                      expanded: true,
                      onPressed: onClose,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: AutoTestButton(
                      label: diff.hasBaseline
                          ? 'Cập nhật Bản chuẩn'
                          : 'Lưu làm Bản chuẩn',
                      icon: CupertinoIcons.checkmark_seal_fill,
                      variant: AutoTestButtonVariant.primary,
                      expanded: true,
                      onPressed: onUpdateBaseline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    );
  }
}

class _DiffItemRow extends StatelessWidget {
  const _DiffItemRow({
    required this.badge,
    required this.badgeColor,
    required this.badgeBg,
    required this.title,
    this.subtitle = '',
  });

  final String badge;
  final Color badgeColor;
  final Color badgeBg;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AutoTestColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AutoTestColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: badgeColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                    color: AutoTestColors.ink,
                  ),
                ),
                if (subtitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AutoTestColors.inkSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
