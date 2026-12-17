import 'package:flutter/material.dart';

/// Compact circular floating badge when undocked from the screen edge.
class FloatingBubbleBadge extends StatelessWidget {
  const FloatingBubbleBadge({
    super.key,
    required this.size,
    required this.recording,
    required this.steps,
    required this.apiErrs,
    required this.dataErrs,
  });

  final double size;
  final bool recording;
  final int steps;
  final int apiErrs;
  final int dataErrs;

  @override
  Widget build(BuildContext context) {
    final Color bg = dataErrs > 0
        ? const Color(0xFF7C3AED)
        : (recording || apiErrs > 0
            ? const Color(0xFFDF0000)
            : const Color(0xFF1D4ED8));
    return Material(
      color: bg,
      shape: const CircleBorder(),
      elevation: 6,
      child: SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Text(
            dataErrs > 0
                ? 'DATA'
                : (recording ? '●$steps' : (apiErrs > 0 ? 'API!' : 'QA')),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
