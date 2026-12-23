import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Reporters & Multi-Channel Settings', () {
    test(
      'LocalFileReporter persists session.json, draft.yaml, api_trace.json, and PNG',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('atk_test_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final AutoTestKitConfig cfg = AutoTestKitConfig(
          enabled: true,
          appId: 'dev.test.app',
          appName: 'Test App',
          storageDirectoryProvider: () async => tempDir,
        );

        final LocalFileReporter reporter = LocalFileReporter(cfg);
        final AutoTestReportBundle bundle = AutoTestReportBundle(
          kind: AutoTestReportKind.bugReport,
          session: const RecordedSessionModel(
            sessionName: 'checkout_bug',
            appId: 'dev.test.app',
            appName: 'Test App',
            environment: 'staging',
            startedAtIso: '2026-12-17T00:00:00Z',
            endedAtIso: '2026-12-17T00:01:00Z',
            testerName: 'Lan QA',
            steps: <RecordedStepModel>[
              RecordedStepModel(
                stepIndex: 1,
                timestampIso: '2026-12-17T00:00:10Z',
                actionType: RecordedActionType.tap,
                route: '/checkout',
                semanticsId: 'checkout_btn_pay',
              ),
            ],
          ),
          draftYaml:
              'appId: dev.test.app\n---\n- tapOn:\n    id: "checkout_btn_pay"\n',
          settings: const AutoTestRuntimeSettings(testerName: 'Lan QA'),
          bug: const RecordedBugModel(
            title: 'Missing warehouseId',
            category: BugCategory.wrongApiPayload,
            severity: BugSeverity.high,
            description: 'warehouseId is null on topping',
            route: '/checkout',
            timestampIso: '2026-12-17T00:01:00Z',
            highlightedFields: <HighlightedFieldModel>[
              HighlightedFieldModel(
                apiSeq: 1,
                apiPath: '/bill/create',
                section: 'request',
                fieldPath: 'products[0].toppings[0].warehouseId',
                actualValue: 'null',
                expectedNote: '101',
              ),
            ],
          ),
          annotatedScreenshotPng: Uint8List.fromList(<int>[137, 80, 78, 71]),
          attachedApis: const <RecordedApiEntryModel>[
            RecordedApiEntryModel(
              seq: 1,
              timestampIso: '2026-12-17T00:00:50Z',
              method: 'POST',
              path: '/bill/create',
              fullUrl: 'https://api.example.com/bill/create',
              statusCode: 200,
            ),
          ],
        );

        final AutoTestReportResult res = await reporter.send(bundle);
        expect(res.success, isTrue);

        final Directory outDir = Directory(res.localPath);
        expect(File('${outDir.path}/session.json').existsSync(), isTrue);
        expect(File('${outDir.path}/draft.yaml').existsSync(), isTrue);
        expect(File('${outDir.path}/api_trace.json').existsSync(), isTrue);
        expect(File('${outDir.path}/bug_annotated.png').existsSync(), isTrue);
        expect(
          jsonDecode(File('${outDir.path}/session.json').readAsStringSync()),
          isA<Map<Object?, Object?>>(),
        );

        const JiraIssueReporter jira = JiraIssueReporter();
        final String jiraDesc = jira.buildJiraDescription(bundle);
        expect(jiraDesc, contains('Lan QA'));
        expect(jiraDesc, contains('checkout_btn_pay'));
        expect(jiraDesc, contains('products[0].toppings[0].warehouseId'));
      },
    );

    test(
      'AutoTestRuntimeSettings persists multiple custom channels cleanly',
      () async {
        final Directory tempDir =
            Directory.systemTemp.createTempSync('atk_ch_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final _InMemorySecretStore secrets = _InMemorySecretStore();
        final AutoTestKitConfig cfg = AutoTestKitConfig(
          enabled: true,
          storageDirectoryProvider: () async => tempDir,
          secretStore: secrets,
        );
        const AutoTestRuntimeSettings saved = AutoTestRuntimeSettings(
          testerName: 'Lan QA',
          channels: <ReportChannelModel>[
            ReportChannelModel(
              id: 'ch_1',
              kind: ReportChannelKind.discord,
              name: '#autotest-lan',
              url: 'https://discord.com/api/webhooks/123/abcdef',
            ),
            ReportChannelModel(
              id: 'ch_2',
              kind: ReportChannelKind.jiraRest,
              name: 'Jira EPM',
              url: 'https://company.atlassian.net',
              projectKey: 'EPM',
              email: 'qa@company.com',
              apiToken: 'tok-123',
            ),
            ReportChannelModel(
              id: 'ch_3',
              kind: ReportChannelKind.customWebhook,
              name: 'Slack QA',
              url: 'https://hooks.slack.com/services/T00/B00/XXXX',
            ),
          ],
        );
        await cfg.saveSettings(saved);
        final AutoTestRuntimeSettings loaded = await cfg.loadSettings();
        expect(loaded.testerName, 'Lan QA');
        expect(loaded.effectiveChannels.length, 3);
        expect(loaded.effectiveChannels[0].safeSummary, contains('...abcdef'));
        expect(loaded.effectiveChannels[1].kind, ReportChannelKind.jiraRest);
        expect(loaded.effectiveChannels[2].name, 'Slack QA');

        // Verify 1-line backup/restore config code round-trip.
        final String code = saved.exportConfigCode();
        expect(code, startsWith('autotestkit://cfg/'));
        final AutoTestRuntimeSettings? restored =
            AutoTestRuntimeSettings.tryParseConfigCode(code);
        expect(restored, isNotNull);
        expect(restored!.testerName, 'Lan QA');
        expect(restored.effectiveChannels.length, 3);
      },
    );

    test(
      'SessionArtifactsBuilder builds UTF-8 BOM Excel CSV, AI prompt, and standard YAML path',
      () async {
        const RecordedSessionModel session = RecordedSessionModel(
          caseCode: 'TC_SALES_015',
          suiteName: 'sales',
          sessionName: 'Tạo đơn chuyển khoản VietQR',
          expectedResult: 'Hiển thị màn hình thanh toán thành công',
          appId: 'dev.test.app',
          appName: 'Test App',
          environment: 'staging',
          startedAtIso: '2026-12-17T08:00:00Z',
          endedAtIso: '2026-12-17T08:02:00Z',
          testerName: 'Lan QA',
          steps: <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-17T08:00:10Z',
              actionType: RecordedActionType.tap,
              semanticsId: 'sales.checkout_btn',
              fallbackLabel: 'Thanh toán',
              route: '/sales/cart',
            ),
            RecordedStepModel(
              stepIndex: 2,
              timestampIso: '2026-12-17T08:00:25Z',
              actionType: RecordedActionType.input,
              semanticsId: 'auth.password_input',
              textValue: 'secret123',
              masked: true,
              route: '/sales/checkout',
            ),
          ],
        );

        expect(
          session.recommendedYamlPath,
          'flows/sales/baseline/TC_SALES_015_tao_don_chuyen_khoan_vietqr.yaml',
        );

        final String csv = SessionArtifactsBuilder.buildExcelCsv(session);
        expect(csv, startsWith('\uFEFFMa_TC,Module,'));
        expect(csv, contains('"TC_SALES_015","sales",'));
        expect(csv, contains('sales.checkout_btn'));
        expect(csv, contains(r'${TEST_PASSWORD}'));
        expect(csv, isNot(contains('secret123')));
        expect(csv, contains('Hiển thị màn hình thanh toán thành công'));

        final String prompt = SessionArtifactsBuilder.buildAiPrompt(session);
        expect(prompt, contains('TC_SALES_015'));
        expect(prompt, contains(session.recommendedYamlPath));
        expect(prompt, contains('sales.checkout_btn'));
        expect(prompt, contains('## Ví dụ mẫu (EX)'));
        expect(prompt, contains('### EX 1'));
        expect(prompt, contains('assertFormula'));

        final String custom = SessionArtifactsBuilder.buildAiPrompt(
          session,
          examples: const <String>['# Case: MY_EXAMPLE_ONLY\n- tapOn: x'],
        );
        expect(custom, contains('MY_EXAMPLE_ONLY'));
        expect(custom, isNot(contains('TC_SALES_001')));

        final Directory tempDir =
            Directory.systemTemp.createTempSync('atk_artifacts_');
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final AutoTestKitConfig cfg = AutoTestKitConfig(
          enabled: true,
          storageDirectoryProvider: () async => tempDir,
        );
        final LocalFileReporter reporter = LocalFileReporter(cfg);
        final AutoTestReportResult result = await reporter.send(
          AutoTestReportBundle(
            kind: AutoTestReportKind.recordedFlow,
            session: session,
            settings: const AutoTestRuntimeSettings(testerName: 'Lan QA'),
            draftYaml: DraftYamlBuilder.build(
              appId: session.appId,
              steps: session.steps,
            ),
            excelStepsCsv: csv,
            aiPromptMarkdown: prompt,
          ),
        );
        expect(result.success, isTrue);
        final String outDir = result.localPath;
        expect(
          File('$outDir/${session.fileStem}_steps.csv').existsSync(),
          isTrue,
        );
        expect(
          File('$outDir/${session.fileStem}_ai_prompt.md').existsSync(),
          isTrue,
        );

        // Verify smart keyboard/modal dismiss YAML & lean session.json summary.
        final String dismissYaml = DraftYamlBuilder.build(
          appId: 'dev.test.app',
          steps: const <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-17T08:00:00Z',
              actionType: RecordedActionType.dismissKeyboard,
              route: '/login',
              tapPointPercent: '50%,20%',
            ),
            RecordedStepModel(
              stepIndex: 2,
              timestampIso: '2026-12-17T08:00:05Z',
              actionType: RecordedActionType.dismissOverlay,
              route: '/sales',
              tapPointPercent: '10%,8%',
            ),
          ],
        );
        expect(dismissYaml, contains('- hideKeyboard'));
        expect(dismissYaml, contains('point: "10%,8%"'));

        final Map<String, Object?> sessionJson = session.toJson();
        expect(sessionJson.containsKey('apiSummary'), isTrue);
        expect(sessionJson.containsKey('apiEntries'), isFalse);

        // Verify strict AssertRuleType YAML & Excel CSV generation.
        final String assertYaml = DraftYamlBuilder.build(
          appId: 'dev.test.app',
          steps: const <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-17T08:01:00Z',
              actionType: RecordedActionType.assertPin,
              route: '/checkout',
              semanticsId: 'checkout_status',
              textValue: 'Đã thanh toán',
              assertRule: AssertRuleType.equals,
              expectedValue: 'Đã thanh toán',
            ),
            RecordedStepModel(
              stepIndex: 2,
              timestampIso: '2026-12-17T08:01:05Z',
              actionType: RecordedActionType.assertPin,
              route: '/checkout',
              semanticsId: 'checkout_total',
              textValue: '115.500',
              assertRule: AssertRuleType.formula,
              expectedValue: 'đơn giá * SL - giảm 10%',
            ),
            RecordedStepModel(
              stepIndex: 3,
              timestampIso: '2026-12-17T08:01:10Z',
              actionType: RecordedActionType.assertPin,
              route: '/checkout',
              semanticsId: 'checkout_error_banner',
              assertRule: AssertRuleType.notVisible,
            ),
          ],
        );
        expect(assertYaml, contains('text: "Đã thanh toán"'));
        expect(assertYaml, contains('- assertFormula:'));
        expect(assertYaml, contains('- assertNotVisible:'));

        // Verify ScreenSnapshotModel JSON & merge.
        const ScreenSnapshotModel s1 = ScreenSnapshotModel(
          screenKey: '/sales',
          route: '/sales',
          capturedAtIso: '2026-12-17T08:00:00Z',
          trigger: 'auto_route',
          keys: <String, String>{'btn_pay': 'Thanh toán'},
          unkeyedTexts: <String>['Tổng tiền cần thanh toán'],
        );
        const ScreenSnapshotModel s2 = ScreenSnapshotModel(
          screenKey: '/sales',
          route: '/sales',
          capturedAtIso: '2026-12-17T08:01:00Z',
          trigger: 'manual_scan',
          keys: <String, String>{'btn_cancel': 'Huỷ'},
          unkeyedTexts: <String>['Khách trả'],
        );
        final ScreenSnapshotModel merged = s1.merge(s2);
        expect(merged.keys.length, 2);
        expect(merged.unkeyedTexts.length, 2);
        final String mapJson = SessionArtifactsBuilder.buildScreenMapsJson(
          RecordedSessionModel(
            sessionName: 'map_test',
            appId: 'dev.test.app',
            appName: 'Test',
            environment: 'dev',
            startedAtIso: '',
            endedAtIso: '2026-12-17T08:01:00Z',
            screenSnapshots: <String, ScreenSnapshotModel>{'/sales': merged},
          ),
        );
        expect(mapJson, contains('"btn_pay": "Thanh toán"'));
        expect(mapJson, contains('Khách trả'));
      },
    );

    test('SavedTestCaseModel GZIP short share code and backup bundle round-trip', () {
      const SavedTestCaseModel tc = SavedTestCaseModel(
        id: 'case_1',
        caseCode: 'TC_01',
        title: 'Test giảm giá 10%',
        expectedResult: 'Tổng tiền đúng 90.000đ',
        createdAtIso: '2026-12-17T16:20:00Z',
        status: SavedCaseStatus.failed,
        route: '/order',
        steps: <RecordedStepModel>[
          RecordedStepModel(
            stepIndex: 1,
            timestampIso: '',
            actionType: RecordedActionType.tap,
            route: '/order',
            semanticsId: 'order_btn_discount',
            fallbackLabel: 'Giảm giá',
          ),
          RecordedStepModel(
            stepIndex: 2,
            timestampIso: '',
            actionType: RecordedActionType.input,
            route: '/order',
            semanticsId: 'order_input_discount',
            textValue: '10',
          ),
        ],
      );

      final String shortCode = tc.exportShareCode();
      expect(shortCode, startsWith('autotestkit://casez/'));
      expect(shortCode.length, lessThan(400));

      final List<SavedTestCaseModel> fromCode =
          SavedTestCaseModel.tryImportMany(shortCode);
      expect(fromCode, hasLength(1));
      expect(fromCode.first.title, 'Test giảm giá 10%');
      expect(fromCode.first.steps.length, 2);
      expect(fromCode.first.steps.first.semanticsId, 'order_btn_discount');
      expect(fromCode.first.steps.last.textValue, '10');

      final String bundleJson = SavedTestCaseModel.exportBundleJson(
        <SavedTestCaseModel>[tc],
      );
      final List<SavedTestCaseModel> fromBundle =
          SavedTestCaseModel.tryImportMany(bundleJson);
      expect(fromBundle, hasLength(1));
      expect(fromBundle.first.id, 'case_1');
      expect(fromBundle.first.status, SavedCaseStatus.failed);
    });
  });
}

class _InMemorySecretStore extends AutoTestSecretStore {
  final Map<String, String> _map = <String, String>{};

  @override
  Future<String?> read(String key) async => _map[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _map[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _map.remove(key);
  }
}
