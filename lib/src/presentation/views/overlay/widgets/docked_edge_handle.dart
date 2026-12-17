import 'package:flutter/material.dart';

/// Translucent slim handle docked to the left or right screen edge.
class DockedEdgeHandle extends StatelessWidget {
  const DockedEdgeHandle({
    super.key,
    required this.width,
    required this.height,
    required this.isRightSide,
    required this.recording,
    required this.hasApiError,
    required this.hasPayloadError,
  });

  final double width;
  final double height;
  final bool isRightSide;
  final bool recording;
  final bool hasApiError;
  final bool hasPayloadError;

  @override
  Widget build(BuildContext context) {
    final Color accent = hasPayloadError
        ? const Color(0xFF7C3AED)
        : (hasApiError || recording
            ? const Color(0xFFDF0000)
            : const Color(0xFF2563EB));

    final BorderRadius radius = isRightSide
        ? const BorderRadius.horizontal(left: Radius.circular(14))
        : const BorderRadius.horizontal(right: Radius.circular(14));

    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      elevation: 4,
      borderRadius: radius,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: accent.withValues(alpha: 0.55)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              isRightSide
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              size: 16,
              color: accent,
            ),
            const SizedBox(height: 2),
            Container(
              width: recording || hasApiError || hasPayloadError ? 8 : 4,
              height: recording || hasApiError || hasPayloadError ? 8 : 14,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
