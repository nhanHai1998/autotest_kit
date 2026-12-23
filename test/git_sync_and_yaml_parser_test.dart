import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

class _InMemorySavedCasesRepo implements SavedCasesRepository {
  final ValueNotifier<List<SavedTestCaseModel>> _notifier =
      ValueNotifier<List<SavedTestCaseModel>>(<SavedTestCaseModel>[]);

  @override
  ValueListenable<List<SavedTestCaseModel>> watchCases() => _notifier;

  @override
  List<SavedTestCaseModel> getAll() => _notifier.value;

  @override
  Future<SavedTestCaseModel> upsert(SavedTestCaseModel item) async {
    final List<SavedTestCaseModel> next = List<SavedTestCaseModel>.from(
      _notifier.value,
    );
    final int idx = next.indexWhere((SavedTestCaseModel c) => c.id == item.id);
    if (idx >= 0) {
      next[idx] = item;
    } else {
      next.add(item);
    }
    _notifier.value = next;
    return item;
  }

  @override
  Future<void> updateVerdict({
    required String id,
    required SavedCaseStatus status,
    String note = '',
  }) async {}

  @override
  Future<void> delete(String id) async {
    _notifier.value = _notifier.value
        .where((SavedTestCaseModel c) => c.id != id)
        .toList();
  }

  @override
  Future<void> clearAll() async {
    _notifier.value = <SavedTestCaseModel>[];
  }

  @override
  Future<String> fetchRemotePayload(String url) async => '';
}

class _FakeGitDatasource extends GitCaseRemoteDatasource {
  _FakeGitDatasource({
    required this.files,
    required this.contents,
  });

  final List<GitRemoteFileEntry> files;
  final Map<String, String> contents;
  final List<String> pushedPaths = <String>[];
  final Map<String, String> pushedContents = <String, String>{};

  @override
  Future<List<GitRemoteFileEntry>> listCaseFiles({
    required GitSuiteConfigModel config,
  }) async =>
      files;

  @override
  Future<String> fetchFileContent({
    required GitSuiteConfigModel config,
    required String filePath,
  }) async =>
      contents[filePath] ?? '';

  @override
  Future<GitPushFileResult> pushCaseFile({
    required GitSuiteConfigModel config,
    required String filePath,
    required String content,
    required String commitMessage,
  }) async {
    pushedPaths.add(filePath);
    pushedContents[filePath] = content;
    return GitPushFileResult(
      success: true,
      message: 'OK',
      filePath: filePath,
    );
  }
}

