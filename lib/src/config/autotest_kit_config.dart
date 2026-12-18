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
  });

  factory AutoTestRuntimeSettings.fromEnvironment() {
    return const AutoTestRuntimeSettings(
      testerName: String.fromEnvironment('AUTOTEST_TESTER_NAME'),
      discordChannelName: String.fromEnvironment('AUTOTEST_DISCORD_CHANNEL'),
      discordWebhookUrl: String.fromEnvironment('AUTOTEST_DISCORD_WEBHOOK'),
      jiraBaseUrl: String.fromEnvironment('AUTOTEST_JIRA_BASE_URL'),
      jiraProjectKey: String.fromEnvironment('AUTOTEST_JIRA_PROJECT_KEY'),
      jiraIssueType: String.fromEnvironment(
        'AUTOTEST_JIRA_ISSUE_TYPE',
        defaultValue: 'Bug',
      ),
      jiraEmail: String.fromEnvironment('AUTOTEST_JIRA_EMAIL'),
      jiraApiToken: String.fromEnvironment('AUTOTEST_JIRA_API_TOKEN'),
      jiraAutomationWebhookUrl: String.fromEnvironment(
        'AUTOTEST_JIRA_AUTOMATION_WEBHOOK',
      ),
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
    );
  }

  /// Merges saved local values on top of environment defaults (non-empty local
  /// values override defaults).
  AutoTestRuntimeSettings mergeWith(AutoTestRuntimeSettings overrides) {
    String pick(String a, String b) => b.trim().isNotEmpty ? b : a;
    return AutoTestRuntimeSettings(
      testerName: pick(testerName, overrides.testerName),
      discordChannelName: pick(discordChannelName, overrides.discordChannelName),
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
  });

  /// Defaults to `--dart-define=AUTOTEST=true` so production builds without
  /// this define tree-shake / disable the toolkit cleanly.
  static const bool defaultEnabled = bool.fromEnvironment('AUTOTEST');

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
          .lastOrNull ?? '';
      if (baseName == 'cache' || baseName == 'code_cache') {
        return Directory('${tempDir.parent.path}${sep}files${sep}autotest_kit');
      }
    } else if (Platform.isIOS) {
      final Directory tempDir = Directory(tempPath);
      final String baseName = tempDir.uri.pathSegments
          .where((String s) => s.isNotEmpty)
          .lastOrNull ?? '';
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
