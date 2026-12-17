import 'dart:convert';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../adapters/pos_sample/pos_bill_payload_validator.dart';

void main() {
  group('AutoTestApiInspector & PosBillPayloadValidator', () {
    test(
      'redacts sensitive headers/fields, detects duplicate and payload errors on HTTP 200',
      () {
        final AutoTestApiInspector inspector = AutoTestApiInspector(
          config: const AutoTestKitConfig(
            enabled: true,
            duplicateApiWindowMs: 1000,
            payloadValidators: <AutoTestPayloadValidator>[
              PosBillPayloadValidator(),
            ],
          ),
        );

        final RecordedApiEntryModel first = inspector.recordCall(
          method: 'POST',
          path: '/api/client/page/bill/create',
          fullUrl: 'https://api.example.com/api/client/page/bill/create',
          statusCode: 200,
          durationMs: 120,
          requestHeaders: const <String, Object?>{
            'Authorization': 'Bearer secret-jwt-token',
            'Content-Type': 'application/json',
          },
          requestBody: const <String, Object?>{
            'password': 'my-secret-password',
            'amount': 100000,
            'discountAmount': 10000,
            'totalPreTax': 100000,
            'vatAmount': 0,
            'discountVatAmount': 0,
            'totalAmount': 100000,
            'products': <Object?>[
              <String, Object?>{
                'id': 55,
                'productId': 55,
                'productName': 'Tra sua',
                'productCode': 'TS01',
                'position': 1,
                'toppings': <Object?>[
                  <String, Object?>{
                    'productName': 'Tran chau',
                    'childType': 1,
                    'isTopping': true,
                    'productProductUnitId': 12,
                    'warehouseId': null,
                    'position': 2,
                  },
                ],
              },
            ],
          },
          responseBody: const <String, Object?>{'status': true},
        );

        expect(first.hasApiError, isFalse);
        expect(first.hasPayloadViolation, isTrue);
        expect(first.payloadViolations.length, greaterThanOrEqualTo(3));
        expect(first.requestHeadersJson, isNot(contains('secret-jwt-token')));
        expect(first.requestBodyJson, isNot(contains('my-secret-password')));
        expect(first.curlCommand, contains('***REDACTED***'));
        expect(inspector.payloadViolationCount.value, greaterThanOrEqualTo(3));

        final RecordedApiEntryModel second = inspector.recordCall(
          method: 'POST',
          path: '/api/client/page/bill/create',
          fullUrl: 'https://api.example.com/api/client/page/bill/create',
          statusCode: 200,
          durationMs: 90,
        );
        expect(second.isDuplicate, isTrue);
      },
    );

    test('flags business error when status == false even on HTTP 200', () {
      final AutoTestApiInspector inspector = AutoTestApiInspector();
      final RecordedApiEntryModel entry = inspector.recordCall(
        method: 'POST',
        path: '/api/orders',
        fullUrl: 'https://api.example.com/api/orders',
        statusCode: 200,
        durationMs: 50,
        responseBody: const <String, Object?>{
          'status': false,
          'message': 'Out of stock',
        },
      );
      expect(entry.isBusinessError, isTrue);
      expect(entry.hasApiError, isTrue);
      expect(entry.errorSummary, contains('Out of stock'));
      expect(inspector.apiErrorCount.value, 1);
    });

    test(
      'keeps giant 100-item JSON response strictly valid JSON (never falls back to unreadable raw)',
      () {
        final AutoTestApiInspector inspector = AutoTestApiInspector();
        final List<Map<String, Object?>> hugeList = List<Map<String, Object?>>.generate(
          120,
          (int i) => <String, Object?>{
            'id': 1000 + i,
            'name': 'Sản phẩm số $i với mô tả khá dài để đẩy kích thước JSON lên trên 30KB',
            'price': 15000 + i * 100,
            'unit': 'chai',
          },
        );
        final RecordedApiEntryModel entry = inspector.recordCall(
          method: 'POST',
          path: '/api/products/search',
          fullUrl: 'https://api.example.com/api/products/search',
          statusCode: 200,
          durationMs: 180,
          requestBody: '{"keyword":"cafe","password":"secret"}',
          responseBody: <String, Object?>{
            'status': true,
            'count': 120,
            'data': <String, Object?>{'content': hugeList},
          },
        );

        // Both request and huge response MUST remain valid parseable JSON!
        final Object? decodedReq = jsonDecode(entry.requestBodyJson);
        expect(decodedReq, isA<Map<Object?, Object?>>());
        expect(entry.requestBodyJson, isNot(contains('secret')));

        final Object? decodedRes = jsonDecode(entry.responseBodyJson);
        expect(decodedRes, isA<Map<Object?, Object?>>());
        expect(entry.responseBodyJson, contains('Sản phẩm số 0'));
      },
    );
  });
}