void main() {
  yamlImportTests();
  group('GitSuiteConfigModel', () {
    test('encodes GitLab nested namespace path and serializes round-trip', () {
      const GitSuiteConfigModel cfg = GitSuiteConfigModel(
        provider: GitProviderType.gitlab,
        baseUrl: 'https://gitlab.company.vn/',
        projectPath: 'mobile/qa/easy_pos_autotest',
        branch: 'dev',
        directoryPath: '/flows/',
        accessToken: 'glpat-secret',
      );

      expect(cfg.isConfigured, isTrue);
      expect(cfg.normalizedBaseUrl, 'https://gitlab.company.vn');
      expect(cfg.normalizedDirectoryPath, 'flows');
      expect(cfg.encodedProjectPath, 'mobile%2Fqa%2Feasy_pos_autotest');

      final GitSuiteConfigModel restored =
          GitSuiteConfigModel.fromJson(cfg.toJson());
      expect(restored.provider, GitProviderType.gitlab);
      expect(restored.projectPath, 'mobile/qa/easy_pos_autotest');
      expect(restored.branch, 'dev');
      expect(restored.directoryPath, 'flows');
      expect(restored.accessToken, 'glpat-secret');
    });
  });

  group('MaestroYamlCaseParser', () {
    test('parses metadata, tapOn id, inputText, assertVisible & back', () {
      const String yaml = '''
# Title: Tao don hang tien mat
# Case: TC_BILL_01
# Route: /~BILL/CREATE_ORDER
# Expected: Thanh toan thanh cong
appId: com.example.pos
---
- tapOn:
    id: "bill_create_order_tap_select_product_sp01"
- tapOn:
    id: "bill_create_order_btn_view_cart"
- inputText: "Khach VIP"
- assertVisible:
    id: "bill_create_order_res_order_total_price"
    text: "50,000"
- back
''';

      final SavedTestCaseModel? parsed = MaestroYamlCaseParser.parse(
        yamlText: yaml,
        filePath: 'flows/bill/01_create_order_cash.yaml',
      );

      expect(parsed, isNotNull);
      expect(parsed!.caseCode, 'TC_BILL_01');
      expect(parsed.title, 'Tao don hang tien mat');
      expect(parsed.route, '/~BILL/CREATE_ORDER');
      expect(parsed.expectedResult, 'Thanh toan thanh cong');
      expect(parsed.groupName, 'bill');
      expect(parsed.isFromGit, isTrue);
      expect(parsed.steps.length, 5);
      expect(parsed.steps[0].actionType, RecordedActionType.tap);
      expect(
        parsed.steps[0].semanticsId,
        'bill_create_order_tap_select_product_sp01',
      );
      expect(parsed.steps[2].actionType, RecordedActionType.input);
      expect(parsed.steps[2].textValue, 'Khach VIP');
      expect(parsed.steps[3].actionType, RecordedActionType.assertPin);
      expect(parsed.steps[3].expectedValue, '50,000');
      expect(parsed.steps[4].semanticsId, 'back');
    });
  });

  group('SyncGitCasesUseCase & PushCaseToGitUseCase', () {
    test('syncs YAML + JSON from GitLab while preserving prior run status', () async {
      final _InMemorySavedCasesRepo repo = _InMemorySavedCasesRepo();
      // Pre-seed an existing synced case that previously failed on this phone.
      await repo.upsert(
        const SavedTestCaseModel(
          id: 'git_flows_bill_create_yaml',
          caseCode: 'TC_01',
          title: 'Old title',
          expectedResult: '',
          createdAtIso: '2026-01-01T00:00:00Z',
          steps: <RecordedStepModel>[],
          status: SavedCaseStatus.failed,
          lastNote: 'Failed yesterday',
          sourcePath: 'flows/bill/create.yaml',
          groupName: 'bill',
        ),
      );

      final _FakeGitDatasource ds = _FakeGitDatasource(
        files: const <GitRemoteFileEntry>[
          GitRemoteFileEntry(path: 'flows/bill/create.yaml', name: 'create.yaml'),
          GitRemoteFileEntry(path: 'flows/table/merge.json', name: 'merge.json'),
        ],
        contents: <String, String>{
          'flows/bill/create.yaml': '''
# Title: Tao don moi
# Case: TC_01
---
- tapOn:
    id: "btn_pay"
''',
          'flows/table/merge.json':
              '{"id":"local_1","caseCode":"TC_TB_01","title":"Ghep ban","expectedResult":"OK","createdAtIso":"2026-01-01T00:00:00Z","route":"/table","steps":[{"stepIndex":1,"timestampIso":"2026-01-01T00:00:00Z","actionType":"tap","route":"/table","semanticsId":"table_tap_merge"}]}',
        },
      );

      final SyncGitCasesUseCase syncUseCase = SyncGitCasesUseCase(
        repository: repo,
        remoteDatasource: ds,
      );
      const GitSuiteConfigModel config = GitSuiteConfigModel(
        provider: GitProviderType.gitlab,
        baseUrl: 'https://gitlab.company.vn',
        projectPath: 'qa/autotest',
        branch: 'main',
        directoryPath: 'flows',
      );

      final SyncGitCasesResult res = await syncUseCase(config: config);
      expect(res.isSuccess, isTrue);
      expect(res.syncedCount, 2);
      expect(repo.getAll().length, 2);

      final SavedTestCaseModel syncedBill = repo
          .getAll()
          .firstWhere((SavedTestCaseModel c) => c.id == 'git_flows_bill_create_yaml');
      expect(syncedBill.title, 'Tao don moi');
      expect(syncedBill.status, SavedCaseStatus.failed);
      expect(syncedBill.lastNote, 'Failed yesterday');

      // Test pushing a local case up to GitLab.
      final PushCaseToGitUseCase pushUseCase = PushCaseToGitUseCase(
        repository: repo,
        remoteDatasource: ds,
      );
      final GitPushFileResult pushRes = await pushUseCase(
        testCase: syncedBill.copyWith(sourcePath: ''),
        config: config,
        testerName: 'Hai QA',
      );
      expect(pushRes.success, isTrue);
      expect(ds.pushedPaths, <String>['flows/tc_01.json']);
    });

    test('PushCaseToGitUseCase sanitizes credentials into placeholders before commit', () async {
      final _InMemorySavedCasesRepo repo = _InMemorySavedCasesRepo();
      final _FakeGitDatasource ds = _FakeGitDatasource(
        files: const <GitRemoteFileEntry>[],
        contents: const <String, String>{},
      );
      final PushCaseToGitUseCase pushUseCase = PushCaseToGitUseCase(
        repository: repo,
        remoteDatasource: ds,
      );
      const TestAccountProfileModel account = TestAccountProfileModel(
        id: 'acc_1',
        label: 'Thu ngan 1',
        username: '0987654321',
        password: 'MySuperSecretPassword!',
        tenantCode: 'MST0101',
        extraVariables: <String, String>{'PIN': '9988'},
      );
      const SavedTestCaseModel loginCase = SavedTestCaseModel(
        id: 'local_login',
        caseCode: 'TC_LOGIN_01',
        title: 'Dang nhap',
        expectedResult: 'Vao man Home',
        createdAtIso: '2026-12-18T00:00:00Z',
        route: '/login',
        steps: <RecordedStepModel>[
          RecordedStepModel(
            stepIndex: 1,
            timestampIso: '2026-12-18T00:00:01Z',
            actionType: RecordedActionType.input,
            route: '/login',
            semanticsId: 'login_input_tenant',
            textValue: 'MST0101',
          ),
          RecordedStepModel(
            stepIndex: 2,
            timestampIso: '2026-12-18T00:00:02Z',
            actionType: RecordedActionType.input,
            route: '/login',
            semanticsId: 'login_input_user',
            textValue: '0987654321',
          ),
          RecordedStepModel(
            stepIndex: 3,
            timestampIso: '2026-12-18T00:00:03Z',
            actionType: RecordedActionType.input,
            route: '/login',
            semanticsId: 'login_input_pass',
            textValue: 'MySuperSecretPassword!',
            masked: true,
          ),
        ],
      );
      const GitSuiteConfigModel config = GitSuiteConfigModel(
        provider: GitProviderType.gitlab,
        baseUrl: 'https://gitlab.company.vn',
        projectPath: 'qa/autotest',
        branch: 'main',
        directoryPath: 'flows',
      );

      final GitPushFileResult res = await pushUseCase(
        testCase: loginCase,
        config: config,
        activeAccount: account,
      );
      expect(res.success, isTrue);
      final String pushed = ds.pushedContents['flows/tc_login_01.json'] ?? '';
      expect(pushed, isNot(contains('MySuperSecretPassword!')));
      expect(pushed, isNot(contains('0987654321')));
      expect(pushed, isNot(contains('MST0101')));
      expect(pushed, contains(r'${USERNAME}'));
      expect(pushed, contains(r'${PASSWORD}'));
      expect(pushed, contains(r'${TENANT_CODE}'));
    });
  });

  group('TestAccountProfileModel & YAML env variables', () {
    test('resolves placeholders, supports YAML env fallback, and reports missing vars', () {
      const TestAccountProfileModel acc = TestAccountProfileModel(
        id: 'acc_qa_1',
        label: 'QA Staging 1',
        role: 'Thu ngan',
        environment: 'staging',
        username: '0901234567',
        password: 'secret_pass',
        tenantCode: 'CH001',
        extraVariables: <String, String>{'TABLE_NAME': 'Ban 05'},
      );

      final ({String resolved, List<String> missingVariables}) r1 =
          acc.resolveTemplate(
        r'${USERNAME}|${PASSWORD}|${TAX_CODE}|${TABLE_NAME}|${YAML_DEFAULT}',
        fallbackVariables: const <String, String>{'YAML_DEFAULT': 'Ca phe'},
      );
      expect(r1.missingVariables, isEmpty);
      expect(r1.resolved, '0901234567|secret_pass|CH001|Ban 05|Ca phe');

      final ({String resolved, List<String> missingVariables}) r2 =
          acc.resolveTemplate(r'${UNKNOWN_KEY}');
      expect(r2.missingVariables, <String>['UNKNOWN_KEY']);

      final TestAccountProfileModel restored =
          TestAccountProfileModel.fromJson(acc.toJson());
      expect(restored.label, 'QA Staging 1');
      expect(restored.username, '0901234567');
      expect(restored.password, 'secret_pass');
      expect(restored.tenantCode, 'CH001');
      expect(restored.extraVariables['TABLE_NAME'], 'Ban 05');
    });

    test('MaestroYamlCaseParser parses header env block and preserves placeholders', () {
      const String yaml = '''
# Title: Dang nhap nhieu may
# Case: TC_AUTH_01
# Role: Thu ngan
appId: com.example.pos
env:
  PRODUCT_QUERY: "Tra dao"
---
- tapOn:
    id: "login_input_username"
- inputText: "\${USERNAME}"
- tapOn:
    id: "login_input_password"
- inputText: "\${PASSWORD}"
''';
      final SavedTestCaseModel? parsed = MaestroYamlCaseParser.parse(
        yamlText: yaml,
        filePath: 'flows/auth/login.yaml',
      );
      expect(parsed, isNotNull);
      expect(parsed!.requiredRole, 'Thu ngan');
      expect(parsed.envVariables['PRODUCT_QUERY'], 'Tra dao');
      expect(parsed.steps[1].textValue, r'${USERNAME}');
      expect(parsed.steps[3].textValue, r'${PASSWORD}');
    });
  });

  test('built-in AI prompt example is parseable by MaestroYamlCaseParser', () {
    final SavedTestCaseModel? parsed = MaestroYamlCaseParser.parse(
      yamlText: SessionArtifactsBuilder.defaultAiPromptExample,
      filePath: 'flows/sales/cases/TC_SALES_001_thanh_toan_tien_mat.yaml',
    );
    expect(parsed, isNotNull);
    expect(parsed!.caseCode, 'TC_SALES_001');
    expect(parsed.steps, isNotEmpty);
  });
}

