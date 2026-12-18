import 'dart:async';

import 'package:flutter/widgets.dart';

import 'config/autotest_kit_config.dart';
import 'data/repositories/saved_cases_repository_impl.dart';
import 'domain/repositories/saved_cases_repository.dart';
import 'network/autotest_api_inspector.dart';
import 'presentation/views/overlay/autotest_floating_overlay.dart';
import 'recorder/autotest_action_recorder.dart';
import 'recorder/autotest_route_observer.dart';
import 'replay/in_app_replay_engine.dart';
import 'reporters/autotest_reporter.dart';
import 'reporters/discord_webhook_reporter.dart';
import 'reporters/jira_issue_reporter.dart';
import 'reporters/local_file_reporter.dart';
import 'storage/saved_cases_store.dart';

/// Main entry point for `autotest_kit`.
///
/// Typical 3-step integration in any Flutter app:
/// ```dart
/// // 1. Initialize once at startup (safe no-op when enabled == false)
/// await AutoTestKit.init(
///   AutoTestKitConfig(
///     appId: 'com.example.pos',
///     appName: 'My POS',
///     payloadValidators: [MyBillPayloadValidator()],
///   ),
/// );
///
/// // 2. Attach Dio interceptor (optional, enables API & Payload guard)
/// if (AutoTestKit.isEnabled) {
///   dio.interceptors.add(AutoTestKit.dioInterceptor);
/// }
///
/// // 3. Wrap app root (in MaterialApp.builder)
/// builder: (context, child) => AutoTestKit.wrap(child: child!),
/// ```
class AutoTestKit {
  AutoTestKit._();

  static final AutoTestKit instance = AutoTestKit._();

  AutoTestKitConfig _config = const AutoTestKitConfig();
  AutoTestRuntimeSettings _settings = AutoTestRuntimeSettings.fromEnvironment();
  late final AutoTestApiInspector _apiInspector = AutoTestApiInspector(
    config: _config,
  );
  late final AutoTestActionRecorder _recorder = AutoTestActionRecorder(
    config: _config,
    apiInspector: _apiInspector,
  );
  late final AutoTestDioInterceptor _dioInterceptor =
      AutoTestDioInterceptor(_apiInspector);
  late final AutoTestRouteObserver _routeObserver =
      AutoTestRouteObserver(_recorder);
  late final SavedCasesStore _savedCases = SavedCasesStore(_config);
  late final SavedCasesRepository _savedCasesRepository =
      SavedCasesRepositoryImpl(store: _savedCases);
  late final InAppReplayEngine _replayer = InAppReplayEngine(
    recorder: _recorder,
    apiInspector: _apiInspector,
    store: _savedCases,
  );
  late AutoTestReporterHub _reporterHub = _buildHub(_config);

  final ValueNotifier<AutoTestRuntimeSettings> settingsNotifier =
      ValueNotifier<AutoTestRuntimeSettings>(
    AutoTestRuntimeSettings.fromEnvironment(),
  );

  static bool get isEnabled => instance._config.enabled;
  static AutoTestKitConfig get config => instance._config;
  static AutoTestRuntimeSettings get settings => instance._settings;
  static AutoTestApiInspector get apiInspector => instance._apiInspector;
  static AutoTestActionRecorder get recorder => instance._recorder;
  static AutoTestDioInterceptor get dioInterceptor => instance._dioInterceptor;
  static AutoTestRouteObserver get routeObserver => instance._routeObserver;
  static AutoTestReporterHub get reporterHub => instance._reporterHub;
  static SavedCasesStore get savedCases => instance._savedCases;
  static SavedCasesRepository get savedCasesRepository =>
      instance._savedCasesRepository;
  static InAppReplayEngine get replayer => instance._replayer;

  /// Initializes the toolkit with [config] and loads locally saved settings.
  static Future<void> init(AutoTestKitConfig config) async {
    instance._config = config;
    instance._apiInspector.updateConfig(config);
    instance._recorder.updateConfig(config);
    instance._reporterHub = _buildHub(config);

    if (!config.enabled) return;

    instance._recorder.installFlutterErrorHook();
    final AutoTestRuntimeSettings loaded = await config.loadSettings();
    instance._settings = loaded;
    instance.settingsNotifier.value = loaded;
    await instance._savedCases.init(config);
  }

  /// Updates and persists runtime settings (Tester name, Discord, Jira).
  static Future<void> saveSettings(AutoTestRuntimeSettings next) async {
    instance._settings = next;
    instance.settingsNotifier.value = next;
    await instance._config.saveSettings(next);
  }

  /// Wraps [child] with the floating edge-docked recorder & bug annotator
  /// overlay when [enabled] (defaults to [isEnabled]) is `true`; returns
  /// [child] untouched otherwise with zero overhead.
  static Widget wrap({
    required Widget child,
    bool? enabled,
    GlobalKey<NavigatorState>? navigatorKey,
  }) {
    final bool active = enabled ?? instance._config.enabled;
    if (!active) return child;
    return AutoTestFloatingOverlay(
      navigatorKey: navigatorKey,
      child: child,
    );
  }

  static AutoTestReporterHub _buildHub(AutoTestKitConfig config) {
    return AutoTestReporterHub(
      localReporter: LocalFileReporter(config),
      jiraReporter: const JiraIssueReporter(),
      discordReporter: const DiscordWebhookReporter(),
      extraReporters: config.extraReporters,
    );
  }
}
