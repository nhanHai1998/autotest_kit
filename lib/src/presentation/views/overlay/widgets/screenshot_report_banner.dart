import 'package:flutter/material.dart';

/// Top floating banner shown right after the user takes an OS screenshot,
/// opening the drawing/note canvas directly so QA/Dev can annotate and quick-send.
class ScreenshotReportBanner extends StatelessWidget {
  const ScreenshotReportBanner({
    super.key,
    required this.topOffset,
    required this.onAnnotateAndSend,
    required this.onDismiss,
  });

  final double topOffset;
  final VoidCallback onAnnotateAndSend;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: topOffset,
      left: 12,
      right: 12,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Material(
            color: const Color(0xFF0F172A),
            elevation: 10,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.screenshot_rounded,
                    size: 18,
                    color: Color(0xFF38BDF8),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Vừa chụp màn hình',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 34),
                    ),
                    onPressed: onAnnotateAndSend,
                    icon: const Icon(Icons.draw_rounded, size: 16),
                    label: const Text(
                      'Vẽ & Gửi nhanh',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Color(0xFF94A3B8),
                    ),
                    onPressed: onDismiss,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
