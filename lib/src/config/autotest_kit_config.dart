import 'dart:convert';
import 'dart:io';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';

/// Runtime settings persisted locally on the device (or seeded from
/// `--dart-define` / `--dart-define-from-file=.env.autotest.json`).
///
/// Testers never need to log in repeatedly — enter a name once (or configure
/// via build-time defines) and start reporting immediately.
class AutoTestRuntimeSettings {
  const AutoTestRuntimeSettings({
    this.testerName = '',
    this.discordChannelName = '',
    this.discordWebhookUrl = '',
    this.jiraBaseUrl = '',
    this.jiraProjectKey = '',
    this.jiraIssueType = 'Bug',
    this.jiraEmail = '',
    this.jiraApiToken = '',
    this.jiraAutomationWebhookUrl = '',
    this.channels = const <ReportChannelModel>[],
    this.gitConfig = const GitSuiteConfigModel(),
    this.testAccounts = const <TestAccountProfileModel>[],
    this.activeAccountId = '',
    this.loginCaseId = '',
  });

  factory AutoTestRuntimeSettings.fromEnvironment() {
    final List<TestAccountProfileModel> envAccounts =
        TestAccountProfileModel.listFromEnvironment();
    final List<ReportChannelModel> envChannels = parseChannelsFromJsonString(
      const String.fromEnvironment('AUTOTEST_CHANNELS_JSON'),
    );
    const String singleWebhook = String.fromEnvironment(
      'AUTOTEST_DISCORD_WEBHOOK',
    );
    const String singleChannelName = String.fromEnvironment(
      'AUTOTEST_DISCORD_CHANNEL',
    );
    return AutoTestRuntimeSettings(
      testerName: const String.fromEnvironment('AUTOTEST_TESTER_NAME'),
      discordChannelName: singleChannelName.isNotEmpty
          ? singleChannelName
          : (envChannels.isNotEmpty ? envChannels.first.name : ''),
      discordWebhookUrl: singleWebhook.isNotEmpty
          ? singleWebhook
          : (envChannels.isNotEmpty ? envChannels.first.url : ''),
      jiraBaseUrl: const String.fromEnvironment('AUTOTEST_JIRA_BASE_URL'),
      jiraProjectKey: const String.fromEnvironment('AUTOTEST_JIRA_PROJECT_KEY'),
      jiraIssueType: const String.fromEnvironment(
        'AUTOTEST_JIRA_ISSUE_TYPE',
        defaultValue: 'Bug',
      ),
      jiraEmail: const String.fromEnvironment('AUTOTEST_JIRA_EMAIL'),
      jiraApiToken: const String.fromEnvironment('AUTOTEST_JIRA_API_TOKEN'),
      jiraAutomationWebhookUrl: const String.fromEnvironment(
        'AUTOTEST_JIRA_AUTOMATION_WEBHOOK',
      ),
      channels: List<ReportChannelModel>.unmodifiable(envChannels),
      gitConfig: GitSuiteConfigModel.fromEnvironment(),
      testAccounts: envAccounts,
      activeAccountId: envAccounts.isNotEmpty ? envAccounts.first.id : '',
    );
  }

