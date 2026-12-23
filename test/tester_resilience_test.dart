import 'dart:convert';
import 'dart:io';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  _hardeningTests();
  group('ReplayTargetResolver cross-device Phone<->Tablet suffix matching', () {
    test('extractActionSuffix parses canonical action suffixes', () {
      expect(
        ReplayTargetResolver.extractActionSuffix(
          'product_productmanagement_inp_common_field_productname',
        ),
        '_inp_common_field_productname',
      );
      expect(
        ReplayTargetResolver.extractActionSuffix(
          'product_proddetail_btn_common_action_save',
        ),
        '_btn_common_action_save',
      );
      expect(
        ReplayTargetResolver.extractActionSuffix(
          '(?:product_productmanagement|product_proddetail)_btn_common_action_save',
        ),
        isNull,
      );
    });

    test(
        'matches Tablet master-detail key with Phone detail route key in same module',
        () {
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'product_proddetail_inp_common_field_productname',
          recordedId: 'product_productmanagement_inp_common_field_productname',
        ),
        isTrue,
      );
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'product_productgroupdetail_btn_common_action_update',
          recordedId: 'product_productgroup_btn_common_action_update',
        ),
        isTrue,
      );
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'sheet_product_filter_btn_common_action_apply',
          recordedId: 'product_filterproduct_btn_common_action_apply',
        ),
        isTrue,
      );
    });

    test('blocks cross-module mismatches for safety', () {
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'customer_detail_btn_common_action_save',
          recordedId: 'product_proddetail_btn_common_action_save',
        ),
        isFalse,
      );
      expect(
        ReplayTargetResolver.matchesCrossDeviceSuffix(
          candidateId: 'product_proddetail_btn_common_action_delete',
          recordedId: 'product_proddetail_btn_common_action_save',
        ),
        isFalse,
      );
    });
  });

  group('InAppReplayEngine Login-First Guard', () {
    testWidgets(
      'pauses cleanly waiting for login when logged out & case has no login steps',
      (WidgetTester tester) async {
        const loggedIn = false;
        final config = AutoTestKitConfig(
          enabled: true,
          isLoggedInProvider: () => loggedIn,
        );
        final api = AutoTestApiInspector(config: config);
        final recorder = AutoTestActionRecorder(
          config: config,
          apiInspector: api,
        );
        final store = SavedCasesStore(config);
        final engine = InAppReplayEngine(
          recorder: recorder,
          apiInspector: api,
          store: store,
          readConfig: () => config,
        );

        const nonLoginCase = SavedTestCaseModel(
          id: 'tc_prd_01',
          title: 'Tạo mới sản phẩm thường',
          expectedResult: 'Lưu sản phẩm thành công',
          caseCode: 'MOB-PRD-01',
          groupName: 'product/product_crud',
          route: '/PRODUCT/PRODUCTMANAGEMENT',
          createdAtIso: '2026-12-23T00:00:00Z',
          steps: <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-23T00:00:00Z',
              actionType: RecordedActionType.tap,
              route: '/PRODUCT/PRODUCTMANAGEMENT',
              semanticsId: 'product_productmanagement_btn_add',
              fallbackLabel: 'Thêm sản phẩm',
            ),
          ],
        );

        await engine.startQueue(<SavedTestCaseModel>[nonLoginCase]);
        expect(engine.state.value.phase, ReplayPhase.waitingStartScreen);
        expect(
          engine.state.value.expectedStartRoute,
          InAppReplayEngine.kLoginRequiredSentinel,
        );
        engine.stop();
        // Drain pending watcher timer cleanly.
        await tester.pump(const Duration(milliseconds: 500));
      },
    );
  });

  group('AutoTestRuntimeSettings multi-channel build-time seeding', () {
    test('parses AUTOTEST_CHANNELS_JSON and merges new team channels safely',
        () {
      const rawJson =
          '[{"id":"env_default","kind":"discord","name":"#easy-pos-autotest","url":"https://discord.com/api/webhooks/1/a","enabledByDefault":true},'
          '{"id":"env_hai","kind":"discord","name":"Nhân Hải","url":"https://discord.com/api/webhooks/2/b","enabledByDefault":false},'
          '{"id":"env_tung","kind":"discord","name":"Tùng","url":"https://discord.com/api/webhooks/3/c","enabledByDefault":false}]';

      final List<ReportChannelModel> parsed =
          AutoTestRuntimeSettings.parseChannelsFromJsonString(rawJson);
      expect(parsed.length, 3);
      expect(parsed[0].enabledByDefault, isTrue);
      expect(parsed[1].name, 'Nhân Hải');
      expect(parsed[1].enabledByDefault, isFalse);

      // Existing device where Tester chose ONLY their personal channel ("Nhân Hải"):
      final envDefaults = AutoTestRuntimeSettings(channels: parsed);
      const savedLocal = AutoTestRuntimeSettings(
        testerName: 'Nhân Hải',
        channels: <ReportChannelModel>[
          ReportChannelModel(
            id: 'env_hai',
            kind: ReportChannelKind.discord,
            name: 'Nhân Hải',
            url: 'https://discord.com/api/webhooks/2/b',
            enabledByDefault: true,
          ),
        ],
      );

      final AutoTestRuntimeSettings merged = envDefaults.mergeWith(savedLocal);
      // Preserves Tester's active channel and appends newly seeded channels disabled
      expect(merged.channels.length, 3);
      expect(
        merged.channels
            .where((ReportChannelModel c) => c.enabledByDefault)
            .map((ReportChannelModel c) => c.name)
            .toList(),
        <String>['Nhân Hải'],
      );
    });
  });

  group('AutoTestKit.disable() & serialized init()', () {
    testWidgets(
      'disable() uninstalls FlutterError hook, stops recorder/replayer, clears API buffer and stores',
      (WidgetTester tester) async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('atk_disable_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final FlutterExceptionHandler? originalOnError = FlutterError.onError;
        addTearDown(() => FlutterError.onError = originalOnError);

        await AutoTestKit.init(
          AutoTestKitConfig(
            enabled: true,
            storageDirectoryProvider: () async => tempDir,
          ),
        );
        expect(AutoTestKit.isEnabled, isTrue);
        expect(identical(FlutterError.onError, originalOnError), isFalse);

        // Simulate active recorder + captured API entry + saved case in RAM.
        AutoTestKit.recorder.startRecording();
        expect(AutoTestKit.recorder.isRecording.value, isTrue);
        AutoTestKit.apiInspector.recordCall(
          method: 'POST',
          path: '/api/orders',
          fullUrl: 'https://pos.example.com/api/orders',
          statusCode: 500,
          durationMs: 120,
        );
        expect(AutoTestKit.apiInspector.entries, isNotEmpty);

        // Disable cleanly: everything must be torn down.
        await AutoTestKit.disable();
        expect(AutoTestKit.isEnabled, isFalse);
        expect(identical(FlutterError.onError, originalOnError), isTrue);
        expect(AutoTestKit.recorder.isRecording.value, isFalse);
        expect(AutoTestKit.apiInspector.entries, isEmpty);
        expect(AutoTestKit.savedCases.cases.value, isEmpty);
        expect(AutoTestKit.baselineMaps.baselines.value, isEmpty);
        expect(AutoTestKit.settings.testerName, isEmpty);

        // Calling init(enabled: false) after an active session also disables cleanly.
        await AutoTestKit.init(
          AutoTestKitConfig(
            enabled: true,
            storageDirectoryProvider: () async => tempDir,
          ),
        );
        expect(AutoTestKit.isEnabled, isTrue);
        await AutoTestKit.init(
          AutoTestKitConfig(
            enabled: false,
            storageDirectoryProvider: () async => tempDir,
          ),
        );
        expect(AutoTestKit.isEnabled, isFalse);
        expect(identical(FlutterError.onError, originalOnError), isTrue);
      },
    );

    test('concurrent init/disable calls serialize deterministically', () async {
      final Directory tempDir =
          Directory.systemTemp.createTempSync('atk_serial_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final FlutterExceptionHandler? originalOnError = FlutterError.onError;
      addTearDown(() => FlutterError.onError = originalOnError);

      await Future.wait<void>(<Future<void>>[
        AutoTestKit.init(
          AutoTestKitConfig(
            enabled: true,
            appName: 'First',
            storageDirectoryProvider: () async => tempDir,
          ),
        ),
        AutoTestKit.init(
          AutoTestKitConfig(
            enabled: true,
            appName: 'Second',
            storageDirectoryProvider: () async => tempDir,
          ),
        ),
        AutoTestKit.disable(),
      ]);

      expect(AutoTestKit.isEnabled, isFalse);
      expect(identical(FlutterError.onError, originalOnError), isTrue);
    });
  });

  group('AutoTestSecretStore secure credential persistence', () {
    test(
      'keeps ZERO plaintext secrets in settings.json and restores all secrets via secretStore',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('atk_sec_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final _TestSecretStore secretStore = _TestSecretStore();
        final AutoTestKitConfig cfg = AutoTestKitConfig(
          enabled: true,
          storageDirectoryProvider: () async => tempDir,
          secretStore: secretStore,
        );

        const AutoTestRuntimeSettings saved = AutoTestRuntimeSettings(
          testerName: 'QA Secure',
          jiraApiToken: 'jira-secret-999',
          gitConfig: GitSuiteConfigModel(
            provider: GitProviderType.gitlab,
            baseUrl: 'https://gitlab.example.com',
            projectPath: 'mobile/my_app_autotest',
            branch: 'main',
            accessToken: 'glpat-super-secret',
          ),
          testAccounts: <TestAccountProfileModel>[
            TestAccountProfileModel(
              id: 'acc_1',
              label: 'Prod Test',
              username: '55555',
              password: 'MyRealPassword!23',
            ),
          ],
          channels: <ReportChannelModel>[
            ReportChannelModel(
              id: 'ch_jira',
              kind: ReportChannelKind.jiraRest,
              name: 'Jira',
              url: 'https://jira.example.com',
              projectKey: 'POS',
              email: 'qa@example.com',
              apiToken: 'ch-jira-tok-777',
              authHeader: 'Bearer secret-hdr',
            ),
          ],
        );

        await cfg.saveSettings(saved);

        // Plaintext settings.json MUST NOT contain any password or token.
        final File settingsFile =
            File('${tempDir.path}${Platform.pathSeparator}settings.json');
        final String rawDisk = settingsFile.readAsStringSync();
        expect(rawDisk, isNot(contains('MyRealPassword!23')));
        expect(rawDisk, isNot(contains('glpat-super-secret')));
        expect(rawDisk, isNot(contains('jira-secret-999')));
        expect(rawDisk, isNot(contains('ch-jira-tok-777')));
        expect(rawDisk, isNot(contains('Bearer secret-hdr')));

        // Loading back hydrates every secret seamlessly from secretStore.
        final AutoTestRuntimeSettings loaded = await cfg.loadSettings();
        expect(loaded.jiraApiToken, 'jira-secret-999');
        expect(loaded.gitConfig.accessToken, 'glpat-super-secret');
        expect(loaded.testAccounts.first.password, 'MyRealPassword!23');
        expect(loaded.channels.first.apiToken, 'ch-jira-tok-777');
        expect(loaded.channels.first.authHeader, 'Bearer secret-hdr');

        // exportConfigCode strips account passwords by default.
        final AutoTestRuntimeSettings? imported =
            AutoTestRuntimeSettings.tryParseConfigCode(
          loaded.exportConfigCode(),
        );
        expect(imported, isNotNull);
        expect(imported!.testAccounts.first.password, isEmpty);
      },
    );

    test(
      'defaults to NOT writing plaintext secrets when secretStore is omitted',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('atk_nosec_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final AutoTestKitConfig cfg = AutoTestKitConfig(
          enabled: true,
          storageDirectoryProvider: () async => tempDir,
        );
        const AutoTestRuntimeSettings saved = AutoTestRuntimeSettings(
          testerName: 'QA Plain',
          jiraApiToken: 'should-not-leak',
          gitConfig: GitSuiteConfigModel(accessToken: 'pat-should-not-leak'),
          testAccounts: <TestAccountProfileModel>[
            TestAccountProfileModel(
              id: 'acc_1',
              label: 'Prod',
              username: 'tester',
              password: 'pass-should-not-leak',
            ),
          ],
        );

        await cfg.saveSettings(saved);
        final File settingsFile =
            File('${tempDir.path}${Platform.pathSeparator}settings.json');
        final String rawDisk = settingsFile.readAsStringSync();
        expect(rawDisk, isNot(contains('pass-should-not-leak')));
        expect(rawDisk, isNot(contains('pat-should-not-leak')));
        expect(rawDisk, isNot(contains('should-not-leak')));
      },
    );

    test(
      'migrates legacy plaintext secrets into secretStore and scrubs settings.json on load',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('atk_mig_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        // Simulate legacy plaintext settings.json written by an older version.
        const AutoTestRuntimeSettings legacy = AutoTestRuntimeSettings(
          testerName: 'Legacy QA',
          gitConfig: GitSuiteConfigModel(
            provider: GitProviderType.github,
            baseUrl: 'https://api.github.com',
            projectPath: 'org/my_app_autotest',
            branch: 'main',
            accessToken: 'ghp-legacy-token',
          ),
          testAccounts: <TestAccountProfileModel>[
            TestAccountProfileModel(
              id: 'acc_old',
              label: 'Old',
              username: 'olduser',
              password: 'OldPlaintextPassword',
            ),
          ],
        );
        final File settingsFile =
            File('${tempDir.path}${Platform.pathSeparator}settings.json');
        settingsFile.writeAsStringSync(jsonEncode(legacy.toJson()));

        final _TestSecretStore secretStore = _TestSecretStore();
        final AutoTestKitConfig cfg = AutoTestKitConfig(
          enabled: true,
          storageDirectoryProvider: () async => tempDir,
          secretStore: secretStore,
        );

        final AutoTestRuntimeSettings loaded = await cfg.loadSettings();
        expect(loaded.gitConfig.accessToken, 'ghp-legacy-token');
        expect(loaded.testAccounts.first.password, 'OldPlaintextPassword');

        // settings.json on disk must now be scrubbed clean!
        final String scrubbedDisk = settingsFile.readAsStringSync();
        expect(scrubbedDisk, isNot(contains('OldPlaintextPassword')));
        expect(scrubbedDisk, isNot(contains('ghp-legacy-token')));
      },
    );
  });
}

