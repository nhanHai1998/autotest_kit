import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';

/// Top floating pill shown briefly whenever QA records a step, displaying
/// whether the tapped widget has a Semantics Key (`Có Key` / `Thiếu Key`).
class OverlayLiveStepBanner extends StatelessWidget {
  const OverlayLiveStepBanner({
    super.key,
    required this.step,
    required this.topOffset,
  });

  final RecordedStepModel step;
  final double topOffset;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: topOffset,
      left: 16,
      right: 16,
      child: Semantics(
        container: true,
        identifier: SemanticsHitTester.internalOverlayId,
        child: IgnorePointer(
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 460),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1E).withValues(alpha: 0.90),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: step.expectsWidgetKey
                      ? (step.hasKey
                          ? const Color(0xFF34C759)
                          : const Color(0xFFFF9500))
                      : Colors.white24,
                  width: 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (step.expectsWidgetKey) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: (step.hasKey
                                    ? const Color(0xFF34C759)
                                    : const Color(0xFFFF9500))
                                .withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            step.hasKey ? 'Có Key' : 'Thiếu Key',
                            style: TextStyle(
                              color: step.hasKey
                                  ? const Color(0xFF30D158)
                                  : const Color(0xFFFFB340),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          'Bước ${step.stepIndex}: ${step.humanAction}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (step.hasKey) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      step.semanticsId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        color: Colors.white70,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Transient dark toast banner anchored below the status bar.
class OverlayQuickToastBanner extends StatelessWidget {
  const OverlayQuickToastBanner({
    super.key,
    required this.message,
    required this.topOffset,
  });

  final String message;
  final double topOffset;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: topOffset,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Material(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(12),
          elevation: 6,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 9,
            ),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Orange hint banner displayed while Assert Pin tap mode is active.
class OverlayAssertPinHintBanner extends StatelessWidget {
  const OverlayAssertPinHintBanner({
    super.key,
    required this.topOffset,
  });

  final double topOffset;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: topOffset,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Material(
          color: const Color(0xFFD97706),
          borderRadius: BorderRadius.circular(10),
          elevation: 4,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              '✓ Chạm vào chữ / số / nút bạn muốn kiểm tra ĐÚNG',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
