import 'dart:convert';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/autotest_taxonomy.dart';

part 'autotest_runtime_settings_codec.dart';

/// Runtime settings persisted locally on the device (or seeded from
/// `--dart-define` / `--dart-define-from-file=.env.autotest.json`).
///
/// Testers never need to log in repeatedly — enter a name once (or configure
/// via build-time defines) and start reporting immediately.
class AutoTestRuntimeSettings {
  const AutoTestRuntimeSettings({
    this.testerName = '',
    this.testerCode = '',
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
    this.hasPickedChannel = false,
  });

  factory AutoTestRuntimeSettings.fromEnvironment() =>
      _runtimeSettingsFromEnvironment();

  /// Parses build-time `AUTOTEST_CHANNELS_JSON` (a JSON array of channel maps
  /// `{id, kind, name, url, enabledByDefault}`) into strongly-typed models.
  static List<ReportChannelModel> parseChannelsFromJsonString(String rawJson) =>
      _parseChannelsFromJsonString(rawJson);

  factory AutoTestRuntimeSettings.fromJson(Map<String, Object?> json) =>
      _runtimeSettingsFromJson(json);

  static const String _configCodePrefix = 'autotestkit://cfg/';

  final String testerName;
  final String testerCode;
  final String discordChannelName;

  /// Normalized uppercase alphanumeric tester code (`HAINN`, `LANNT`, ...),
  /// falling back to normalizing [testerName] when [testerCode] is empty.
  String get effectiveTesterCode {
    final String explicit = AutoTestTaxonomy.normalizeTesterCode(testerCode);
    if (explicit.isNotEmpty) return explicit;
    return AutoTestTaxonomy.normalizeTesterCode(testerName);
  }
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
  final bool hasPickedChannel;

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
    String? testerCode,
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
    bool? hasPickedChannel,
  }) {
    return AutoTestRuntimeSettings(
      testerName: testerName ?? this.testerName,
      testerCode: testerCode ?? this.testerCode,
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
      hasPickedChannel: hasPickedChannel ?? this.hasPickedChannel,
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
      testerCode: pick(testerCode, overrides.testerCode),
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
      hasPickedChannel: hasPickedChannel || overrides.hasPickedChannel,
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

  Map<String, Object?> toJson() => _runtimeSettingsToJson(this);

  /// Encodes settings into a single copyable string (`autotestkit://cfg/...`)
  /// so QA can restore all channels in 1 paste after reinstalling or switching
  /// phones. Account passwords are stripped by default so pasting a config code
  /// in chat never leaks real credentials.
  String exportConfigCode({bool includeAccountPasswords = false}) =>
      _exportConfigCode(
        this,
        includeAccountPasswords: includeAccountPasswords,
      );

  /// Decodes a config string produced by [exportConfigCode]; returns `null` if
  /// invalid.
  static AutoTestRuntimeSettings? tryParseConfigCode(String code) =>
      _tryParseConfigCode(code);
}
