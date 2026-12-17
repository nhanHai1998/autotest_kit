import 'package:flutter/material.dart';

import '../../../theme/autotest_theme.dart';

/// Translucent sleek pill handle docked to the left or right screen edge.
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
        ? AutoTestColors.violet
        : (hasApiError || recording
            ? AutoTestColors.danger
            : AutoTestColors.primary);

    final BorderRadius radius = isRightSide
        ? const BorderRadius.horizontal(left: Radius.circular(14))
        : const BorderRadius.horizontal(right: Radius.circular(14));

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AutoTestColors.darkGlass.withValues(alpha: 0.88),
        borderRadius: radius,
        border: Border.all(
          color: accent.withValues(alpha: 0.70),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 10,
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
            size: 16,
            color: Colors.white.withValues(alpha: 0.90),
          ),
          const SizedBox(height: 3),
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
    );
  }
}
