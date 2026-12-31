import 'dart:convert';
import 'dart:io';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'autotest_custom_inspector.dart';
import 'autotest_runtime_settings.dart';

export 'autotest_custom_inspector.dart';
export 'autotest_runtime_settings.dart';

part 'autotest_kit_config_secrets.dart';
part 'autotest_kit_config_storage.dart';

/// Secure key-value storage hook for persisting sensitive QA credentials
/// (test account passwords, Git PATs, Jira/webhook tokens) outside plaintext
/// JSON files on disk — e.g. backed by `flutter_secure_storage`.
abstract class AutoTestSecretStore {
  const AutoTestSecretStore();

  Future<String?> read(String key);

  Future<void> write({required String key, required String value});

  Future<void> delete(String key);
}

/// Top-level configuration passed to `AutoTestKit.init(...)`.
class AutoTestKitConfig {
  const AutoTestKitConfig({
    this.enabled = defaultEnabled,
    this.appId = 'com.example.app',
    this.appName = 'Flutter App',
    this.environment = 'dev',
    this.appVersion = '',
    this.defaultTaskKey = defaultTaskKeyEnv,
    this.maxApiEntries = 50,
    this.maxFlutterErrors = 20,
    this.duplicateApiWindowMs = 500,
    this.slowApiThresholdMs = 3000,
    this.payloadValidators = const <AutoTestPayloadValidator>[],
    this.customInspectors = const <AutoTestCustomInspector>[],
    this.extraReporters = const <AutoTestReporter>[],
    this.benignApiErrorPatterns = const <String>[],
    this.sensitiveFieldKeys = defaultSensitiveKeys,
    this.initialSettings,
    this.metadataProvider,
    this.storageDirectoryProvider,
    this.secretStore,
    this.onSecretStoreError,
    this.aiPromptExamples = const <String>[],
    this.persistSecretsInPlaintext = false,
    this.currentRouteProvider,
    this.onNavigateToRoute,
    this.onResetStateBeforeCase,
    this.isLoggedInProvider,
    this.onEnsureLoggedIn,
    this.bundledSuiteJsonLoader,
    this.homeRoutes = const <String>[
      '/',
      '/home',
      '/home_page',
      '/dashboard',
      '/main',
    ],
    this.requireStartFromHome = false,
  });

  static const String _secretsStorageKey = 'autotest_kit_secrets_v1';

  /// Marks a [AutoTestSecretStore] whose last read failed, so the next write
  /// cannot overwrite the still-intact secrets blob with an incomplete one.
  static final Expando<bool> _hydrationFailed = Expando<bool>(
    'autotest_kit_hydration_failed',
  );

  /// Persisted file names under [resolveStorageDirectory] (wiped on revoke).
  static const List<String> persistedFileNames = <String>[
    'settings.json',
    'saved_cases.json',
    'baseline_screen_maps.json',
  ];

  /// Defaults to `--dart-define=AUTOTEST=true` so production builds without
  /// this define tree-shake / disable the toolkit cleanly.
  static const bool defaultEnabled = bool.fromEnvironment('AUTOTEST');

  /// Optional Jira task key injected at build time via
  /// `--dart-define=AUTOTEST_TASK_KEY=EPM-1234` so newly recorded cases
  /// auto-suggest `<TASK>_<NN>_<slug>`.
  static const String defaultTaskKeyEnv =
      String.fromEnvironment('AUTOTEST_TASK_KEY');

  static const List<String> defaultSensitiveKeys = <String>[
    'password',
    'passwd',
    'pwd',
    'secret',
    'token',
    'accessToken',
    'refreshToken',
    'authorization',
    'apiKey',
    'api_key',
    'pin',
    'otp',
  ];

  final bool enabled;
  final String appId;
  final String appName;
  final String environment;
  final String appVersion;
  final String defaultTaskKey;
  final int maxApiEntries;
  final int maxFlutterErrors;
  final int duplicateApiWindowMs;
  final int slowApiThresholdMs;
  final List<AutoTestPayloadValidator> payloadValidators;
  final List<AutoTestCustomInspector> customInspectors;
  final List<AutoTestReporter> extraReporters;
  final List<String> benignApiErrorPatterns;
  final List<String> sensitiveFieldKeys;
  final AutoTestRuntimeSettings? initialSettings;

  /// Optional callback returning app-specific session metadata (e.g., branch,
  /// tenant, logged-in user label).
  final Map<String, String> Function()? metadataProvider;

  /// Optional callback returning a persistent directory for saving local
  /// recordings and settings (defaults to `Directory.systemTemp`).
  final Future<Directory> Function()? storageDirectoryProvider;

  /// Optional secure key-value storage (e.g. `flutter_secure_storage`) used to
  /// store sensitive credentials (`TestAccountProfileModel.password`,
  /// `GitSuiteConfigModel.accessToken`, `jiraApiToken`, `ReportChannelModel`
  /// `apiToken`/`authHeader`) outside plaintext `settings.json`.
  final AutoTestSecretStore? secretStore;

