import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';

/// Compact dark iOS-style 1-tap channel picker shown when tapping `Gửi nhanh`
/// with multiple Discord channels configured, preventing accidental sends to
/// the wrong channel.
Future<ReportChannelModel?> showQuickSendChannelSheet({
  required BuildContext context,
  required List<ReportChannelModel> channels,
  required Set<String> selectedIds,
}) {
  final List<ReportChannelModel> ordered = <ReportChannelModel>[
    ...channels.where((ReportChannelModel c) => selectedIds.contains(c.id)),
    ...channels.where((ReportChannelModel c) => !selectedIds.contains(c.id)),
  ];
  return showModalBottomSheet<ReportChannelModel>(
    context: context,
    backgroundColor: const Color(0xFF1C1C1E),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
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
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 8, 8),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.bolt_rounded,
                      size: 18,
                      color: Color(0xFF0A84FF),
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Gửi nhanh tới kênh nào?',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: Colors.white54,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Colors.white12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: ordered.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, indent: 16, color: Colors.white10),
                  itemBuilder: (_, int i) {
                    final ReportChannelModel ch = ordered[i];
                    final bool isLast = selectedIds.contains(ch.id);
                    return ListTile(
                      dense: true,
                      onTap: () => Navigator.of(ctx).pop(ch),
                      leading: Icon(
                        isLast ? Icons.star_rounded : Icons.tag_rounded,
                        size: 18,
                        color: isLast
                            ? const Color(0xFFFFCC00)
                            : const Color(0xFF0A84FF),
                      ),
                      title: Text(
                        ch.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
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
                                color: const Color(0xFF0A84FF)
                                    .withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Gần nhất',
                                style: TextStyle(
                                  color: Color(0xFF64D2FF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              size: 16,
                              color: Colors.white38,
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