void _hardeningTests() {
  group('Secret store failures & wipe on revoke', () {
    test('failed read does not let a later save overwrite the secrets blob',
        () async {
      final Directory tempDir =
          Directory.systemTemp.createTempSync('atk_fail_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final _FlakySecretStore store = _FlakySecretStore();
      final List<String> errors = <String>[];
      final AutoTestKitConfig cfg = AutoTestKitConfig(
        enabled: true,
        storageDirectoryProvider: () async => tempDir,
        secretStore: store,
        onSecretStoreError: (String op, Object _) => errors.add(op),
      );
      const AutoTestRuntimeSettings withSecret = AutoTestRuntimeSettings(
        jiraApiToken: 'keep-me',
        testAccounts: <TestAccountProfileModel>[
          TestAccountProfileModel(id: 'a', label: 'A', password: 'pw-1'),
        ],
      );
      await cfg.saveSettings(withSecret);
      final String before = store._data.values.single;

      store.failReads = true;
      final AutoTestRuntimeSettings degraded = await cfg.loadSettings();
      expect(errors, contains('read'));

      // Saving the degraded (secret-less) settings must NOT clobber the blob.
      await cfg.saveSettings(degraded);
      expect(store._data.values.single, before);

      // Once the store recovers, hydration restores everything.
      store.failReads = false;
      final AutoTestRuntimeSettings ok = await cfg.loadSettings();
      expect(ok.jiraApiToken, 'keep-me');
    });

    test('write errors are reported through onSecretStoreError', () async {
      final Directory tempDir =
          Directory.systemTemp.createTempSync('atk_werr_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final _FlakySecretStore store = _FlakySecretStore()..failWrites = true;
      final List<String> errors = <String>[];
      final AutoTestKitConfig cfg = AutoTestKitConfig(
        enabled: true,
        storageDirectoryProvider: () async => tempDir,
        secretStore: store,
        onSecretStoreError: (String op, Object _) => errors.add(op),
      );
      await cfg.saveSettings(
        const AutoTestRuntimeSettings(jiraApiToken: 'x'),
      );
      expect(errors, <String>['write']);
    });

    test('disable(wipeStorage: true) deletes disk files and secrets', () async {
      final Directory tempDir =
          Directory.systemTemp.createTempSync('atk_wipe_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final _TestSecretStore store = _TestSecretStore();
      final AutoTestKitConfig cfg = AutoTestKitConfig(
        enabled: true,
        storageDirectoryProvider: () async => tempDir,
        secretStore: store,
      );
      await AutoTestKit.init(cfg);
      await cfg.saveSettings(
        const AutoTestRuntimeSettings(jiraApiToken: 'tok'),
      );
      for (final String name in AutoTestKitConfig.persistedFileNames) {
        File('${tempDir.path}${Platform.pathSeparator}$name')
            .writeAsStringSync('{}');
      }
      expect(store._data, isNotEmpty);

      await AutoTestKit.disable();
      expect(
        File('${tempDir.path}${Platform.pathSeparator}saved_cases.json')
            .existsSync(),
        isTrue,
        reason: 'plain disable keeps data on disk',
      );

      await AutoTestKit.init(cfg);
      await AutoTestKit.disable(wipeStorage: true);
      for (final String name in AutoTestKitConfig.persistedFileNames) {
        expect(
          File('${tempDir.path}${Platform.pathSeparator}$name').existsSync(),
          isFalse,
          reason: name,
        );
      }
      expect(store._data, isEmpty);
    });
  });
}

class _FlakySecretStore extends _TestSecretStore {
  bool failReads = false;
  bool failWrites = false;

  @override
  Future<String?> read(String key) async {
    if (failReads) throw StateError('keystore unavailable');
    return super.read(key);
  }

  @override
  Future<void> write({required String key, required String value}) async {
    if (failWrites) throw StateError('keystore unavailable');
    return super.write(key: key, value: value);
  }
}

class _TestSecretStore extends AutoTestSecretStore {
  final Map<String, String> _data = <String, String>{};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }
}
