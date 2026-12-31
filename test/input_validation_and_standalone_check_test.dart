import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/autotest_kit.dart';

void main() {
  group('AssertRuleEvaluator (Kiểu 2A - Validate chỉ số & ô nhập)', () {
    test('numeric comparisons handle currency & thousand separators', () {
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.greaterThan,
          actualText: '125.000đ',
          expectedValue: '100000',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.greaterThan,
          actualText: '0đ',
          expectedValue: '0',
        ).passed,
        isFalse,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.greaterOrEqual,
          actualText: '1',
          expectedValue: '1',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.lessThan,
          actualText: '50%',
          expectedValue: '100',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.lessOrEqual,
          actualText: '101%',
          expectedValue: '100',
        ).passed,
        isFalse,
      );
    });

    test('between rule validates inclusive numeric ranges', () {
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.between,
          actualText: '50%',
          expectedValue: '0..100',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.between,
          actualText: '120%',
          expectedValue: '0..100',
        ).passed,
        isFalse,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.between,
          actualText: '25',
          expectedValue: '10, 30',
        ).passed,
        isTrue,
      );
    });

    test('notEmpty, isEmpty, notEquals, and lengthBetween work accurately', () {
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.notEmpty,
          actualText: '   ',
          expectedValue: '',
        ).passed,
        isFalse,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.isEmpty,
          actualText: '',
          expectedValue: '',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.notEquals,
          actualText: '500',
          expectedValue: '0',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.lengthBetween,
          actualText: '0987654321',
          expectedValue: '10',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.lengthBetween,
          actualText: 'ab',
          expectedValue: '3..50',
        ).passed,
        isFalse,
      );
    });

    test('matchesRegex supports presets and custom regex', () {
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.matchesRegex,
          actualText: '0987654321',
          expectedValue: 'phone',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.matchesRegex,
          actualText: '12345',
          expectedValue: 'phone',
        ).passed,
        isFalse,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.matchesRegex,
          actualText: 'qa@easypos.vn',
          expectedValue: 'email',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.matchesRegex,
          actualText: 'HD-2026-001',
          expectedValue: r'^HD-\d{4}-\d{3}$',
        ).passed,
        isTrue,
      );
    });
  });

  group('InputBoundaryValidator (Kiểu 2B - Test biên ô nhập)', () {
    test('evaluateProbe grades blocked, error-shown, silent-accept, and formatted valid values', () {
      const InputBoundaryProbe invalidProbe = InputBoundaryProbe(
        value: 'abc',
        label: 'Nhập chữ',
        expectRejected: true,
      );
      expect(
        InputBoundaryValidator.evaluateProbe(
          probe: invalidProbe,
          actualValue: '',
          detectedErrorText: '',
        ).passed,
        isTrue,
      );
      expect(
        InputBoundaryValidator.evaluateProbe(
          probe: invalidProbe,
          actualValue: 'abc',
          detectedErrorText: 'Chỉ được nhập số',
        ).passed,
        isTrue,
      );
      expect(
        InputBoundaryValidator.evaluateProbe(
          probe: invalidProbe,
          actualValue: 'abc',
          detectedErrorText: '',
        ).passed,
        isFalse,
      );

      // Valid money value formatted with thousand separator should still pass.
      const InputBoundaryProbe validMoney = InputBoundaryProbe(
        value: '100000',
        label: 'Tiền hợp lệ',
        expectRejected: false,
      );
      expect(
        InputBoundaryValidator.evaluateProbe(
          probe: validMoney,
          actualValue: '100.000',
          detectedErrorText: '',
        ).passed,
        isTrue,
      );
    });

    test('parseCustomProbes splits comma-separated inputs', () {
      final List<InputBoundaryProbe> probes =
          InputBoundaryValidator.parseCustomProbes(' -5 , 0, 9999 ');
      expect(probes.length, 3);
      expect(probes.map((InputBoundaryProbe p) => p.value), <String>[
        '-5',
        '0',
        '9999',
      ]);
      expect(probes.every((InputBoundaryProbe p) => p.expectRejected), isTrue);
    });

    testWidgets('runs live boundary probes against a TextFormField and restores original text', (
      WidgetTester tester,
    ) async {
      final TextEditingController ctrl = TextEditingController(text: '25');
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Semantics(
                identifier: 'inp_qty_test',
                child: SizedBox(
                  width: 240,
                  child: TextFormField(
                    controller: ctrl,
                    autovalidateMode: AutovalidateMode.always,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    validator: (String? v) {
                      if (v == null || v.isEmpty) {
                        return 'Không được để trống';
                      }
                      final int? n = int.tryParse(v);
                      if (n == null || n <= 0) {
                        return 'Số lượng phải lớn hơn 0';
                      }
                      return null;
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await tester.pump();

        final List<VisualKeyItem> items =
            SemanticsHitTester.captureVisualKeyItems(includeChildTexts: true);
        final VisualKeyItem target = items.firstWhere(
          (VisualKeyItem it) => it.identifier == 'inp_qty_test',
        );

        final InputBoundaryReport report =
            await tester.runAsync<InputBoundaryReport>(
          () => InputBoundaryValidator.run(
            targetItem: target,
            profile: InputValidationProfile.number,
            settleDelay: const Duration(milliseconds: 20),
          ),
        ) as InputBoundaryReport;

        expect(report.setupError, isEmpty);
        expect(
          report.results.length,
          InputValidationProfile.number.probes.length,
        );
        // 'abc' and '-1' are blocked by digitsOnly formatter; '1' is accepted.
        final InputBoundaryProbeResult abcRes = report.results.firstWhere(
          (InputBoundaryProbeResult r) => r.probe.value == 'abc',
        );
        expect(abcRes.passed, isTrue);
        expect(abcRes.inputBlocked, isTrue);

        final InputBoundaryProbeResult validRes = report.results.firstWhere(
          (InputBoundaryProbeResult r) => r.probe.value == '1',
        );
        expect(validRes.passed, isTrue);

        // Original value is restored cleanly!
        expect(ctrl.text, '25');
      } finally {
        handle.dispose();
      }
    });
  });

  group('Standalone Kiểm tra button outside recording (Mục 1)', () {
    testWidgets('Kiểm tra is visible when NOT recording and opens standalone validation sheet', (
      WidgetTester tester,
    ) async {
      await AutoTestKit.init(
        const AutoTestKitConfig(
          enabled: true,
          appId: 'vn.test.app',
        ),
      );
      if (AutoTestKit.recorder.isRecording.value) {
        AutoTestKit.recorder.stopRecording();
      }

      final TextEditingController ctrl = TextEditingController(text: '50');
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: AutoTestKit.wrap(
            child: Scaffold(
              body: Center(
                child: Semantics(
                  identifier: 'inp_discount',
                  child: SizedBox(
                    width: 240,
                    child: TextField(controller: ctrl),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Expand docked floating handle without starting recording.
      await tester.tap(find.byType(DockedEdgeHandle));
      await tester.pumpAndSettle();

      expect(AutoTestKit.recorder.isRecording.value, isFalse);
      expect(find.text('Thêm'), findsOneWidget);

      // Open More tools sheet -> standalone Check map.
      await tester.tap(find.text('Thêm'));
      await tester.pumpAndSettle();
      expect(find.text('Kiểm tra nhanh màn hình'), findsOneWidget);
      await tester.tap(find.text('Kiểm tra nhanh màn hình'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text('Kiểm tra & Validate nhanh'), findsOneWidget);

      // Close Check map cleanly.
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(find.byType(AssertPinMapOverlay), findsNothing);
    });
  });

  group('StepConditionEvaluator (Điều kiện xuyên màn & từ API)', () {
    test('evaluates UI toggle variables with ON/OFF/true/false synonyms', () {
      final Map<String, String> vars = <String, String>{
        'cfg_vat': 'ON',
        'quyen_sua_gia': 'OFF',
        'ton_dau': '15',
      };
      expect(
        StepConditionEvaluator.evaluate(
          condition: 'cfg_vat == ON',
          variables: vars,
        ).matched,
        isTrue,
      );
      expect(
        StepConditionEvaluator.evaluate(
          condition: 'cfg_vat == true',
          variables: vars,
        ).matched,
        isTrue,
      );
      expect(
        StepConditionEvaluator.evaluate(
          condition: 'quyen_sua_gia == ON',
          variables: vars,
        ).matched,
        isFalse,
      );
      expect(
        StepConditionEvaluator.evaluate(
          condition: 'cfg_vat == ON && ton_dau > 0',
          variables: vars,
        ).matched,
        isTrue,
      );
    });

    test('evaluates live API JSON responses (newest-first after logout/login) & list contains', () {
      // Newest-first order (index 0 = response after re-login as cashier).
      final List<RecordedApiEntryModel> apis = <RecordedApiEntryModel>[
        const RecordedApiEntryModel(
          seq: 12,
          timestampIso: '2026-12-26T14:55:00Z',
          method: 'GET',
          path: '/api/client/page/role/permissions',
          fullUrl: 'https://pos.example/api/client/page/role/permissions',
          statusCode: 200,
          responseBodyJson:
              '{"status":true,"data":{"role":"CASHIER","codes":["ORDER_CREATE","ORDER_PRINT"]}}',
        ),
        const RecordedApiEntryModel(
          seq: 10,
          timestampIso: '2026-12-26T14:54:00Z',
          method: 'GET',
          path: '/api/client/page/config/get-all',
          fullUrl: 'https://pos.example/api/client/page/config/get-all',
          statusCode: 200,
          responseBodyJson:
              '{"data":{"vatEnabled":true,"allowNegativeStock":false,"vatRate":8}}',
        ),
        const RecordedApiEntryModel(
          seq: 2,
          timestampIso: '2026-12-26T14:50:00Z',
          method: 'GET',
          path: '/api/client/page/role/permissions',
          fullUrl: 'https://pos.example/api/client/page/role/permissions',
          statusCode: 200,
          responseBodyJson:
              '{"status":true,"data":{"role":"ADMIN","codes":["ORDER_CREATE","ORDER_EDIT_PRICE"]}}',
        ),
      ];

      expect(
        StepConditionEvaluator.evaluate(
          condition: 'api(/config/get-all).data.vatEnabled == true',
          apiEntries: apis,
        ).matched,
        isTrue,
      );
      expect(
        StepConditionEvaluator.evaluate(
          condition: 'api(/config/get-all).data.vatRate >= 8',
          apiEntries: apis,
        ).matched,
        isTrue,
      );
      // Picks newest response (CASHIER), which does NOT have ORDER_EDIT_PRICE.
      expect(
        StepConditionEvaluator.evaluate(
          condition: 'api(/role/permissions).data.codes contains ORDER_EDIT_PRICE',
          apiEntries: apis,
        ).matched,
        isFalse,
      );
      expect(
        StepConditionEvaluator.evaluate(
          condition: 'api(/role/permissions).data.codes contains ORDER_CREATE',
          apiEntries: apis,
        ).matched,
        isTrue,
      );
      expect(
        StepConditionEvaluator.evaluate(
          condition:
              'api(/config/get-all).data.vatEnabled == ON && api(/role/permissions).data.role == CASHIER',
          apiEntries: apis,
        ).matched,
        isTrue,
      );

      // Field extractor produces quick-pick suggestions for QA UI.
      final List<({String path, String value, bool isList})> fields =
          StepConditionEvaluator.extractApiFields(apis.first);
      expect(fields.any((f) => f.path == 'data.role' && f.value == 'CASHIER'), isTrue);
      expect(fields.any((f) => f.path == 'data.codes' && f.isList), isTrue);
    });

    test('whenCondition survives SavedTestCaseModel JSON & share-code round-trip', () {
      const RecordedStepModel step = RecordedStepModel(
        stepIndex: 1,
        timestampIso: '2026-12-26T14:55:00Z',
        actionType: RecordedActionType.assertPin,
        route: '/order',
        semanticsId: 'order_btn_edit_price',
        assertRule: AssertRuleType.notVisible,
        whenCondition: 'api(/role/permissions).data.codes !contains ORDER_EDIT_PRICE',
      );
      final SavedTestCaseModel tc = SavedTestCaseModel(
        id: 'tc_cond_1',
        caseCode: 'TC_COND_01',
        title: 'Test phân quyền sửa giá',
        expectedResult: 'Ẩn nút sửa giá',
        createdAtIso: '2026-12-26T14:55:00Z',
        route: '/order',
        steps: <RecordedStepModel>[step],
      );
      final String code = tc.exportShareCode();
      final List<SavedTestCaseModel> imported =
          SavedTestCaseModel.tryImportMany(code);
      expect(imported, hasLength(1));
      expect(
        imported.first.steps.first.whenCondition,
        'api(/role/permissions).data.codes !contains ORDER_EDIT_PRICE',
      );
    });

    test('supports compound AND/OR/parentheses conditions', () {
      final Map<String, String> vars = <String, String>{
        'cfg_vat': 'OFF',
        'cfg_combo': 'ON',
        'role': 'ADMIN',
      };
      expect(
        StepConditionEvaluator.evaluate(
          condition: '(cfg_vat == ON && cfg_combo == ON) || role == ADMIN',
          variables: vars,
        ).matched,
        isTrue,
      );
      expect(
        StepConditionEvaluator.evaluate(
          condition: '(cfg_vat == ON && cfg_combo == ON) || role == CASHIER',
          variables: vars,
        ).matched,
        isFalse,
      );
    });

    test('Combo & BOM recipe formulas + cross-screen product/unit/warehouse comparison', () {
      // Combo: 2 combos x (2 SP A + 3 SP B) -> Export slip deducts 4 SP A, 6 SP B.
      final Map<String, String> comboVars = <String, String>{
        'sl_combo': '2',
        'tp_a': '2',
        'tp_b': '3',
        'ten_sp': 'Cà phê sữa',
        'don_vi': 'Ly',
        'ten_kho': 'Kho chính',
      };
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.formula,
          actualText: 'SL: 4',
          expectedValue: 'sl_combo * tp_a',
          variables: comboVars,
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.formula,
          actualText: 'SL: 6',
          expectedValue: 'sl_combo * tp_b',
          variables: comboVars,
        ).passed,
        isTrue,
      );

      // BOM (Định mức NVL): initial stock 50, sell 3 parent items, recipe uses
      // 2.5 units of material from API -> remaining stock must be 42.5.
      final List<RecordedApiEntryModel> bomApis = <RecordedApiEntryModel>[
        const RecordedApiEntryModel(
          seq: 20,
          timestampIso: '2026-12-26T15:00:00Z',
          method: 'GET',
          path: '/api/client/page/product/detail',
          fullUrl: 'https://pos.example/api/client/page/product/detail',
          statusCode: 200,
          responseBodyJson:
              '{"data":{"materials":[{"name":"Sữa đặc","quantity":2.5}]}}',
        ),
      ];
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.formula,
          actualText: '42.5',
          expectedValue: 'ton_dau - sl_ban * api(/product/detail).data.materials[0].quantity',
          variables: const <String, String>{'ton_dau': '50', 'sl_ban': '3'},
          apiEntries: bomApis,
        ).passed,
        isTrue,
      );

      // Case 3: Cross-screen comparison of product name, unit, and warehouse.
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.equals,
          actualText: 'Cà phê sữa',
          expectedValue: r'${ten_sp}',
          variables: comboVars,
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.equals,
          actualText: 'Ly',
          expectedValue: r'${don_vi}',
          variables: comboVars,
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.equals,
          actualText: 'Kho chính',
          expectedValue: r'${ten_kho}',
          variables: comboVars,
        ).passed,
        isTrue,
      );
    });

    test('AutoTestToastHistory captures transient toasts and evaluates AssertRuleType.toast', () async {
      await AutoTestKit.init(
        const AutoTestKitConfig(enabled: true, appId: 'vn.test.app'),
      );
      AutoTestKit.toastHistory.clear();
      final int seqBefore = AutoTestKit.toastHistory.latestSeq;

      AutoTestKit.recordToast(
        message: 'Số lượng vượt quá tồn kho hiện tại',
        type: 'error',
      );
      AutoTestKit.recordToast(
        message: 'Lưu nháp thành công',
        type: 'success',
      );

      final List<RecordedToastEntryModel> recent =
          AutoTestKit.toastHistory.entriesAfter(seqBefore);
      expect(recent.length, 2);
      expect(recent.first.message, 'Lưu nháp thành công');
      expect(recent.first.type, 'success');
      expect(recent.last.isErrorOrWarning, isTrue);

      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.toast,
          actualText: recent.last.message,
          expectedValue: 'vượt quá tồn kho',
        ).passed,
        isTrue,
      );
      expect(
        AssertRuleEvaluator.evaluate(
          rule: AssertRuleType.toast,
          actualText: recent.first.message,
          expectedValue: 'vượt quá tồn kho',
        ).passed,
        isFalse,
      );
    });

    test('Filter validation: apiReq(...) params and data[*] every-element array check', () {
      final List<RecordedApiEntryModel> filterApis = <RecordedApiEntryModel>[
        const RecordedApiEntryModel(
          seq: 30,
          timestampIso: '2026-12-26T16:15:00Z',
          method: 'GET',
          path: '/api/client/page/order/get-all-with-paging',
          fullUrl: 'https://pos.example/api/client/page/order/get-all-with-paging?status=1&warehouseId=5',
          queryParamsJson: '{"status":"1","warehouseId":"5"}',
          statusCode: 200,
          responseBodyJson:
              '{"count":3,"data":[{"id":1,"status":1,"total":50000},{"id":2,"status":1,"total":75000},{"id":3,"status":2,"total":20000}]}',
        ),
      ];

      // 1. Verify outgoing filter request params via apiReq(...).
      expect(
        StepConditionEvaluator.evaluate(
          condition:
              'apiReq(/order/get-all-with-paging).status == 1 && apiReq(/order/get-all-with-paging).warehouseId == 5',
          apiEntries: filterApis,
        ).matched,
        isTrue,
      );

      // 2. Verify EVERY item in data[*] — item #3 has status=2, so data[*].status == 1 MUST fail!
      final ConditionEvaluationResult statusCheck =
          StepConditionEvaluator.evaluate(
        condition: 'api(/order/get-all-with-paging).data[*].status == 1',
        apiEntries: filterApis,
      );
      expect(statusCheck.matched, isFalse);
      expect(statusCheck.summary, contains('#3/3'));

      // 3. Every item has total > 0 -> passes all 3/3!
      final ConditionEvaluationResult totalCheck =
          StepConditionEvaluator.evaluate(
        condition: 'api(/order/get-all-with-paging).data[*].total > 0',
        apiEntries: filterApis,
      );
      expect(totalCheck.matched, isTrue);
      expect(totalCheck.summary, contains('3/3'));
    });

    test(
      'ConditionExpressionBuilder parses, serializes, formats Vietnamese, and extracts request fields',
      () {
        final ({
          List<ConditionClauseDraft> clauses,
          bool useOr,
          bool isComplex,
        }) parsed = ConditionExpressionBuilder.parse(
          'cfg_vat == ON && api(/order/get-all).data[*].status == 1',
        );
        expect(parsed.isComplex, isFalse);
        expect(parsed.useOr, isFalse);
        expect(parsed.clauses.length, 2);
        expect(parsed.clauses[0].isBooleanLike, isTrue);
        expect(parsed.clauses[0].toVietnamesePhrase(), contains('đang BẬT'));
        expect(
          parsed.clauses[1].toVietnamesePhrase(),
          contains('Mọi mục'),
        );

        final String rebuilt = ConditionExpressionBuilder.serialize(
          clauses: parsed.clauses,
          useOr: parsed.useOr,
        );
        expect(
          rebuilt,
          'cfg_vat == ON && api(/order/get-all).data[*].status == 1',
        );

        final String sentence = ConditionExpressionBuilder.toVietnameseSentence(
          clauses: parsed.clauses,
          useOr: false,
        );
        expect(sentence, contains('Nếu'));
        expect(sentence, contains('VÀ'));
        expect(sentence, contains('THÌ'));

        final RecordedApiEntryModel api = RecordedApiEntryModel(
          seq: 1,
          timestampIso: '2026-04-15T10:00:00Z',
          method: 'GET',
          path: '/api/order/get-all',
          fullUrl: 'https://api.easypos.vn/api/order/get-all?status=1',
          queryParamsJson: '{"status":1,"warehouseId":5}',
          statusCode: 200,
        );
        final List<({String path, String value})> reqFields =
            ConditionExpressionBuilder.extractRequestFields(api);
        expect(reqFields.map((({String path, String value}) f) => f.path),
            containsAll(<String>['status', 'warehouseId']));
      },
    );

    test(
      'AutoTestKit.appConfigProvider resolves live store configs & missing permissions as OFF',
      () {
        AutoTestKit.appConfigProvider = () => const <AppConfigConditionItem>[
              AppConfigConditionItem(
                key: 'cfg.overStock',
                label: 'Cho phép bán âm tồn kho',
                value: 'ON',
                category: 'Cấu hình',
              ),
              AppConfigConditionItem(
                key: 'perm.ORDER_EDIT_PRICE',
                label: 'Quyền sửa giá',
                value: 'ON',
                category: 'Phân quyền',
              ),
            ];
        try {
          final Map<String, String> liveVars =
              AutoTestKit.resolveAppConfigVariables();
          expect(
            StepConditionEvaluator.evaluate(
              condition:
                  'cfg.overStock == ON && perm.ORDER_EDIT_PRICE == ON && perm.ORDER_DELETE == OFF',
              variables: liveVars,
            ).matched,
            isTrue,
          );
          expect(
            StepConditionEvaluator.evaluate(
              condition: 'perm.ORDER_DELETE == ON',
              variables: liveVars,
            ).matched,
            isFalse,
          );
        } finally {
          AutoTestKit.appConfigProvider = null;
        }
      },
    );
  });
}
