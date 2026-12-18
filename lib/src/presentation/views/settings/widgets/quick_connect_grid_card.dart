import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';

/// Quick-connect grid allowing 1-tap Webhook setup for Discord, Jira, Slack,
/// or Custom Webhooks.
class QuickConnectGridCard extends StatelessWidget {
  const QuickConnectGridCard({super.key, required this.onSelectKind});

  final ValueChanged<ReportChannelKind> onSelectKind;

  @override
  Widget build(BuildContext context) {
    return AutoTestCard(
      title: 'Kết nối nhanh kênh nhận báo cáo',
      subtitle: 'Chạm để dán Webhook, gửi thử & lưu trong 1 bước',
      icon: Icons.add_link_rounded,
      iconColor: AutoTestColors.discord,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth >= 520;
          final double itemWidth = wide
              ? (constraints.maxWidth - 30) / 4
              : (constraints.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: ReportChannelKind.values.map((ReportChannelKind k) {
              final Color accent = AutoTestColors.accentForChannel(k);
              final Color soft = AutoTestColors.softBgForChannel(k);
              return SizedBox(
                width: itemWidth,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onSelectKind(k),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AutoTestColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AutoTestColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: soft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                AutoTestColors.iconForChannel(k),
                                size: 18,
                                color: accent,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              Icons.add_circle_outline_rounded,
                              size: 18,
                              color: accent.withValues(alpha: 0.7),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          k.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AutoTestColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AutoTestColors.subtitleForChannel(k),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AutoTestColors.inkMuted,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
