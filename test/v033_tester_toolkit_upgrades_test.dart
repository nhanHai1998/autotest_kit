import 'dart:convert';
import 'dart:typed_data';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _OkHttpAdapter implements HttpClientAdapter {
  int hits = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    hits++;
    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{'ok': true, 'hits': hits}),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

RecordedApiEntryModel _sampleApi({
  required int seq,
  required String path,
  required Map<String, Object?> req,
  required Map<String, Object?> res,
  Map<String, Object?> query = const <String, Object?>{},
}) {
  return RecordedApiEntryModel(
    seq: seq,
    timestampIso: DateTime.now().toIso8601String(),
    method: 'POST',
    path: path,
    fullUrl: 'https://api.example.com$path',
    queryParamsJson: jsonEncode(query),
    requestHeadersJson: '{}',
    requestBodyJson: jsonEncode(req),
    responseBodyJson: jsonEncode(res),
    statusCode: 200,
    durationMs: 120,
    isHttpError: false,
    isBusinessError: false,
    isDuplicate: false,
    isSlow: false,
    errorSummary: '',
    curlCommand: 'curl https://api.example.com$path',
  );
}

void main() {
  group('NetworkChaosController & AutoTestDioInterceptor', () {
    test('simulates offline mode and one-shot API fault injection', () async {
      final AutoTestApiInspector inspector = AutoTestApiInspector(
        config: const AutoTestKitConfig(enabled: true),
      );
      final NetworkChaosController chaos = NetworkChaosController();
      final Dio dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
      final _OkHttpAdapter adapter = _OkHttpAdapter();
      dio.httpClientAdapter = adapter;
      dio.interceptors.add(AutoTestDioInterceptor(inspector, chaos: chaos));

      // 1. Offline mode blocks request without hitting adapter.
      chaos.setOfflineMode(true);
      await expectLater(
        () => dio.get<Object?>('/bill/list'),
        throwsA(isA<DioException>()),
      );
      expect(adapter.hits, 0);
      expect(inspector.entries.first.errorSummary, contains('[CHAOS]'));

      // 2. Disable offline, add one-shot 500 rule on /bill/create.
      chaos.setOfflineMode(false);
      chaos.addFaultRule(
        pathPattern: '/bill/create',
        method: 'POST',
        faultType: ApiFaultType.http500,
        remainingHits: 1,
      );
      expect(chaos.faultRules.length, 1);

      await expectLater(
        () => dio.post<Object?>('/bill/create', data: <String, Object?>{'a': 1}),
        throwsA(
          isA<DioException>().having(
            (DioException e) => e.response?.statusCode,
            'statusCode',
            500,
          ),
        ),
      );
      // One-shot rule auto-removed after firing once.
      expect(chaos.faultRules, isEmpty);
      expect(adapter.hits, 0);

      // 3. Second call goes through normally.
      final Response<Object?> okRes = await dio.post<Object?>('/bill/create');
      expect(okRes.statusCode, 200);
      expect(adapter.hits, 1);
    });
  });

  group('ApiDiffEngine', () {
    test('detects added, removed, and changed nested fields and list items', () {
      final RecordedApiEntryModel before = _sampleApi(
        seq: 1,
        path: '/bill/create',
        req: <String, Object?>{
          'status': 0,
          'totalAmount': 100000,
          'tempFlag': true,
          'products': <Object?>[
            <String, Object?>{'id': 10, 'unitPrice': 50000},
          ],
        },
        res: <String, Object?>{'id': 99, 'status': 0},
      );
      final RecordedApiEntryModel after = _sampleApi(
        seq: 2,
        path: '/bill/update',
        req: <String, Object?>{
          'status': 1,
          'totalAmount': 120000,
          'areaUnitId': 5,
          'products': <Object?>[
            <String, Object?>{'id': 10, 'unitPrice': 60000},
          ],
        },
        res: <String, Object?>{'id': 99, 'status': 1},
      );

      final ApiDiffResult diff = ApiDiffEngine.compare(
        before: before,
        after: after,
      );
      expect(diff.isIdentical, isFalse);
      expect(diff.requestDiffs.length, 5);
      expect(
        diff.requestDiffs.any(
          (ApiDiffItem d) =>
              d.path == 'areaUnitId' && d.kind == ApiDiffKind.added,
        ),
        isTrue,
      );
      expect(
        diff.requestDiffs.any(
          (ApiDiffItem d) =>
              d.path == 'tempFlag' && d.kind == ApiDiffKind.removed,
        ),
        isTrue,
      );
      expect(
        diff.requestDiffs.any(
          (ApiDiffItem d) =>
              d.path == 'products[0].unitPrice' &&
              d.kind == ApiDiffKind.changed &&
              d.beforeValue == '50000' &&
              d.afterValue == '60000',
        ),
        isTrue,
      );
      expect(diff.responseDiffs.length, 1);
      expect(diff.queryDiffs, isEmpty);
    });
  });

  group('AutoTestApiInspector slow & duplicate counters', () {
    test('tracks slowCount and duplicateCount accurately', () {
      final AutoTestApiInspector inspector = AutoTestApiInspector(
        config: const AutoTestKitConfig(
          enabled: true,
          slowApiThresholdMs: 2000,
          duplicateApiWindowMs: 5000,
        ),
      );
      inspector.recordCall(
        method: 'GET',
        path: '/product/list',
        fullUrl: 'https://api.example.com/product/list',
        statusCode: 200,
        durationMs: 2500,
      );
      inspector.recordCall(
        method: 'GET',
        path: '/product/list',
        fullUrl: 'https://api.example.com/product/list',
        statusCode: 200,
        durationMs: 120,
      );
      expect(inspector.slowCount.value, 1);
      expect(inspector.duplicateCount.value, 1);
    });
  });

  group('ReplayBatchCsvExporter', () {
    test('generates UTF-8 BOM CSV with escaped cells', () {
      final SavedTestCaseModel tc = SavedTestCaseModel(
        id: 'c1',
        caseCode: 'TC_01',
        title: 'Tạo đơn, giảm 10%',
        expectedResult: 'OK',
        createdAtIso: '2026-12-31T00:00:00Z',
        steps: const <RecordedStepModel>[],
      );
      final ReplayState state = ReplayState(
        phase: ReplayPhase.completed,
        queue: <SavedTestCaseModel>[tc],
        outcomes: <ReplayCaseOutcome>[
          ReplayCaseOutcome(
            testCase: tc,
            verdict: SavedCaseStatus.failed,
            stepsExecuted: 3,
            stepsFailed: 1,
            newApiErrors: 1,
            newPayloadErrors: 0,
            note: 'Lỗi "500", cần kiểm tra',
          ),
        ],
      );
      final String csv = ReplayBatchCsvExporter.toCsv(state);
      expect(csv.startsWith('\uFEFFSTT,Mã Case,Tên Case'), isTrue);
      expect(csv, contains('"Tạo đơn, giảm 10%"'));
      expect(csv, contains('"Lỗi ""500"", cần kiểm tra"'));
    });
  });

  group('Data-Driven SavedTestCaseModel.dataSets', () {
    test('roundtrips JSON and expands datasets into runnable copies', () {
      const SavedTestCaseModel base = SavedTestCaseModel(
        id: 'dd_1',
        caseCode: 'TC_VAT',
        title: 'Tính thuế VAT',
        expectedResult: 'Khớp VAT',
        createdAtIso: '2026-12-31T00:00:00Z',
        steps: <RecordedStepModel>[],
        envVariables: <String, String>{'sp': 'Coca'},
        dataSets: <Map<String, String>>[
          <String, String>{'_name': 'Thuế 0%', 'thue': '0'},
          <String, String>{'_name': 'Thuế 8%', 'thue': '8'},
          <String, String>{'_name': 'Thuế 10%', 'thue': '10'},
        ],
      );

      final SavedTestCaseModel restored =
          SavedTestCaseModel.fromJson(base.toJson());
      expect(restored.dataSets.length, 3);

      final List<SavedTestCaseModel> expanded = restored.expandDataSets();
      expect(expanded.length, 3);
      expect(expanded[0].caseCode, 'TC_VAT_D1');
      expect(expanded[0].title, 'Tính thuế VAT [Thuế 0%]');
      expect(expanded[0].envVariables['sp'], 'Coca');
      expect(expanded[0].envVariables['thue'], '0');
      expect(expanded[2].envVariables['thue'], '10');
    });
  });

  group('TextScale Stress & Custom Inspectors widget integration', () {
    testWidgets('cycles textScaleOverride and renders customInspector in menu',
        (WidgetTester tester) async {
      await AutoTestKit.init(
        AutoTestKitConfig(
          enabled: true,
          customInspectors: <AutoTestCustomInspector>[
            AutoTestCustomInspector(
              id: 'print_log',
              title: 'Lịch sử lệnh in',
              subtitle: 'Xem nội dung bill vừa in',
              icon: CupertinoIcons.printer,
              badgeCountProvider: () => 2,
              builder: (_) => const Scaffold(body: Text('Print Viewer Body')),
            ),
          ],
        ),
      );
      addTearDown(() async => AutoTestKit.disable());

      double capturedScale = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (BuildContext ctx, Widget? child) =>
              AutoTestKit.wrap(enabled: true, child: child!),
          home: Builder(
            builder: (BuildContext ctx) {
              capturedScale = MediaQuery.textScalerOf(ctx).scale(10) / 10;
              return const Scaffold(body: Text('Demo App'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(capturedScale, 1.0);

      // Cycle text scale: 1.0 -> 1.25 -> 1.5 -> null (1.0)
      expect(AutoTestKit.cycleTextScaleOverride(), 1.25);
      await tester.pumpAndSettle();
      expect(capturedScale, closeTo(1.25, 0.01));

      expect(AutoTestKit.cycleTextScaleOverride(), 1.5);
      await tester.pumpAndSettle();
      expect(capturedScale, closeTo(1.5, 0.01));

      expect(AutoTestKit.cycleTextScaleOverride(), isNull);
      await tester.pumpAndSettle();
      expect(capturedScale, 1.0);
    });
  });
}
