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
    return AutoTestRuntimeSettings(
      testerName: const String.fromEnvironment('AUTOTEST_TESTER_NAME'),
      discordChannelName: const String.fromEnvironment(
        'AUTOTEST_DISCORD_CHANNEL',
      ),
      discordWebhookUrl: const String.fromEnvironment(
        'AUTOTEST_DISCORD_WEBHOOK',
      ),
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
      gitConfig: GitSuiteConfigModel.fromEnvironment(),
      testAccounts: envAccounts,
      activeAccountId: envAccounts.isNotEmpty ? envAccounts.first.id : '',
    );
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
  /// values override defaults).
  AutoTestRuntimeSettings mergeWith(AutoTestRuntimeSettings overrides) {
    String pick(String a, String b) => b.trim().isNotEmpty ? b : a;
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
      channels: overrides.channels.isNotEmpty ? overrides.channels : channels,
      gitConfig:
          overrides.gitConfig.isConfigured ? overrides.gitConfig : gitConfig,
      testAccounts: overrides.testAccounts.isNotEmpty
          ? overrides.testAccounts
          : testAccounts,
      activeAccountId: pick(activeAccountId, overrides.activeAccountId),
      loginCaseId: pick(loginCaseId, overrides.loginCaseId),
    );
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
  /// phones.
  String exportConfigCode() {
    final String raw = jsonEncode(toJson());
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
    this.currentRouteProvider,
    this.onNavigateToRoute,
    this.isLoggedInProvider,
    this.onEnsureLoggedIn,
    this.bundledSuiteJsonLoader,
  });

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

  /// Loads persisted runtime settings from disk. If the user has saved their
  /// own settings on this device, those values take full precedence so unbinding
  /// a webhook never silently falls back to a builder's webhook.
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
        return AutoTestRuntimeSettings.fromJson(map);
      }
    } on Object {
      // Ignore corrupt local settings and fall back to base config.
    }
    return base;
  }

  /// Persists runtime settings locally on device.
  Future<void> saveSettings(AutoTestRuntimeSettings settings) async {
    final Directory dir = await resolveStorageDirectory();
    final File file = File(
      '${dir.path}${Platform.pathSeparator}settings.json',
    );
    file.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(settings.toJson()),
    );
  }
}
