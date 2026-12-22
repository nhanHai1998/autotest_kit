import 'dart:convert';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:autotest_kit/src/data/datasources/maestro_yaml_case_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('autotest_kit v0.18 enhancements', () {
    test('redactor preserves isTopping/toppings/shipping while redacting pin/otp/password', () {
      final AutoTestApiInspector inspector = AutoTestApiInspector(
        config: const AutoTestKitConfig(enabled: true),
      );
      inspector.recordCall(
        method: 'POST',
        path: '/api/client/page/product/create1',
        fullUrl: 'https://api.easypos.vn/api/client/page/product/create1',
        statusCode: 200,
        durationMs: 120,
        requestBody: <String, Object?>{
          'name': 'Tra sua',
          'isTopping': false,
          'toppings': <Object?>[],
          'shippingFee': 15000,
          'pin': '1234',
          'pinCode': '5678',
          'user_otp': '999999',
          'password': 'secret',
        },
        responseBody: <String, Object?>{'status': true},
      );

      final Map<String, Object?> body =
          jsonDecode(inspector.entries.first.requestBodyJson)
              as Map<String, Object?>;
      expect(body['isTopping'], false);
      expect(body['toppings'], isEmpty);
      expect(body['shippingFee'], 15000);
      expect(body['pin'], '***REDACTED***');
      expect(body['pinCode'], '***REDACTED***');
      expect(body['user_otp'], '***REDACTED***');
      expect(body['password'], '***REDACTED***');
    });

    test('MaestroYamlCaseParser parses point, index, pane, when, assertApiResponse, assertApiPayload and ignores optional missingTestId', () {
      const String yaml = '''
# Title: Test full v18 YAML syntax
# Case: SP_V18
# Route: /~PRODUCT/PRODUCTMANAGEMENT
appId: vn.softdreams.easypos.dev
---
- tapOn:
    text: "Cho phép|Allow"
    optional: true
- scrollUntilVisible:
    element:
      id: "product_inp_price"
    direction: "DOWN"
    pane: "right"
    maxScrolls: 6
- tapOn:
    id: "product_btn_cart"
    when: phone
- tapOn:
    id: "product_inp_unit"
    point: "50%,75%"
- tapOn:
    id: "product_act_menu"
    index: -1
- clearAndInputText: "AutoSp001"
- assertApiPayload:
    endpoint: "/product/create"
    notNull: "name, comId"
    nonEmpty: "products"
- assertApiResponse:
    endpoint: "/product/create"
    statusCode: 200
''';

      final SavedTestCaseModel? parsed = MaestroYamlCaseParser.parse(
        yamlText: yaml,
        filePath: 'flows/product/product_crud/baseline/01_test.yaml',
      );
      expect(parsed, isNotNull);
      expect(parsed!.steps.length, 8);

      // Optional text-only tap, standalone YAML inputText, and API asserts
      // must NOT be flagged as missingTestId or counted in missingKeyStepCount
      expect(parsed.steps[0].optional, isTrue);
      expect(parsed.steps[0].missingTestId, isFalse);
      expect(parsed.steps[0].expectsWidgetKey, isFalse);
      expect(parsed.steps[5].actionType, RecordedActionType.input);
      expect(parsed.steps[5].expectsWidgetKey, isFalse);
      expect(parsed.missingKeyStepCount, 0);

      // scrollUntilVisible with pane: right
      expect(parsed.steps[1].actionType, RecordedActionType.swipe);
      expect(parsed.steps[1].swipePane, 'right');

      // tapOn with when: phone
      expect(parsed.steps[2].deviceFilter, 'phone');

      // tapOn with point: 50%,75%
      expect(parsed.steps[3].tapPointPercent, '50%,75%');

      // tapOn with index: -1
      expect(parsed.steps[4].matchIndex, -1);

      // assertApiPayload
      expect(parsed.steps[6].assertRule, AssertRuleType.apiPayload);
      expect(parsed.steps[6].semanticsId, '/product/create');
      expect(parsed.steps[6].expectedValue, contains('notNull:name, comId'));
      expect(parsed.steps[6].expectedValue, contains('nonEmpty:products'));

      // assertApiResponse
      expect(parsed.steps[7].assertRule, AssertRuleType.apiResponse);
      expect(parsed.steps[7].semanticsId, '/product/create');
      expect(parsed.steps[7].expectedValue, '200');
    });

    test('DraftYamlBuilder strips Vietnamese thousand separators and uses 4-level path', () {
      final String yaml = DraftYamlBuilder.build(
        appId: 'vn.softdreams.easypos.dev',
        steps: const <RecordedStepModel>[
          RecordedStepModel(
            stepIndex: 1,
            timestampIso: '2026-12-21T10:00:00Z',
            actionType: RecordedActionType.input,
            route: '/product',
            textValue: '10.000',
          ),
          RecordedStepModel(
            stepIndex: 2,
            timestampIso: '2026-12-21T10:00:01Z',
            actionType: RecordedActionType.input,
            route: '/product',
            textValue: '1.5',
          ),
        ],
      );
      expect(yaml, contains('- inputText: "10000"'));
      expect(yaml, contains('- inputText: "1.5"'));

      const RecordedSessionModel session = RecordedSessionModel(
        caseCode: 'SP_001',
        suiteName: 'product/product_crud',
        sessionName: 'Tao SP',
        appId: 'vn.softdreams.easypos.dev',
        appName: 'Easy POS',
        appVersion: '5.12.3',
        environment: 'prod',
        startedAtIso: '2026-12-21T10:00:00Z',
        endedAtIso: '2026-12-21T10:01:00Z',
      );
      expect(
        session.recommendedYamlPath,
        'flows/product/product_crud/baseline/SP_001_tao_sp.yaml',
      );
    });

    test('FormulaEvaluator supports POS helper functions & nested keyword calls', () {
      expect(
        FormulaEvaluator.evaluate(
          expression: 'calc_item_detail_total(unit_price, qty=1, vat_rate=8)',
          variables: const <String, String>{'unit_price': '500'},
        ),
        540.0,
      );
      expect(
        FormulaEvaluator.evaluate(
          expression:
              'calc_item_detail_total(unit_price, qty=1, discount_pct=10, vat_rate=0)',
          variables: const <String, String>{'unit_price': '10.000'},
        ),
        9000.0,
      );
      expect(
        FormulaEvaluator.evaluate(
          expression:
              'order_subtotal - calc_discount(order_subtotal, discount_pct=10)',
          variables: const <String, String>{'order_subtotal': '100.000đ'},
        ),
        90000.0,
      );
      expect(
        FormulaEvaluator.evaluate(
          expression: 'calc_vat_total(order_pretax, vat_rate=8) - order_pretax',
          variables: const <String, String>{'order_pretax': '10.000'},
        ),
        800.0,
      );
      expect(
        FormulaEvaluator.evaluate(
          expression: 'calc_debt(order_final, paid_amt)',
          variables: const <String, String>{
            'order_final': '50.000',
            'paid_amt': '20.000',
          },
        ),
        30000.0,
      );
      expect(
        FormulaEvaluator.evaluate(
          expression: 'max(a, b) + min(a, b)',
          variables: const <String, String>{'a': '15.000', 'b': '5.000'},
        ),
        20000.0,
      );
      expect(
        FormulaEvaluator.evaluate(
          expression:
              'calc_gold_order_total(pretax, tax_reduction_rate=3, tax_reduction_pct=20)',
          variables: const <String, String>{'pretax': '1.000.000'},
        ),
        994000.0,
      );
    });

    test('ReplayTargetResolver.extractWithPattern extracts currency from multi-number cards', () {
      const String cardSpaceJoined =
          'AutoSp012Imei_1221201245 Có sẵn: 0 Chai 200.000 ₫';
      final String price = ReplayTargetResolver.extractWithPattern(
        raw: cardSpaceJoined,
        pattern: r'(?s).*\n([0-9][0-9,.]*)\s*₫.*',
      );
      expect(price, '200.000');
      expect(FormulaEvaluator.extractNumber(price), 200000.0);
      // Also handle actual newline char (0x0A) parsed from YAML double-quoted strings.
      final String priceActualNl = ReplayTargetResolver.extractWithPattern(
        raw: cardSpaceJoined,
        pattern: '(?s).*\n([0-9][0-9,.]*)\\s*₫.*',
      );
      expect(priceActualNl, '200.000');

      const String inventoryCard = 'Giá trị kho\n125.500.000 đ\nSố lượng\n340';
      expect(
        ReplayTargetResolver.extractWithPattern(
          raw: inventoryCard,
          pattern: r'(?s).*Giá trị kho\n([0-9.,]+).*',
        ),
        '125.500.000',
      );
      expect(
        ReplayTargetResolver.extractWithPattern(
          raw: inventoryCard,
          pattern: r'(?s).*Số lượng\n([0-9.,]+).*',
        ),
        '340',
      );
    });

    test('InAppReplayEngine.resolveJsonPath supports bracket and dot array indexing', () {
      final Map<String, Object?> payload = <String, Object?>{
        'vouchers': <Object?>[
          <String, Object?>{'id': 42, 'voucherValue': 10000},
        ],
        'products': <Object?>[
          <String, Object?>{'discountAmount': 2500, 'quantity': 2},
        ],
      };
      expect(InAppReplayEngine.resolveJsonPath(payload, 'vouchers[0].id'), 42);
      expect(
        InAppReplayEngine.resolveJsonPath(payload, 'vouchers[0].voucherValue'),
        10000,
      );
      expect(
        InAppReplayEngine.resolveJsonPath(payload, 'products[0].discountAmount'),
        2500,
      );
      expect(InAppReplayEngine.resolveJsonPath(payload, 'vouchers.0.id'), 42);
      expect(
        InAppReplayEngine.resolveJsonPath(payload, 'vouchers[1].id'),
        isNull,
      );
    });
  });
}
