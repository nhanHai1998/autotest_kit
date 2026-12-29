import 'package:autotest_kit/src/models/models_src.dart';

/// Result of checking whether a test case or current screen starts at a
/// configured Home route.
class HomeRouteValidationResult {
  const HomeRouteValidationResult({
    required this.isValid,
    required this.actualRoute,
    required this.expectedHomeRoutes,
    this.message = '',
  });

  final bool isValid;
  final String actualRoute;
  final List<String> expectedHomeRoutes;
  final String message;
}

/// Validates that recorded test cases begin from a canonical Home route so
/// every case in the shared suite is self-contained and replayable from Home.
class HomeRouteValidator {
  const HomeRouteValidator._();

  static const List<String> defaultHomeRoutes = <String>[
    '/',
    '/home',
    '/home_page',
    '/dashboard',
    '/main',
  ];

  static String _norm(String route) {
    final String trimmed = route.trim().toLowerCase();
    if (trimmed.isEmpty) return '/';
    final String noQuery = trimmed.split('?').first;
    if (noQuery.length > 1 && noQuery.endsWith('/')) {
      return noQuery.substring(0, noQuery.length - 1);
    }
    return noQuery;
  }

  /// Returns `true` when [route] matches any entry in [homeRoutes].
  static bool isHomeRoute(
    String route, {
    List<String> homeRoutes = defaultHomeRoutes,
  }) {
    final String actual = _norm(route);
    for (final String candidate in homeRoutes) {
      if (_norm(candidate) == actual) return true;
    }
    return false;
  }

  /// Validates the starting route of [steps] (or [fallbackRoute] when empty).
  static HomeRouteValidationResult validateSteps({
    required List<RecordedStepModel> steps,
    String fallbackRoute = '',
    List<String> homeRoutes = defaultHomeRoutes,
  }) {
    final String firstRoute = steps.isNotEmpty
        ? steps.first.route
        : fallbackRoute;
    final bool ok = isHomeRoute(firstRoute, homeRoutes: homeRoutes);
    if (ok) {
      return HomeRouteValidationResult(
        isValid: true,
        actualRoute: firstRoute,
        expectedHomeRoutes: homeRoutes,
      );
    }
    return HomeRouteValidationResult(
      isValid: false,
      actualRoute: firstRoute.isEmpty ? '(không xác định)' : firstRoute,
      expectedHomeRoutes: homeRoutes,
      message:
          'Test case cần bắt đầu từ màn Home (${homeRoutes.join(', ')}), hiện đang ở "${firstRoute.isEmpty ? '(trống)' : firstRoute}".',
    );
  }
}
