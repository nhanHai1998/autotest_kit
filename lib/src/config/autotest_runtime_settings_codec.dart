part of 'autotest_runtime_settings.dart';

AutoTestRuntimeSettings _runtimeSettingsFromEnvironment() {
  final List<TestAccountProfileModel> envAccounts =
      TestAccountProfileModel.listFromEnvironment();
  final List<ReportChannelModel> envChannels = _parseChannelsFromJsonString(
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
    testerCode: AutoTestTaxonomy.normalizeTesterCode(
      const String.fromEnvironment('AUTOTEST_TESTER_CODE'),
    ),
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

List<ReportChannelModel> _parseChannelsFromJsonString(String rawJson) {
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

AutoTestRuntimeSettings _runtimeSettingsFromJson(Map<String, Object?> json) {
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
    testerCode: AutoTestTaxonomy.normalizeTesterCode(str('testerCode')),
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
    hasPickedChannel: json['hasPickedChannel'] == true,
  );
}

Map<String, Object?> _runtimeSettingsToJson(AutoTestRuntimeSettings s) =>
    <String, Object?>{
      'testerName': s.testerName,
      if (s.testerCode.isNotEmpty) 'testerCode': s.testerCode,
      'discordChannelName': s.discordChannelName,
      'discordWebhookUrl': s.discordWebhookUrl,
      'jiraBaseUrl': s.jiraBaseUrl,
      'jiraProjectKey': s.jiraProjectKey,
      'jiraIssueType': s.jiraIssueType,
      'jiraEmail': s.jiraEmail,
      'jiraApiToken': s.jiraApiToken,
      'jiraAutomationWebhookUrl': s.jiraAutomationWebhookUrl,
      'channels': s.channels.map((ReportChannelModel c) => c.toJson()).toList(),
      'gitConfig': s.gitConfig.toJson(),
      'testAccounts': s.testAccounts
          .map((TestAccountProfileModel a) => a.toJson())
          .toList(),
      'activeAccountId': s.activeAccountId,
      'loginCaseId': s.loginCaseId,
      'hasPickedChannel': s.hasPickedChannel,
    };

String _exportConfigCode(
  AutoTestRuntimeSettings s, {
  required bool includeAccountPasswords,
}) {
  final AutoTestRuntimeSettings payload = includeAccountPasswords
      ? s
      : s.copyWith(
          testAccounts: s.testAccounts
              .map((TestAccountProfileModel a) => a.copyWith(password: ''))
              .toList(growable: false),
        );
  final String raw = jsonEncode(payload.toJson());
  return '${AutoTestRuntimeSettings._configCodePrefix}${base64Url.encode(utf8.encode(raw))}';
}

AutoTestRuntimeSettings? _tryParseConfigCode(String code) {
  final String trimmed = code.trim();
  if (!trimmed.startsWith(AutoTestRuntimeSettings._configCodePrefix)) {
    return null;
  }
  try {
    final String encoded = trimmed.substring(
      AutoTestRuntimeSettings._configCodePrefix.length,
    );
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
