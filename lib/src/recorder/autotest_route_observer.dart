import 'package:flutter/widgets.dart';

import 'autotest_action_recorder.dart';

/// Optional [NavigatorObserver] reporting route transitions into
/// [AutoTestActionRecorder].
class AutoTestRouteObserver extends NavigatorObserver {
  AutoTestRouteObserver(this.recorder);

  final AutoTestActionRecorder recorder;

  void _notify(Route<dynamic>? route) {
    if (!recorder.isEnabled) return;
    final String? name = route?.settings.name;
    if (name != null && name.isNotEmpty) {
      recorder.recordRouteChange(name);
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _notify(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _notify(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _notify(previousRoute);
  }
}