  /// Called whenever [secretStore] fails to `read` / `write` / `delete`
  /// (operation name + error) so the host app can log it instead of silently
  /// losing credentials.
  final void Function(String operation, Object error)? onSecretStoreError;

  /// Full YAML test cases of the host project embedded in `_ai_prompt.md`
  /// under `## Ví dụ mẫu (EX)`, so an external AI imitates the real house
  /// style. Empty = use the built-in generic example.
  final List<String> aiPromptExamples;

  /// When `secretStore` is NOT provided, controls whether secrets may be
  /// written to plaintext `settings.json`. Defaults to `false` (safe default:
  /// secrets stay in RAM for the current session and are never written to
  /// plaintext disk unless explicitly opted in or backed by [secretStore]).
  final bool persistSecretsInPlaintext;

  /// Optional callback returning the active route name (e.g., `Get.currentRoute`).
  final String Function()? currentRouteProvider;

  /// Optional callback allowing [InAppReplayEngine] to navigate automatically
  /// to a saved case's starting route when QA triggers replay from a different
  /// screen. Return `true` if navigation was performed, or `false` if the route
  /// requires dynamic arguments so the HUD smoothly guides QA to open it.
  final Future<bool> Function(String targetRoute)? onNavigateToRoute;

  /// Optional clean-state hook invoked before each test case in a batch replay
  /// (after dismissing modals) so the host app can clear transient cart state,
  /// close drawers, or reset controllers to prevent cascade failures.
  final Future<void> Function(String nextCaseCode, bool previousFailed)?
      onResetStateBeforeCase;

  /// Optional callback returning whether the host app currently has an active
  /// authenticated user session. Used by [InAppReplayEngine] before batch runs
  /// to decide whether to trigger [onEnsureLoggedIn] or the saved login case.
  final bool Function()? isLoggedInProvider;

  /// Optional callback allowing the host app to programmatically log in (or
  /// verify/switch account) using the selected [TestAccountProfileModel] before
  /// running a batch test suite. Return `true` when the session is ready.
  final Future<bool> Function(TestAccountProfileModel account)?
      onEnsureLoggedIn;

  /// Optional loader returning the raw JSON string of a build-time bundled
  /// test suite asset (e.g. `() => rootBundle.loadString('assets/autotest_bundle.json')`).
  ///
  /// When provided, `AutoTestKit.init` automatically unpacks those pre-selected
  /// feature test cases into `SavedCasesStore` on app startup so testers can
  /// tap "Chạy lại" immediately with ZERO Git login or setup.
  final Future<String?> Function()? bundledSuiteJsonLoader;

  /// Canonical Home routes for validating that test cases start from Home.
  final List<String> homeRoutes;

  /// When `true`, `SessionReviewPage` & recording controls validate that the
  /// journey begins from one of [homeRoutes].
  final bool requireStartFromHome;

  /// Resolves a persistent storage directory without requiring native plugins:
  /// - Uses [storageDirectoryProvider] when supplied by the host app.
  /// - Android: promotes `<app>/cache` -> `<app>/files/autotest_kit` so saved
  ///   channels survive app restarts & OS cache purges.
  /// - iOS: promotes `<sandbox>/tmp` -> `<sandbox>/Library/Application Support/autotest_kit`.
  /// - macOS / Linux / Windows: uses `$HOME/.autotest_kit`.
  Future<Directory> resolveStorageDirectory() => _resolveStorageDirectory();

  /// Loads persisted runtime settings from disk (and hydrates sensitive
  /// credentials from [secretStore] when configured).
  ///
  /// If a legacy plaintext `settings.json` contains passwords or tokens while
  /// [secretStore] is attached, those secrets are migrated automatically into
  /// [secretStore] and scrubbed from `settings.json`.
  Future<AutoTestRuntimeSettings> loadSettings() => _loadSettings();

  /// Persists runtime settings locally on device.
  ///
  /// - When [secretStore] is configured: secrets are stored ONLY in
  ///   [secretStore] and stripped from plaintext `settings.json`.
  /// - When [secretStore] is `null` and [persistSecretsInPlaintext] is `false`
  ///   (the default): secrets remain in RAM for the current session and are
  ///   never written to plaintext `settings.json`.
  Future<void> saveSettings(AutoTestRuntimeSettings settings) =>
      _saveSettings(settings);

  /// Deletes every file this toolkit persisted (settings, saved cases,
  /// baseline screen maps) plus the secrets blob in [secretStore].
  ///
  /// Used when QA/Dev access is revoked so no test data or credentials stay
  /// on the device. Never throws.
  Future<void> wipePersistedData() => _wipePersistedData();
}
