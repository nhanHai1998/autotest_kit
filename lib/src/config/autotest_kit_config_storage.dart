part of 'autotest_kit_config.dart';

extension _AutoTestKitConfigStorage on AutoTestKitConfig {
  Future<Directory> _resolveStorageDirectory() async {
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

  Future<AutoTestRuntimeSettings> _loadSettings() async {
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

  Future<void> _saveSettings(AutoTestRuntimeSettings settings) async {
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

  Future<void> _wipePersistedData() async {
    try {
      final Directory dir = await resolveStorageDirectory();
      for (final String name in AutoTestKitConfig.persistedFileNames) {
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
      await store.delete(AutoTestKitConfig._secretsStorageKey);
      AutoTestKitConfig._hydrationFailed[store] = false;
    } on Object catch (err) {
      onSecretStoreError?.call('delete', err);
    }
  }
}
