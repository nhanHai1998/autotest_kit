import 'package:flutter/material.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// iOS Assistive-style translucent pill grabber docked to the screen edge.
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
        ? const Color(0xFFBF5AF2)
        : (hasApiError || recording
            ? AutoTestColors.danger
            : AutoTestColors.primary);

    final BorderRadius radius = isRightSide
        ? const BorderRadius.horizontal(left: Radius.circular(16))
        : const BorderRadius.horizontal(right: Radius.circular(16));

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AutoTestColors.darkGlass.withValues(alpha: 0.84),
        borderRadius: radius,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 0.8,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            isRightSide
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            size: 15,
            color: Colors.white.withValues(alpha: 0.90),
          ),
          const SizedBox(height: 3),
          Container(
            width: recording || hasApiError || hasPayloadError ? 7 : 3.5,
            height: recording || hasApiError || hasPayloadError ? 7 : 16,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ],
      ),
    );
  }
}
