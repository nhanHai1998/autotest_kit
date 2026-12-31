import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Environment tagging (82 / UAT)', () {
    test('normalizes environment strings and round-trips JSON + share code', () {
      expect(SavedTestCaseModel.normalizeEnvironment('dev'), '82');
      expect(SavedTestCaseModel.normalizeEnvironment('dev82'), '82');
      expect(SavedTestCaseModel.normalizeEnvironment('uat'), 'UAT');
      expect(SavedTestCaseModel.normalizeEnvironment('staging'), 'UAT');
      expect(SavedTestCaseModel.normalizeEnvironment('all'), '');

      const SavedTestCaseModel item = SavedTestCaseModel(
        id: 'env_1',
        caseCode: 'TC_UAT_01',
        title: 'Thanh toán UAT',
        expectedResult: 'OK',
        createdAtIso: '2026-04-15T10:00:00Z',
        environment: 'UAT',
        steps: <RecordedStepModel>[],
      );
      final SavedTestCaseModel fromJson =
          SavedTestCaseModel.fromJson(item.toJson());
      expect(fromJson.environment, 'UAT');

      final SavedTestCaseModel? fromCode =
          SavedTestCaseModel.tryImportShareCode(item.exportShareCode());
      expect(fromCode, isNotNull);
      expect(fromCode!.environment, 'UAT');

      // Auto-detect from real API URLs (takes priority over fallbackConfigEnv)
      expect(
        SavedTestCaseModel.detectEnvironment(
          apiEntries: const <RecordedApiEntryModel>[
            RecordedApiEntryModel(
              seq: 1,
              timestampIso: '',
              method: 'GET',
              path: '/api/order',
              fullUrl: 'https://192.168.1.82:8080/api/order',
              statusCode: 200,
            ),
          ],
          fallbackConfigEnv: 'uat',
        ),
        '82',
      );
      expect(
        SavedTestCaseModel.detectEnvironment(
          apiEntries: const <RecordedApiEntryModel>[
            RecordedApiEntryModel(
              seq: 2,
              timestampIso: '',
              method: 'GET',
              path: '/api/order',
              fullUrl: 'https://uat-api.easypos.vn/api/order',
              statusCode: 200,
            ),
          ],
          fallbackConfigEnv: 'dev',
        ),
        'UAT',
      );
    });

    testWidgets('showSendCasesToDevSheet picks UAT & target with zero overflow on 360px phone',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const SavedTestCaseModel item = SavedTestCaseModel(
        id: 'send_1',
        caseCode: 'TC_01',
        title: 'Tạo đơn hàng mới',
        expectedResult: 'Thành công',
        createdAtIso: '2026-04-15T10:00:00Z',
        steps: <RecordedStepModel>[],
      );

      SendCasesToDevSelection? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    picked = await showSendCasesToDevSheet(
                      context: context,
                      cases: const <SavedTestCaseModel>[item],
                      defaultEnvironment: '82',
                      discordChannels: const <ReportChannelModel>[
                        ReportChannelModel(
                          id: 'dc1',
                          name: 'QA EasyPOS',
                          kind: ReportChannelKind.discord,
                          url: 'https://discord.com/api/webhooks/1/abc',
                        ),
                      ],
                      gitConfigured: true,
                    );
                  },
                  child: const Text('Send'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Môi trường UAT'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('QA EasyPOS'));
      await tester.pumpAndSettle();

      expect(picked, isNotNull);
      expect(picked!.environment, 'UAT');
      expect(picked!.targetKind, SendToDevTargetKind.discord);
      expect(picked!.channel?.id, 'dc1');
    });
  });

  group('ReplayApiAssertEvaluator Request & Response field checks', () {
    test('verifies eq on request body/query and resEq on response body', () async {
      final AutoTestApiInspector inspector = AutoTestApiInspector(
        config: const AutoTestKitConfig(enabled: true),
      );
      inspector.recordCall(
        method: 'POST',
        path: '/api/order/create',
        fullUrl: 'https://uat.easypos.vn/api/order/create?branchId=9',
        statusCode: 200,
        durationMs: 120,
        queryParameters: const <String, Object?>{'branchId': 9},
        requestBody: const <String, Object?>{
          'paymentMethod': 2,
          'totalAmount': 50000,
        },
        responseBody: const <String, Object?>{
          'status': 1,
          'data': <String, Object?>{'billCode': 'HD001'},
        },
      );
      final ReplayApiAssertEvaluator eval =
          ReplayApiAssertEvaluator(apiInspector: inspector);

      // Passing check: request body + query + response body
      final String? passErr = await eval.verifyApiAssertStep(
        step: const RecordedStepModel(
          stepIndex: 1,
          timestampIso: '',
          actionType: RecordedActionType.assertPin,
          route: '/order',
          semanticsId: '/api/order/create',
          assertRule: AssertRuleType.apiPayload,
          expectedValue:
              'eq:paymentMethod=2;eq:branchId=9;resEq:status=1;resNotNull:data.billCode',
        ),
        timeout: const Duration(milliseconds: 500),
        caseApiSeqBefore: 0,
        expectedNegativeApiSeqs: <int>{},
        isCancelled: () => false,
      );
      expect(passErr, isNull);

      // Failing check: wrong request paymentMethod
      final String? failErr = await eval.verifyApiAssertStep(
        step: const RecordedStepModel(
          stepIndex: 2,
          timestampIso: '',
          actionType: RecordedActionType.assertPin,
          route: '/order',
          semanticsId: '/api/order/create',
          assertRule: AssertRuleType.apiPayload,
          expectedValue: 'eq:paymentMethod=1',
        ),
        timeout: const Duration(milliseconds: 500),
        caseApiSeqBefore: 0,
        expectedNegativeApiSeqs: <int>{},
        isCancelled: () => false,
      );
      expect(failErr, contains('paymentMethod'));
      expect(failErr, contains('mong đợi "1"'));
    });
  });

  testWidgets(
      'AssertRuleSheet suggests 1-tap smart comparison formula (ton_truoc - 3)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    AssertRuleSelection? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await AssertRuleSheet.show(
                    context,
                    hit: const SemanticsHitResult(
                      identifier: 'stock_value',
                      label: '7',
                      value: '7',
                      area: 2100,
                      bounds: RecordedBoundsModel(
                        left: 10,
                        top: 10,
                        right: 80,
                        bottom: 40,
                      ),
                    ),
                    route: '/product',
                    availableVariables: const <String, String>{
                      'ton_truoc': '10',
                    },
                  );
                },
                child: const Text('OpenAssert'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OpenAssert'));
    await tester.pumpAndSettle();

    // Open iOS "Kiểu kiểm tra" picker sheet and pick Công thức rule
    await tester.tap(find.text('Kiểu kiểm tra'));
    await tester.pumpAndSettle();
    final Finder formulaOption = find.text(AssertRuleType.formula.labelVi);
    await tester.ensureVisible(formulaOption);
    await tester.tap(formulaOption);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Smart 1-tap chip auto-computed `ton_truoc - 3`
    final Finder smartChip = find.textContaining('ton_truoc - 3');
    expect(smartChip, findsOneWidget);
    await tester.ensureVisible(smartChip);
    await tester.tap(smartChip);
    await tester.pumpAndSettle();

    // Confirm
    final Finder confirmBtn = find.textContaining('Ghim giá trị ĐÚNG');
    await tester.ensureVisible(confirmBtn.first);
    await tester.tap(confirmBtn.first);
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.rule, AssertRuleType.formula);
    expect(result!.expectedValue, 'ton_truoc - 3');
  });
}
