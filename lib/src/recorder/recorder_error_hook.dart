import 'package:flutter/foundation.dart';

/// Installs and cleanly restores [FlutterError.onError] while buffering recent
/// framework exceptions for session & bug reports.
class RecorderErrorHook {
  RecorderErrorHook({
    required this.currentRouteProvider,
    required this.maxErrorsProvider,
  });

  final String Function() currentRouteProvider;
  final int Function() maxErrorsProvider;

  final ValueNotifier<int> errorCount = ValueNotifier<int>(0);
  final List<String> _errors = <String>[];

  FlutterExceptionHandler? _previousHandler;
  FlutterExceptionHandler? _installedHandler;
  bool _installed = false;

  List<String> get errors => List<String>.unmodifiable(_errors);

  void install() {
    if (_installed) return;
    _installed = true;
    final FlutterExceptionHandler? previous = FlutterError.onError;
    _previousHandler = previous;
    void handler(FlutterErrorDetails details) {
      if (!_installed) {
        previous?.call(details);
        return;
      }
      final String summary = details.exceptionAsString().trim();
      final String entry =
          '[${DateTime.now().toIso8601String()}] [route:${currentRouteProvider()}] $summary';
      _errors.add(entry);
      final int maxErr = maxErrorsProvider();
      final int limit = maxErr > 0 ? maxErr : 20;
      while (_errors.length > limit) {
        _errors.removeAt(0);
      }
      errorCount.value = _errors.length;
      previous?.call(details);
    }

    _installedHandler = handler;
    FlutterError.onError = handler;
  }

  void uninstall() {
    if (!_installed) return;
    _installed = false;
    if (identical(FlutterError.onError, _installedHandler)) {
      FlutterError.onError = _previousHandler;
    }
    _installedHandler = null;
    _previousHandler = null;
  }

  void clear() {
    _errors.clear();
    errorCount.value = 0;
  }

  void dispose() {
    uninstall();
    errorCount.dispose();
  }
}