void yamlImportTests() {
  group('MaestroParseReport & ImportYamlCasesUseCase', () {
    const String yaml = r'''
# Title: Case co lenh la
# Case: TC_X_001
appId: com.example.app
---
- runFlow: ../subflows/reset_home.yaml
- tapOn:
    id: "a_btn"
- captureId:
    name: "x"
    id: "y"
- assertApiResponse:
    endpoint: "/order/create"
    statusCode: 200
    equalsText:
      status: "true"
- repeat:
    times: 2
''';

    test('parseWithReport lists ignored commands, options and missing subflows',
        () {
      final MaestroParseResult r = MaestroYamlCaseParser.parseWithReport(
        yamlText: yaml,
        filePath: 'flows/x/cases/TC_X_001.yaml',
      );
      expect(r.caseModel, isNotNull);
      expect(r.report.ignoredCommands, containsAll(<String>['captureId', 'repeat']));
      expect(r.report.ignoredOptions, contains('assertApiResponse.equalsText'));
      expect(r.report.missingSubflows, isNotEmpty);
      expect(r.report.hasWarnings, isTrue);
    });

    test('supported-only case has no warnings', () {
      final MaestroParseResult r = MaestroYamlCaseParser.parseWithReport(
        yamlText: SessionArtifactsBuilder.defaultAiPromptExample
            .replaceAll('- runFlow: ../../../subflows/reset_home.yaml\n', ''),
        filePath: 'flows/sales/cases/TC_SALES_001.yaml',
      );
      expect(r.report.describe(), isEmpty);
    });

    test('looksLikeYaml distinguishes YAML from url / json / share code', () {
      expect(ImportYamlCasesUseCase.looksLikeYaml(yaml), isTrue);
      expect(ImportYamlCasesUseCase.looksLikeYaml('https://x.com/a.yaml'), isFalse);
      expect(ImportYamlCasesUseCase.looksLikeYaml('{"a":1}'), isFalse);
      expect(ImportYamlCasesUseCase.looksLikeYaml('autotestkit://casez/abc'), isFalse);
    });

    test('preview splits multiple files, groups them and does not save', () {
      final _InMemorySavedCasesRepo repo = _InMemorySavedCasesRepo();
      final ImportYamlCasesUseCase uc = ImportYamlCasesUseCase(repo);
      const String two = '''
# ===== file: flows/sales/cases/TC_S_001.yaml =====
# Case: TC_S_001
appId: a
---
- tapOn:
    id: "x"
# ===== file: flows/voucher/cases/TC_V_001.yaml =====
# Case: TC_V_001
appId: a
---
- tapOn:
    id: "y"
''';
      final YamlImportPreview p = uc.preview(two);
      expect(p.entries.map((YamlImportEntry e) => e.caseModel.caseCode),
          <String>['TC_S_001', 'TC_V_001']);
      expect(p.entries.first.caseModel.groupName, 'sales/cases');
      expect(p.entries.first.caseModel.isFromGit, isFalse);
      expect(p.entries.first.caseModel.id, startsWith('yaml_'));
      expect(repo.getAll(), isEmpty);
    });

    test('commit upserts by stable id (re-paste replaces, no duplicates)',
        () async {
      final _InMemorySavedCasesRepo repo = _InMemorySavedCasesRepo();
      final ImportYamlCasesUseCase uc = ImportYamlCasesUseCase(repo);
      const String one = '# Case: TC_R_1\nappId: a\n---\n- tapOn:\n    id: "x"\n';
      await uc.commit(uc.preview(one).entries);
      await uc.commit(uc.preview(one).entries);
      expect(repo.getAll(), hasLength(1));
      expect(repo.getAll().single.groupName, ImportYamlCasesUseCase.importGroup);
    });
  });
}
