import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('v0.13.0 ApiFingerprintModel & Negative Case Guard', () {
    test(
        'catches false-pass when run 2 buys fewer items despite HTTP 200',
        () {
      const RecordedApiEntryModel run1 = RecordedApiEntryModel(
        seq: 1,
        timestampIso: '2026-12-19T00:00:00Z',
        method: 'POST',
        path: '/api/client/page/bill/create',
        fullUrl: 'https://api.example.com/api/client/page/bill/create',
        statusCode: 200,
        requestBodyJson:
            '{"billId":101,"totalAmount":120000,"products":[{"id":1},{"id":2},{"id":3},{"id":4}]}',
      );
      const RecordedApiEntryModel run2 = RecordedApiEntryModel(
        seq: 2,
        timestampIso: '2026-12-19T00:01:00Z',
        method: 'POST',
        path: '/api/client/page/bill/create',
        fullUrl: 'https://api.example.com/api/client/page/bill/create',
        statusCode: 200,
        requestBodyJson:
            '{"billId":202,"totalAmount":90000,"products":[{"id":1},{"id":2},{"id":3}]}',
      );

      final ApiFingerprintModel baseFp =
          ApiFingerprintModel.tryFromApiEntry(run1)!;
      final ApiFingerprintModel liveFp =
          ApiFingerprintModel.tryFromApiEntry(run2)!;

      // Volatile IDs are ignored, business metrics are captured.
      expect(baseFp.keyMetrics.containsKey('req.billId'), isFalse);
      expect(baseFp.keyMetrics['req.products.length'], 4);
      expect(baseFp.keyMetrics['req.totalAmount'], 120000);

      final List<String> diffs = ApiFingerprintModel.compareList(
        baseline: <ApiFingerprintModel>[baseFp],
        actual: <ApiFingerprintModel>[liveFp],
      );
      expect(diffs.length, 2);
      expect(
        diffs.any((String d) => d.contains('req.products.length mong đợi 4, thực tế 3')),
        isTrue,
      );
      expect(
        diffs.any((String d) => d.contains('req.totalAmount mong đợi 120000, thực tế 90000')),
        isTrue,
      );
    });

    test(
        'negative test case passes on expected error and fails on unexpected 200 or 500',
        () {
      const RecordedApiEntryModel expectedErr = RecordedApiEntryModel(
        seq: 1,
        timestampIso: '2026-12-19T00:00:00Z',
        method: 'POST',
        path: '/api/client/page/bill/create',
        fullUrl: 'https://api.example.com/api/client/page/bill/create',
        statusCode: 400,
        isHttpError: true,
        errorSummary: 'Số lượng không hợp lệ',
      );
      final ApiFingerprintModel negBase =
          ApiFingerprintModel.tryFromApiEntry(expectedErr)!;
      expect(negBase.isError, isTrue);

      // Same 400 error -> PASSES!
      expect(
        ApiFingerprintModel.isExpectedNegativeError(
          entry: expectedErr,
          baseline: <ApiFingerprintModel>[negBase],
        ),
        isTrue,
      );
      expect(
        ApiFingerprintModel.compareList(
          baseline: <ApiFingerprintModel>[negBase],
          actual: <ApiFingerprintModel>[negBase],
        ),
        isEmpty,
      );

      // Suddenly returns 200 OK -> FAILS (validation broken)!
      const RecordedApiEntryModel unexpectedOk = RecordedApiEntryModel(
        seq: 2,
        timestampIso: '2026-12-19T00:01:00Z',
        method: 'POST',
        path: '/api/client/page/bill/create',
        fullUrl: 'https://api.example.com/api/client/page/bill/create',
        statusCode: 200,
      );
      final List<String> okDiff = ApiFingerprintModel.compareList(
        baseline: <ApiFingerprintModel>[negBase],
        actual: <ApiFingerprintModel>[
          ApiFingerprintModel.tryFromApiEntry(unexpectedOk)!,
        ],
      );
      expect(okDiff.single, contains('case âm tính mong đợi lỗi (400)'));

      // Suddenly crashes with 500 -> FAILS!
      const RecordedApiEntryModel serverCrash = RecordedApiEntryModel(
        seq: 3,
        timestampIso: '2026-12-19T00:02:00Z',
        method: 'POST',
        path: '/api/client/page/bill/create',
        fullUrl: 'https://api.example.com/api/client/page/bill/create',
        statusCode: 500,
        isHttpError: true,
      );
      expect(
        ApiFingerprintModel.isExpectedNegativeError(
          entry: serverCrash,
          baseline: <ApiFingerprintModel>[negBase],
        ),
        isFalse,
      );
      final List<String> crashDiff = ApiFingerprintModel.compareList(
        baseline: <ApiFingerprintModel>[negBase],
        actual: <ApiFingerprintModel>[
          ApiFingerprintModel.tryFromApiEntry(serverCrash)!,
        ],
      );
      expect(crashDiff.single, contains('mong đợi mã lỗi 400, thực tế 500'));
    });

    test('normalizes numeric and UUID path segments cleanly', () {
      expect(
        ApiFingerprintModel.normalizePath('/api/bills/12345?foo=bar'),
        '/api/bills/:id',
      );
      expect(
        ApiFingerprintModel.normalizePath(
          '/api/orders/550e8400-e29b-41d4-a716-446655440000/cancel',
        ),
        '/api/orders/:id/cancel',
      );
    });
  });
}
