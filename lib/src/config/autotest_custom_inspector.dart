import 'package:flutter/widgets.dart';

/// Host-app extension slot rendered inside the `autotest_kit` "Thêm" menu so
/// domain-specific tools (e.g. Print Job Viewer, Offline Outbox Inspector,
/// Cache Reset) integrate seamlessly without coupling the core kit to any app.
class AutoTestCustomInspector {
  const AutoTestCustomInspector({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.builder,
    this.icon,
    this.badgeCountProvider,
  });

  final String id;
  final String title;
  final String subtitle;
  final WidgetBuilder builder;
  final IconData? icon;
  final int Function()? badgeCountProvider;
}
