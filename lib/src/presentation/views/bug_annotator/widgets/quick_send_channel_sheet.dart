import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Clean light iOS-style 1-tap channel picker shown when no channel has been
/// selected yet, preventing accidental sends to the wrong Discord channel.
Future<ReportChannelModel?> showQuickSendChannelSheet({
  required BuildContext context,
  required List<ReportChannelModel> channels,
  required Set<String> selectedIds,
  bool isFirstTime = false,
}) {
  final List<ReportChannelModel> ordered = isFirstTime
      ? List<ReportChannelModel>.of(channels)
      : <ReportChannelModel>[
          ...channels.where((ReportChannelModel c) => selectedIds.contains(c.id)),
          ...channels.where((ReportChannelModel c) => !selectedIds.contains(c.id)),
        ];
  return showModalBottomSheet<ReportChannelModel>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (BuildContext ctx) {
      final double maxH = MediaQuery.sizeOf(ctx).height * 0.62;
      return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 8, 8),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.bolt_rounded,
                      size: 20,
                      color: AutoTestColors.primary,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Chọn kênh nhận báo lỗi',
                        style: TextStyle(
                          color: AutoTestColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: AutoTestColors.inkSecondary,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              if (isFirstTime)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Row(
                    children: <Widget>[
                      Icon(
                        Icons.info_outline_rounded,
                        size: 17,
                        color: Color(0xFFD97706),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Lần đầu gửi — Hãy chọn đúng kênh của bạn/Dev (sẽ tự nhớ cho những lần sau).',
                          style: TextStyle(
                            color: Color(0xFF92400E),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: ordered.length,
                  separatorBuilder: (_, __) => const Divider(
                    height: 1,
                    indent: 16,
                    color: Color(0xFFE5E7EB),
                  ),
                  itemBuilder: (_, int i) {
                    final ReportChannelModel ch = ordered[i];
                    final bool isLast = !isFirstTime && selectedIds.contains(ch.id);
                    return ListTile(
                      dense: true,
                      onTap: () => Navigator.of(ctx).pop(ch),
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: isLast
                            ? const Color(0xFFFEF3C7)
                            : AutoTestColors.primarySoft,
                        child: Icon(
                          isLast ? Icons.star_rounded : Icons.tag_rounded,
                          size: 16,
                          color: isLast
                              ? const Color(0xFFD97706)
                              : AutoTestColors.primary,
                        ),
                      ),
                      title: Text(
                        ch.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AutoTestColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: isLast
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AutoTestColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Gần nhất',
                                style: TextStyle(
                                  color: AutoTestColors.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: AutoTestColors.inkSecondary,
                            ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
