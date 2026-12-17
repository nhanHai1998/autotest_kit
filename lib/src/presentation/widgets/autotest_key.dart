import 'package:flutter/widgets.dart';

/// Lightweight helper widget for attaching a deterministic Semantics
/// `identifier` to any widget when integrating `autotest_kit` into a new app.
class AutoTestKey extends StatelessWidget {
  const AutoTestKey({
    super.key,
    required this.id,
    required this.child,
    this.enabled = defaultEnabled,
    this.label,
  });

  static const bool defaultEnabled = bool.fromEnvironment('AUTOTEST');

  final String id;
  final Widget child;
  final bool enabled;
  final String? label;

  @override
  Widget build(BuildContext context) {
    if (!enabled || id.isEmpty) return child;
    return Semantics(
      identifier: id,
      label: label,
      child: child,
    );
  }
}
