import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/presentation/views/overlay/overlay_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/virtual_printer/virtual_printer_src.dart';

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
    currentRouteProvider: () => _recorder.currentRoute,
  );
  late final AutoTestActionRecorder _recorder = AutoTestActionRecorder(
    config: _config,
    apiInspector: _apiInspector,
  )..stepCount.addListener(scheduleSaveRecordingDraft);
  final NetworkChaosController _networkChaos = NetworkChaosController();
  late final AutoTestDioInterceptor _dioInterceptor = AutoTestDioInterceptor(
    _apiInspector,
    chaos: _networkChaos,
  );
  late final AutoTestRouteObserver _routeObserver =
      AutoTestRouteObserver(_recorder);
  late final SavedCasesStore _savedCases = SavedCasesStore(_config);
  final ScreenCatalogStore _screenCatalog = ScreenCatalogStore();
  AutoTestTaxonomyConfig _taxonomy = const AutoTestTaxonomyConfig();
  late final RecordingDraftStore _draftStore = RecordingDraftStore(
    directoryProvider: _config.storageDirectoryProvider,
  );
  late final BaselineScreenMapStore _baselineMaps =
      BaselineScreenMapStore(_config);
  late final SavedCasesRepository _savedCasesRepository =
      SavedCasesRepositoryImpl(store: _savedCases);
  late final InAppReplayEngine _replayer = InAppReplayEngine(
    recorder: _recorder,
    apiInspector: _apiInspector,
    store: _savedCases,
    baselineStore: _baselineMaps,
    readConfig: () => _config,
    readSettings: () => _settings,
  );
  late AutoTestReporterHub _reporterHub = _buildHub(_config);

  final ValueNotifier<AutoTestRuntimeSettings> settingsNotifier =
      ValueNotifier<AutoTestRuntimeSettings>(
    AutoTestRuntimeSettings.fromEnvironment(),
  );

  /// Monotonically incremented whenever the host app notifies `autotest_kit`
  /// that the user just took an OS screenshot (Android 14+ ScreenCaptureCallback
  /// or iOS `UIApplication.userDidTakeScreenshotNotification`).
  static final ValueNotifier<int> screenshotSignal = ValueNotifier<int>(0);

  /// Optional simulated system font scale override (`null` = device default,
  /// e.g. `1.25` or `1.5`) applied to the wrapped app inside [AutoTestKit.wrap]
  /// for quick overflow & responsive typography stress testing.
  static final ValueNotifier<double?> textScaleOverride =
      ValueNotifier<double?>(null);

  /// Cycles through `null (1.0x) -> 1.25x -> 1.5x -> null` for 1-tap UI stress
  /// testing from the floating control menu.
  static double? cycleTextScaleOverride() {
    final double? cur = textScaleOverride.value;
    final double? next = cur == null ? 1.25 : (cur < 1.4 ? 1.5 : null);
    textScaleOverride.value = next;
    return next;
  }

  /// Triggers the floating quick-report banner in [AutoTestFloatingOverlay]
  /// so QA/Dev can send or annotate a bug report immediately after taking an
  /// OS screenshot. Safe no-op when [isEnabled] is `false`.
  static void notifyScreenshotCaptured() {
    if (!isEnabled) return;
    screenshotSignal.value++;
  }

  static BugReportDraftModel? _pendingBugDraft;

  /// Last unsent Bug Report draft (kept in memory when QA/Dev exits `Báo lỗi`
  /// to inspect APIs or re-check the screen).
  static BugReportDraftModel? get pendingBugDraft => _pendingBugDraft;

  static void savePendingBugDraft(BugReportDraftModel? draft) {
    final ui.Image? prevImg = _pendingBugDraft?.capturedImage;
    if (prevImg != null && !identical(prevImg, draft?.capturedImage)) {
      prevImg.dispose();
    }
    _pendingBugDraft = draft;
  }

  static void clearPendingBugDraft() => savePendingBugDraft(null);

  final AutoTestToastHistory _toastHistory = AutoTestToastHistory();
  Future<void>? _lifecycleTail;

  static bool get isEnabled => instance._config.enabled;
  static AutoTestKitConfig get config => instance._config;
  static AutoTestRuntimeSettings get settings => instance._settings;
  static ScreenCatalogStore get screenCatalog => instance._screenCatalog;
  static AutoTestTaxonomyConfig get taxonomy => instance._taxonomy;
  static RecordingDraftStore get draftStore => instance._draftStore;

  /// Validates whether [steps] (or current recorder route) starts from one of
  /// [AutoTestKitConfig.homeRoutes].
  static HomeRouteValidationResult validateStartFromHome({
    List<RecordedStepModel>? steps,
    String? fallbackRoute,
  }) {
    return HomeRouteValidator.validateSteps(
      steps: steps ?? instance._recorder.steps,
      fallbackRoute: fallbackRoute ?? instance._recorder.currentRoute,
      homeRoutes: instance._config.homeRoutes,
    );
  }

  /// Auto-saves the current in-progress recording steps to disk for crash
  /// recovery.
  static void scheduleSaveRecordingDraft() {
    final AutoTestActionRecorder rec = instance._recorder;
    if (!rec.isRecording.value || rec.steps.isEmpty) return;
    instance._draftStore.scheduleSave(
      RecordingDraftModel(
        startedAtIso: rec.startedAtIso,
        savedAtIso: DateTime.now().toIso8601String(),
        route: rec.currentRoute,
        draftTitle: rec.draftTitle,
        draftExpected: rec.draftExpected,
        draftGroupName: rec.draftGroupName,
        draftParentCaseCode: rec.draftParentCaseCode,
        steps: List<RecordedStepModel>.unmodifiable(rec.steps),
      ),
    );
  }

  /// Loads any persisted unfinished recording draft left over after an app exit.
  static Future<RecordingDraftModel?> loadRecordingDraft() =>
      instance._draftStore.loadDraft();

  /// Clears any persisted recording draft after saving or discarding.
  static Future<void> clearRecordingDraft() =>
      instance._draftStore.clearDraft();
  static AutoTestApiInspector get apiInspector => instance._apiInspector;
  static NetworkChaosController get networkChaos => instance._networkChaos;
  static AutoTestActionRecorder get recorder => instance._recorder;
  static AutoTestToastHistory get toastHistory => instance._toastHistory;

  /// Optional callback provided by the host app to expose live in-memory
  /// store configurations and user permissions (zero extra API calls) so QA
  /// can attach `NẾU → THÌ` conditions from any screen without visiting
  /// Settings first.
  static List<AppConfigConditionItem> Function()? appConfigProvider;

  /// Returns the current live app configurations & permissions (empty if the
  /// host app did not register [appConfigProvider]).
  static List<AppConfigConditionItem> getCurrentAppConfigs() {
    final List<AppConfigConditionItem> Function()? provider = appConfigProvider;
    if (provider == null) return const <AppConfigConditionItem>[];
    try {
      return provider();
    } on Object {
      return const <AppConfigConditionItem>[];
    }
  }

  /// Resolves live app configurations & permissions into a `key -> value` map
  /// for [StepConditionEvaluator].
  static Map<String, String> resolveAppConfigVariables() {
    final List<AppConfigConditionItem> items = getCurrentAppConfigs();
    if (items.isEmpty) return const <String, String>{};
    return <String, String>{
      for (final AppConfigConditionItem item in items) item.key: item.value,
    };
  }

  /// Records a transient toast/notification from the host app so QA can pin
  /// and replay toast assertions even after the toast disappears in 2 seconds.
  static void recordToast({
    required String message,
    String type = 'info',
  }) {
    if (!isEnabled) return;
    instance._toastHistory.record(
      message: message,
      type: type,
      route: instance._recorder.currentRoute,
    );
  }
  static AutoTestDioInterceptor get dioInterceptor => instance._dioInterceptor;
  static AutoTestRouteObserver get routeObserver => instance._routeObserver;
  static AutoTestReporterHub get reporterHub => instance._reporterHub;
  static SavedCasesStore get savedCases => instance._savedCases;
  static BaselineScreenMapStore get baselineMaps => instance._baselineMaps;
  static SavedCasesRepository get savedCasesRepository =>
      instance._savedCasesRepository;
  static InAppReplayEngine get replayer => instance._replayer;

  /// Serializes lifecycle transitions (`init` / `disable`) in strict FIFO
  /// order so concurrent or repeated calls never race or corrupt state, while
  /// releasing the tail reference when idle (safe across test Zones).
  Future<void> _enqueueLifecycle(Future<void> Function() action) {
    final Future<void>? previous = _lifecycleTail;
    final Completer<void> done = Completer<void>();
    final Future<void> current = done.future;
    _lifecycleTail = current;

    () async {
      if (previous != null) {
        try {
          await previous;
        } on Object {
          // Continue serialized queue even if a prior transition threw.
        }
      }
      try {
        await action();
        done.complete();
      } on Object catch (err, st) {
        done.completeError(err, st);
      } finally {
        if (identical(_lifecycleTail, current)) {
          _lifecycleTail = null;
        }
      }
    }();

    return current;
  }

  /// Initializes the toolkit with [config] and loads locally saved settings.
  ///
  /// Idempotent and serialized: safe to call multiple times or concurrently.
  /// Passing a [config] with `enabled == false` performs a clean [disable].
  static Future<void> init(AutoTestKitConfig config) {
    return instance._enqueueLifecycle(() async {
      if (!config.enabled) {
        instance._disableInternal(config);
        return;
      }

      instance._config = config;
      instance._apiInspector.updateConfig(config);
      instance._recorder.updateConfig(config);
      instance._reporterHub = _buildHub(config);

      instance._recorder.installFlutterErrorHook();
      final AutoTestRuntimeSettings loaded = await config.loadSettings();
      instance._settings = loaded;
      instance.settingsNotifier.value = loaded;
      await instance._savedCases.init(config);
      await instance._baselineMaps.init(config);
      await instance._syncBundledSuite(config);
    });
  }

  /// Cleanly disables the toolkit at runtime (e.g. when a QA/Dev access token
  /// is revoked or expires):
  /// - Stops any active replay queue and recorder session.
  /// - Restores the original [FlutterError.onError] handler.
  /// - Clears captured API logs, Flutter errors, and in-memory stores.
  /// - Resets runtime settings and config to `enabled: false`.
  ///
  /// With [wipeStorage] `true` (use when access is REVOKED) it additionally
  /// deletes persisted settings, saved cases, baseline maps and the secrets
  /// blob from disk / [AutoTestKitConfig.secretStore].
  static Future<void> disable({bool wipeStorage = false}) {
    return instance._enqueueLifecycle(() async {
      final AutoTestKitConfig previous = instance._config;
      instance._disableInternal(const AutoTestKitConfig(enabled: false));
      if (wipeStorage) {
        await previous.wipePersistedData();
      }
    });
  }

  void _disableInternal(AutoTestKitConfig disabledConfig) {
    _replayer.stop();
    _recorder.shutdown();
    _apiInspector.clear();
    _networkChaos.reset();
    unawaited(VirtualPrinterHub.instance.stopAll());
    textScaleOverride.value = null;
    _savedCases.releaseMemory();
    _baselineMaps.releaseMemory();
    clearPendingBugDraft();

    _config = disabledConfig;
    _apiInspector.updateConfig(disabledConfig);
    _recorder.updateConfig(disabledConfig);
    _reporterHub = _buildHub(disabledConfig);

    const AutoTestRuntimeSettings empty = AutoTestRuntimeSettings();
    _settings = empty;
    settingsNotifier.value = empty;
  }

  Future<void> _syncBundledSuite(AutoTestKitConfig config) async {
    final Future<String?> Function()? loader = config.bundledSuiteJsonLoader;
    if (loader == null) return;
    try {
      final String? rawJson = await loader();
      if (rawJson == null || rawJson.trim().isEmpty) return;
      _screenCatalog.loadFromBundleJson(rawJson);
      final AutoTestTaxonomyConfig tax =
          AutoTestTaxonomyConfig.fromBundleJson(rawJson);
      if (tax.squadOrder.isNotEmpty || tax.businessTypes.isNotEmpty) {
        _taxonomy = tax;
      }
      final List<SavedTestCaseModel> bundled =
          AutoTestBundledSuiteLoader.parseBundleJson(rawJson);
      await _savedCases.syncBundledCases(bundled);
      final Map<String, ScreenSnapshotModel> bundledMaps =
          AutoTestBundledSuiteLoader.parseScreenMapsJson(rawJson);
      if (bundledMaps.isNotEmpty) {
        await _baselineMaps.saveMany(bundledMaps, overwriteExisting: false);
      }
    } on Object {
      // Never block app startup if optional bundle asset is absent or malformed.
    }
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
