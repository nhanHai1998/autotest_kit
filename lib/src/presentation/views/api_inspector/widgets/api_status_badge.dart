import 'package:flutter/material.dart';

import '../../../../models/recorded_api_entry_model.dart';

/// Compact HTTP / Payload / Duplicate status pill for [ApiLogInspectorPage].
class ApiStatusBadge extends StatelessWidget {
  const ApiStatusBadge({super.key, required this.entry});

  final RecordedApiEntryModel entry;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final String label;
    if (entry.hasPayloadViolation) {
      bg = const Color(0xFF7C3AED);
      label = 'DATA';
    } else if (entry.hasApiError) {
      bg = const Color(0xFFDC2626);
      label = entry.statusCode > 0 ? '${entry.statusCode}' : 'ERR';
    } else if (entry.isDuplicate) {
      bg = const Color(0xFFD97706);
      label = 'DUP';
    } else {
      bg = const Color(0xFF16A34A);
      label = '${entry.statusCode}';
    }
    return Container(
      width: 44,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