  /// Parses build-time `AUTOTEST_CHANNELS_JSON` (a JSON array of channel maps
  /// `{id, kind, name, url, enabledByDefault}`) into strongly-typed models.
  static List<ReportChannelModel> parseChannelsFromJsonString(String rawJson) {
    final String trimmed = rawJson.trim();
    if (trimmed.isEmpty) return const <ReportChannelModel>[];
    try {
      final Object? decoded = jsonDecode(trimmed);
      if (decoded is! List<Object?>) return const <ReportChannelModel>[];
      final List<ReportChannelModel> out = <ReportChannelModel>[];
      for (var i = 0; i < decoded.length; i++) {
        final Object? item = decoded[i];
        if (item is! Map<Object?, Object?>) continue;
        final Map<String, Object?> map = item.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        );
        final String url =
            (map['url'] is String ? map['url']! as String : '').trim();
        if (url.isEmpty) continue;
        final String id =
            (map['id'] is String ? map['id']! as String : '').trim().isNotEmpty
                ? (map['id']! as String).trim()
                : 'env_ch_$i';
        final ReportChannelModel parsed = ReportChannelModel.fromJson(
          <String, Object?>{
            ...map,
            'id': id,
            'kind': map['kind'] ?? ReportChannelKind.discord.value,
          },
        );
        if (parsed.isValid) out.add(parsed);
      }
      return out;
    } on Object {
      return const <ReportChannelModel>[];
    }
  }

  factory AutoTestRuntimeSettings.fromJson(Map<String, Object?> json) {
    String str(String key, [String fallback = '']) {
      final Object? v = json[key];
      return v is String ? v : fallback;
    }

    final List<ReportChannelModel> parsedChannels = <ReportChannelModel>[];
    final Object? rawChannels = json['channels'];
    if (rawChannels is List<Object?>) {
      for (final Object? item in rawChannels) {
        if (item is Map<Object?, Object?>) {
          parsedChannels.add(
            ReportChannelModel.fromJson(
              item.map(
                (Object? k, Object? v) =>
                    MapEntry<String, Object?>(k.toString(), v),
              ),
            ),
          );
        }
      }
    }

    GitSuiteConfigModel parsedGit = const GitSuiteConfigModel();
    final Object? rawGit = json['gitConfig'];
    if (rawGit is Map<Object?, Object?>) {
      parsedGit = GitSuiteConfigModel.fromJson(
        rawGit.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        ),
      );
    }

    final List<TestAccountProfileModel> parsedAccounts =
        <TestAccountProfileModel>[];
    final Object? rawAccounts = json['testAccounts'];
    if (rawAccounts is List<Object?>) {
      for (final Object? item in rawAccounts) {
        if (item is Map<Object?, Object?>) {
          parsedAccounts.add(
            TestAccountProfileModel.fromJson(
              item.map(
                (Object? k, Object? v) =>
                    MapEntry<String, Object?>(k.toString(), v),
              ),
            ),
          );
        }
      }
    }

    return AutoTestRuntimeSettings(
      testerName: str('testerName'),
      discordChannelName: str('discordChannelName'),
      discordWebhookUrl: str('discordWebhookUrl'),
      jiraBaseUrl: str('jiraBaseUrl'),
      jiraProjectKey: str('jiraProjectKey'),
      jiraIssueType: str('jiraIssueType', 'Bug'),
      jiraEmail: str('jiraEmail'),
      jiraApiToken: str('jiraApiToken'),
      jiraAutomationWebhookUrl: str('jiraAutomationWebhookUrl'),
      channels: parsedChannels,
      gitConfig: parsedGit,
      testAccounts: List<TestAccountProfileModel>.unmodifiable(parsedAccounts),
      activeAccountId: str('activeAccountId'),
      loginCaseId: str('loginCaseId'),
    );
  }

  final String testerName;
  final String discordChannelName;
  final String discordWebhookUrl;
  final String jiraBaseUrl;
  final String jiraProjectKey;
  final String jiraIssueType;
  final String jiraEmail;
  final String jiraApiToken;
  final String jiraAutomationWebhookUrl;
  final List<ReportChannelModel> channels;
  final GitSuiteConfigModel gitConfig;
  final List<TestAccountProfileModel> testAccounts;
  final String activeAccountId;
  final String loginCaseId;

  /// Currently selected test account for batch/concurrent replay, falling back
  /// to the first saved account when [activeAccountId] is empty.
  TestAccountProfileModel? get activeTestAccount {
    if (testAccounts.isEmpty) return null;
    if (activeAccountId.isNotEmpty) {
      for (final TestAccountProfileModel acc in testAccounts) {
        if (acc.id == activeAccountId) return acc;
      }
    }
    return testAccounts.first;
  }

  /// Unified list of all active channels bound by the user (combining the
  /// dynamic [channels] list with any legacy single-field settings).
  List<ReportChannelModel> get effectiveChannels {
    if (channels.isNotEmpty) {
      return channels.where((ReportChannelModel c) => c.isValid).toList();
    }
    final List<ReportChannelModel> legacy = <ReportChannelModel>[];
    if (hasDiscordConfigured) {
      legacy.add(
        ReportChannelModel(
          id: 'default_discord',
          kind: ReportChannelKind.discord,
          name: discordChannelName.trim().isNotEmpty
              ? discordChannelName.trim()
              : 'Discord',
          url: discordWebhookUrl.trim(),
        ),
      );
    }
    if (hasJiraAutomationConfigured) {
      legacy.add(
        ReportChannelModel(
          id: 'default_jira_automation',
          kind: ReportChannelKind.jiraAutomation,
          name: 'Jira Automation',
          url: jiraAutomationWebhookUrl.trim(),
        ),
      );
    } else if (hasJiraRestConfigured) {
      legacy.add(
        ReportChannelModel(
          id: 'default_jira_rest',
          kind: ReportChannelKind.jiraRest,
          name: 'Jira ($jiraProjectKey)',
          url: jiraBaseUrl.trim(),
          projectKey: jiraProjectKey.trim(),
          issueType: jiraIssueType.trim(),
          email: jiraEmail.trim(),
          apiToken: jiraApiToken.trim(),
        ),
      );
    }
    return legacy;
  }

  bool get hasDiscordConfigured => discordWebhookUrl.trim().isNotEmpty;

  /// Human-readable target label (e.g. `#autotest-lan (...9f2a)`) so QA always
  /// sees which personal/team channel a report will be sent to.
  String get discordTargetLabel {
    final String url = discordWebhookUrl.trim();
    if (url.isEmpty) return 'Chưa gán Discord Webhook';
    final String tail =
        url.length >= 4 ? '...${url.substring(url.length - 4)}' : url;
    final String ch = discordChannelName.trim();
    return ch.isNotEmpty ? '$ch ($tail)' : 'Webhook ($tail)';
  }

  bool get hasJiraAutomationConfigured =>
      jiraAutomationWebhookUrl.trim().isNotEmpty;

  bool get hasJiraRestConfigured =>
      jiraBaseUrl.trim().isNotEmpty &&
      jiraProjectKey.trim().isNotEmpty &&
      jiraEmail.trim().isNotEmpty &&
      jiraApiToken.trim().isNotEmpty;

  bool get hasJiraConfigured =>
      hasJiraAutomationConfigured || hasJiraRestConfigured;

  AutoTestRuntimeSettings copyWith({
    String? testerName,
    String? discordChannelName,
    String? discordWebhookUrl,
    String? jiraBaseUrl,
    String? jiraProjectKey,
    String? jiraIssueType,
    String? jiraEmail,
    String? jiraApiToken,
    String? jiraAutomationWebhookUrl,
    List<ReportChannelModel>? channels,
    GitSuiteConfigModel? gitConfig,
    List<TestAccountProfileModel>? testAccounts,
    String? activeAccountId,
    String? loginCaseId,
  }) {
    return AutoTestRuntimeSettings(
      testerName: testerName ?? this.testerName,
      discordChannelName: discordChannelName ?? this.discordChannelName,
      discordWebhookUrl: discordWebhookUrl ?? this.discordWebhookUrl,
      jiraBaseUrl: jiraBaseUrl ?? this.jiraBaseUrl,
      jiraProjectKey: jiraProjectKey ?? this.jiraProjectKey,
      jiraIssueType: jiraIssueType ?? this.jiraIssueType,
      jiraEmail: jiraEmail ?? this.jiraEmail,
      jiraApiToken: jiraApiToken ?? this.jiraApiToken,
      jiraAutomationWebhookUrl:
          jiraAutomationWebhookUrl ?? this.jiraAutomationWebhookUrl,
      channels: channels ?? this.channels,
      gitConfig: gitConfig ?? this.gitConfig,
      testAccounts: testAccounts ?? this.testAccounts,
      activeAccountId: activeAccountId ?? this.activeAccountId,
      loginCaseId: loginCaseId ?? this.loginCaseId,
    );
  }

  /// Merges saved local values on top of environment defaults (non-empty local
  /// values override defaults; any newly seeded build-time channels whose URL
  /// isn't saved locally yet are appended disabled so QA keeps their personal
  /// channel selection while automatically receiving new team channels).
  AutoTestRuntimeSettings mergeWith(AutoTestRuntimeSettings overrides) {
    String pick(String a, String b) => b.trim().isNotEmpty ? b : a;
    final List<ReportChannelModel> mergedChannels = _mergeChannels(
      defaults: channels,
      saved: overrides.channels,
    );
    return AutoTestRuntimeSettings(
      testerName: pick(testerName, overrides.testerName),
      discordChannelName:
          pick(discordChannelName, overrides.discordChannelName),
      discordWebhookUrl: pick(discordWebhookUrl, overrides.discordWebhookUrl),
      jiraBaseUrl: pick(jiraBaseUrl, overrides.jiraBaseUrl),
      jiraProjectKey: pick(jiraProjectKey, overrides.jiraProjectKey),
      jiraIssueType: pick(jiraIssueType, overrides.jiraIssueType),
      jiraEmail: pick(jiraEmail, overrides.jiraEmail),
      jiraApiToken: pick(jiraApiToken, overrides.jiraApiToken),
      jiraAutomationWebhookUrl: pick(
        jiraAutomationWebhookUrl,
        overrides.jiraAutomationWebhookUrl,
      ),
      channels: mergedChannels,
      gitConfig:
          overrides.gitConfig.isConfigured ? overrides.gitConfig : gitConfig,
      testAccounts: overrides.testAccounts.isNotEmpty
          ? overrides.testAccounts
          : testAccounts,
      activeAccountId: pick(activeAccountId, overrides.activeAccountId),
      loginCaseId: pick(loginCaseId, overrides.loginCaseId),
    );
  }

  static List<ReportChannelModel> _mergeChannels({
    required List<ReportChannelModel> defaults,
    required List<ReportChannelModel> saved,
  }) {
    if (saved.isEmpty) return defaults;
    if (defaults.isEmpty) return saved;
    final Set<String> savedUrls =
        saved.map((ReportChannelModel c) => c.url.trim()).toSet();
    final bool hasAnyEnabled =
        saved.any((ReportChannelModel c) => c.enabledByDefault);
    final List<ReportChannelModel> out = List<ReportChannelModel>.of(saved);
    for (final ReportChannelModel envCh in defaults) {
      if (savedUrls.contains(envCh.url.trim())) continue;
      out.add(
        hasAnyEnabled ? envCh.copyWith(enabledByDefault: false) : envCh,
      );
    }
    return List<ReportChannelModel>.unmodifiable(out);
  }

  /// Returns a sanitized copy with all sensitive credentials cleared
  /// (account passwords, Git PAT, Jira API token, channel API tokens/auth
  /// headers) so plaintext JSON files on disk never expose secrets.
  AutoTestRuntimeSettings withoutSecrets() {
    return copyWith(
      jiraApiToken: '',
      gitConfig: gitConfig.copyWith(accessToken: ''),
      testAccounts: testAccounts
          .map((TestAccountProfileModel a) => a.copyWith(password: ''))
          .toList(growable: false),
      channels: channels
          .map(
            (ReportChannelModel c) => c.copyWith(
              apiToken: '',
              authHeader: '',
            ),
          )
          .toList(growable: false),
    );
  }

  /// Returns `true` if any sensitive credential field is populated.
  bool get hasSecrets {
    if (jiraApiToken.trim().isNotEmpty) return true;
    if (gitConfig.accessToken.trim().isNotEmpty) return true;
    if (testAccounts
        .any((TestAccountProfileModel a) => a.password.isNotEmpty)) {
      return true;
    }
    if (channels.any(
      (ReportChannelModel c) =>
          c.apiToken.trim().isNotEmpty || c.authHeader.trim().isNotEmpty,
    )) {
      return true;
    }
    return false;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'testerName': testerName,
        'discordChannelName': discordChannelName,
        'discordWebhookUrl': discordWebhookUrl,
        'jiraBaseUrl': jiraBaseUrl,
        'jiraProjectKey': jiraProjectKey,
        'jiraIssueType': jiraIssueType,
        'jiraEmail': jiraEmail,
        'jiraApiToken': jiraApiToken,
        'jiraAutomationWebhookUrl': jiraAutomationWebhookUrl,
        'channels': channels.map((ReportChannelModel c) => c.toJson()).toList(),
        'gitConfig': gitConfig.toJson(),
        'testAccounts': testAccounts
            .map((TestAccountProfileModel a) => a.toJson())
            .toList(),
        'activeAccountId': activeAccountId,
        'loginCaseId': loginCaseId,
      };

  static const String _configCodePrefix = 'autotestkit://cfg/';

  /// Encodes settings into a single copyable string (`autotestkit://cfg/...`)
  /// so QA can restore all channels in 1 paste after reinstalling or switching
  /// phones. Account passwords are stripped by default so pasting a config code
  /// in chat never leaks real credentials.
  String exportConfigCode({bool includeAccountPasswords = false}) {
    final AutoTestRuntimeSettings payload = includeAccountPasswords
        ? this
        : copyWith(
            testAccounts: testAccounts
                .map((TestAccountProfileModel a) => a.copyWith(password: ''))
                .toList(growable: false),
          );
    final String raw = jsonEncode(payload.toJson());
    return '$_configCodePrefix${base64Url.encode(utf8.encode(raw))}';
  }

  /// Decodes a config string produced by [exportConfigCode]; returns `null` if
  /// invalid.
  static AutoTestRuntimeSettings? tryParseConfigCode(String code) {
    final String trimmed = code.trim();
    if (!trimmed.startsWith(_configCodePrefix)) return null;
    try {
      final String encoded = trimmed.substring(_configCodePrefix.length);
      final String decodedStr = utf8.decode(base64Url.decode(encoded));
      final Object? decoded = jsonDecode(decodedStr);
      if (decoded is! Map<Object?, Object?>) return null;
      return AutoTestRuntimeSettings.fromJson(
        decoded.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        ),
      );
    } on Object {
      return null;
    }
  }
}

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
    this.isLoggedInProvider,
    this.onEnsureLoggedIn,
    this.bundledSuiteJsonLoader,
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

  /// Resolves a persistent storage directory without requiring native plugins:
  /// - Uses [storageDirectoryProvider] when supplied by the host app.
  /// - Android: promotes `<app>/cache` -> `<app>/files/autotest_kit` so saved
  ///   channels survive app restarts & OS cache purges.
  /// - iOS: promotes `<sandbox>/tmp` -> `<sandbox>/Library/Application Support/autotest_kit`.
  /// - macOS / Linux / Windows: uses `$HOME/.autotest_kit`.
  Future<Directory> resolveStorageDirectory() async {
    if (storageDirectoryProvider != null) {
      final Directory dir = await storageDirectoryProvider!();
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      return dir;
    }

    final Directory target = _resolvePersistentFallbackDir();
    if (!target.existsSync()) {
      target.createSync(recursive: true);
    }
    return target;
  }

  static Directory _resolvePersistentFallbackDir() {
    final String sep = Platform.pathSeparator;
    final String tempPath = Directory.systemTemp.path;

    if (Platform.isAndroid) {
      // Android temp usually ends with `/cache` or `/code_cache`; sibling `files/` is persistent.
      final Directory tempDir = Directory(tempPath);
      final String baseName = tempDir.uri.pathSegments
              .where((String s) => s.isNotEmpty)
              .lastOrNull ??
          '';
      if (baseName == 'cache' || baseName == 'code_cache') {
        return Directory('${tempDir.parent.path}${sep}files${sep}autotest_kit');
      }
    } else if (Platform.isIOS) {
      final Directory tempDir = Directory(tempPath);
      final String baseName = tempDir.uri.pathSegments
              .where((String s) => s.isNotEmpty)
              .lastOrNull ??
          '';
      if (baseName == 'tmp') {
        return Directory(
          '${tempDir.parent.path}${sep}Library${sep}Application Support${sep}autotest_kit',
        );
      }
    } else {
      final String? home =
          Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
      if (home != null && home.trim().isNotEmpty) {
        return Directory('$home$sep.autotest_kit');
      }
    }

    return Directory('$tempPath${sep}autotest_kit');
  }

  /// Loads persisted runtime settings from disk (and hydrates sensitive
  /// credentials from [secretStore] when configured).
  ///
  /// If a legacy plaintext `settings.json` contains passwords or tokens while
  /// [secretStore] is attached, those secrets are migrated automatically into
  /// [secretStore] and scrubbed from `settings.json`.
  Future<AutoTestRuntimeSettings> loadSettings() async {
    final AutoTestRuntimeSettings base =
        initialSettings ?? AutoTestRuntimeSettings.fromEnvironment();
    try {
      final Directory dir = await resolveStorageDirectory();
      final File file = File(
        '${dir.path}${Platform.pathSeparator}settings.json',
      );
      if (!file.existsSync()) return base;
      final Object? decoded = jsonDecode(file.readAsStringSync());
      if (decoded is Map<Object?, Object?>) {
        final Map<String, Object?> map = decoded.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        );
        final AutoTestRuntimeSettings fromDisk =
            AutoTestRuntimeSettings.fromJson(map);
        final AutoTestSecretStore? store = secretStore;
        // Always overlay saved values on the build-time defaults so team
        // channels embedded in a NEW build (from .env.autotest) still show up
        // on devices that already have a settings.json.
        if (store == null) {
          return base.mergeWith(fromDisk);
        }
        final AutoTestRuntimeSettings hydrated =
            await _hydrateSecrets(fromDisk, store);
        if (fromDisk.hasSecrets) {
          // One-time transparent migration: move legacy plaintext secrets into
          // secretStore and scrub plaintext settings.json on disk.
          await _persistSecrets(hydrated, store);
          file.writeAsStringSync(
            const JsonEncoder.withIndent('  ')
                .convert(hydrated.withoutSecrets().toJson()),
          );
        }
        return base.mergeWith(hydrated);
      }
    } on Object {
      // Ignore corrupt local settings and fall back to base config.
    }
    return base;
  }

  /// Persists runtime settings locally on device.
  ///
  /// - When [secretStore] is configured: secrets are stored ONLY in
  ///   [secretStore] and stripped from plaintext `settings.json`.
  /// - When [secretStore] is `null` and [persistSecretsInPlaintext] is `false`
  ///   (the default): secrets remain in RAM for the current session and are
  ///   never written to plaintext `settings.json`.
  Future<void> saveSettings(AutoTestRuntimeSettings settings) async {
    final Directory dir = await resolveStorageDirectory();
    final File file = File(
      '${dir.path}${Platform.pathSeparator}settings.json',
    );
    final AutoTestSecretStore? store = secretStore;
    final AutoTestRuntimeSettings diskPayload;
    if (store != null) {
      await _persistSecrets(settings, store);
      diskPayload = settings.withoutSecrets();
    } else if (persistSecretsInPlaintext) {
      diskPayload = settings;
    } else {
      diskPayload = settings.withoutSecrets();
    }
    file.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(diskPayload.toJson()),
    );
  }

  Future<void> _persistSecrets(
    AutoTestRuntimeSettings settings,
    AutoTestSecretStore store,
  ) async {
    if (_hydrationFailed[store] ?? false) {
      onSecretStoreError?.call(
        'write',
        StateError('skipped: secrets were not hydrated, refusing to overwrite'),
      );
      return;
    }
    final Map<String, String> accountPasswords = <String, String>{};
    for (final TestAccountProfileModel acc in settings.testAccounts) {
      if (acc.id.trim().isNotEmpty && acc.password.isNotEmpty) {
        accountPasswords[acc.id] = acc.password;
      }
    }
    final Map<String, Map<String, String>> channelSecrets =
        <String, Map<String, String>>{};
    for (final ReportChannelModel ch in settings.channels) {
      if (ch.id.trim().isEmpty) continue;
      final String tok = ch.apiToken.trim();
      final String auth = ch.authHeader.trim();
      if (tok.isNotEmpty || auth.isNotEmpty) {
        channelSecrets[ch.id] = <String, String>{
          if (tok.isNotEmpty) 'apiToken': tok,
          if (auth.isNotEmpty) 'authHeader': auth,
        };
      }
    }
    final String jiraTok = settings.jiraApiToken.trim();
    final String gitTok = settings.gitConfig.accessToken.trim();
    if (jiraTok.isEmpty &&
        gitTok.isEmpty &&
        accountPasswords.isEmpty &&
        channelSecrets.isEmpty) {
      try {
        await store.delete(_secretsStorageKey);
      } on Object catch (err) {
        onSecretStoreError?.call('delete', err);
      }
      return;
    }
    final Map<String, Object?> blob = <String, Object?>{
      if (jiraTok.isNotEmpty) 'jiraApiToken': jiraTok,
      if (gitTok.isNotEmpty) 'gitAccessToken': gitTok,
      if (accountPasswords.isNotEmpty) 'accountPasswords': accountPasswords,
      if (channelSecrets.isNotEmpty) 'channelSecrets': channelSecrets,
    };
    try {
      await store.write(key: _secretsStorageKey, value: jsonEncode(blob));
    } on Object catch (err) {
      // Never block settings save if platform keystore fails transiently.
      onSecretStoreError?.call('write', err);
    }
  }

  Future<AutoTestRuntimeSettings> _hydrateSecrets(
    AutoTestRuntimeSettings settings,
    AutoTestSecretStore store,
  ) async {
    String? raw;
    try {
      raw = await store.read(_secretsStorageKey);
      _hydrationFailed[store] = false;
    } on Object catch (err) {
      _hydrationFailed[store] = true;
      onSecretStoreError?.call('read', err);
      return settings;
    }
    if (raw == null || raw.trim().isEmpty) return settings;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) return settings;
      final String jiraTok = decoded['jiraApiToken'] is String
          ? decoded['jiraApiToken']! as String
          : '';
      final String gitTok = decoded['gitAccessToken'] is String
          ? decoded['gitAccessToken']! as String
          : '';

      final Map<String, String> accPass = <String, String>{};
      final Object? rawAcc = decoded['accountPasswords'];
      if (rawAcc is Map<Object?, Object?>) {
        for (final MapEntry<Object?, Object?> e in rawAcc.entries) {
          if (e.key != null && e.value is String) {
            accPass[e.key.toString()] = e.value! as String;
          }
        }
      }

      final Map<String, Map<String, String>> chSec =
          <String, Map<String, String>>{};
      final Object? rawCh = decoded['channelSecrets'];
      if (rawCh is Map<Object?, Object?>) {
        for (final MapEntry<Object?, Object?> e in rawCh.entries) {
          if (e.key != null && e.value is Map<Object?, Object?>) {
            final Map<Object?, Object?> m = e.value! as Map<Object?, Object?>;
            chSec[e.key.toString()] = <String, String>{
              if (m['apiToken'] is String) 'apiToken': m['apiToken']! as String,
              if (m['authHeader'] is String)
                'authHeader': m['authHeader']! as String,
            };
          }
        }
      }

      return settings.copyWith(
        jiraApiToken: settings.jiraApiToken.trim().isNotEmpty
            ? settings.jiraApiToken
            : jiraTok,
        gitConfig: settings.gitConfig.accessToken.trim().isNotEmpty
            ? settings.gitConfig
            : settings.gitConfig.copyWith(accessToken: gitTok),
        testAccounts: settings.testAccounts.map((TestAccountProfileModel a) {
          if (a.password.isNotEmpty) return a;
          final String? restored = accPass[a.id];
          return restored == null ? a : a.copyWith(password: restored);
        }).toList(growable: false),
        channels: settings.channels.map((ReportChannelModel c) {
          final Map<String, String>? sec = chSec[c.id];
          if (sec == null) return c;
          return c.copyWith(
            apiToken: c.apiToken.trim().isNotEmpty
                ? c.apiToken
                : (sec['apiToken'] ?? ''),
            authHeader: c.authHeader.trim().isNotEmpty
                ? c.authHeader
                : (sec['authHeader'] ?? ''),
          );
        }).toList(growable: false),
      );
    } on Object catch (err) {
      _hydrationFailed[store] = true;
      onSecretStoreError?.call('read', err);
      return settings;
    }
  }

  /// Deletes every file this toolkit persisted (settings, saved cases,
  /// baseline screen maps) plus the secrets blob in [secretStore].
  ///
  /// Used when QA/Dev access is revoked so no test data or credentials stay
  /// on the device. Never throws.
  Future<void> wipePersistedData() async {
    try {
      final Directory dir = await resolveStorageDirectory();
      for (final String name in persistedFileNames) {
        final File file = File('${dir.path}${Platform.pathSeparator}$name');
        try {
          if (file.existsSync()) file.deleteSync();
        } on Object catch (err) {
          onSecretStoreError?.call('wipe:$name', err);
        }
      }
    } on Object catch (err) {
      onSecretStoreError?.call('wipe', err);
    }
    final AutoTestSecretStore? store = secretStore;
    if (store == null) return;
    try {
      await store.delete(_secretsStorageKey);
      _hydrationFailed[store] = false;
    } on Object catch (err) {
      onSecretStoreError?.call('delete', err);
    }
  }
}
