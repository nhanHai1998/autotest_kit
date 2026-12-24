part of 'autotest_kit_config.dart';

extension _AutoTestKitConfigSecrets on AutoTestKitConfig {
  Future<void> _persistSecrets(
    AutoTestRuntimeSettings settings,
    AutoTestSecretStore store,
  ) async {
    if (AutoTestKitConfig._hydrationFailed[store] ?? false) {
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
        await store.delete(AutoTestKitConfig._secretsStorageKey);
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
      await store.write(
        key: AutoTestKitConfig._secretsStorageKey,
        value: jsonEncode(blob),
      );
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
      raw = await store.read(AutoTestKitConfig._secretsStorageKey);
      AutoTestKitConfig._hydrationFailed[store] = false;
    } on Object catch (err) {
      AutoTestKitConfig._hydrationFailed[store] = true;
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
      AutoTestKitConfig._hydrationFailed[store] = true;
      onSecretStoreError?.call('read', err);
      return settings;
    }
  }
}
