import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';

/// Example payload validator demonstrating automatic `DATA !` detection even
/// when the server responds with HTTP 200 OK.
class DemoOrderPayloadValidator implements AutoTestPayloadValidator {
  const DemoOrderPayloadValidator();

  @override
  String get name => 'DemoOrderPayloadValidator';

  @override
  bool matches({required String method, required String path}) =>
      method == 'POST' && path.contains('/bill/create');

  @override
  List<PayloadViolationModel> validate(AutoTestPayloadContext context) {
    final Object? body = context.requestBody;
    if (body is! Map<Object?, Object?>) return const <PayloadViolationModel>[];
    final List<PayloadViolationModel> out = <PayloadViolationModel>[];
    if (body['warehouseId'] == null) {
      out.add(
        const PayloadViolationModel(
          ruleId: 'MISSING_WAREHOUSE_ID',
          fieldPath: 'warehouseId',
          message: 'Thiếu warehouseId (BE sẽ không trừ tồn kho)',
          actualValue: 'null',
          expectedValue: '101',
        ),
      );
    }
    final num amount = (body['amount'] as num?) ?? 0;
    final num discount = (body['discountAmount'] as num?) ?? 0;
    final num total = (body['totalAmount'] as num?) ?? 0;
    if ((amount - discount - total).abs() > 1) {
      out.add(
        PayloadViolationModel(
          ruleId: 'TOTAL_MISMATCH',
          fieldPath: 'totalAmount',
          message: 'Lệch tổng tiền: totalAmount ($total) != amount - discount (${amount - discount})',
          actualValue: '$total',
          expectedValue: '${amount - discount}',
        ),
      );
    }
    return out;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AutoTestKit.init(
    AutoTestKitConfig(
      enabled: true,
      appId: 'dev.autotestkit.example',
      appName: 'AutoTestKit Demo',
      environment: 'demo',
      appVersion: '0.1.0',
      payloadValidators: const <AutoTestPayloadValidator>[
        DemoOrderPayloadValidator(),
      ],
      metadataProvider: () => const <String, String>{
        'store': 'Cửa hàng mẫu',
      },
    ),
  );
  runApp(const DemoApp());
}

class DemoApp extends StatelessWidget {
  const DemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AutoTestKit Demo',
      navigatorObservers: <NavigatorObserver>[AutoTestKit.routeObserver],
      builder: (BuildContext context, Widget? child) {
        return AutoTestKit.wrap(child: child ?? const SizedBox.shrink());
      },
      home: const DemoCheckoutScreen(),
    );
  }
}

class DemoCheckoutScreen extends StatefulWidget {
  const DemoCheckoutScreen({super.key});

  @override
  State<DemoCheckoutScreen> createState() => _DemoCheckoutScreenState();
}

class _DemoCheckoutScreenState extends State<DemoCheckoutScreen> {
  final TextEditingController _noteCtrl = TextEditingController();
  int _qty = 1;
  String _status = 'Sẵn sàng';

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _simulateWrongPayload200() {
    AutoTestKit.apiInspector.recordCall(
      method: 'POST',
      path: '/api/client/page/bill/create',
      fullUrl: 'https://demo.local/api/client/page/bill/create',
      statusCode: 200,
      durationMs: 180,
      requestBody: <String, Object?>{
        'warehouseId': null,
        'amount': _qty * 50000,
        'discountAmount': 5000,
        'totalAmount': _qty * 50000, // Deliberately wrong total!
        'note': _noteCtrl.text,
      },
      responseBody: const <String, Object?>{
        'status': true,
        'message': 'Created',
        'billCode': 'HD-001',
      },
    );
    setState(() {
      _status =
          'Đã gọi POST /bill/create (HTTP 200 OK) nhưng thiếu warehouseId & lệch tổng tiền — xem badge tím DATA! ở mép phải!';
    });
  }

  void _simulateHttp500() {
    AutoTestKit.apiInspector.recordCall(
      method: 'POST',
      path: '/api/client/page/bill/payment',
      fullUrl: 'https://demo.local/api/client/page/bill/payment',
      statusCode: 500,
      durationMs: 420,
      requestBody: <String, Object?>{'amount': _qty * 50000},
      responseBody: const <String, Object?>{
        'status': false,
        'errorCode': 'ERR_500',
        'message': 'Internal server error',
      },
    );
    setState(() {
      _status = 'Đã giả lập lỗi HTTP 500 — xem badge đỏ API! ở mép phải!';
    });
  }

  @override
  Widget build(BuildContext context) {
    final int total = _qty * 50000;
    return Scaffold(
      appBar: AppBar(title: const Text('AutoTestKit Demo POS')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          const Text(
            'Kéo thanh gạt nhỏ ở mép phải màn hình để mở Recorder / Báo lỗi khoanh vùng / API Inspector.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Trà sữa trân châu',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text('50.000 ₫'),
                      ],
                    ),
                  ),
                  AutoTestKey(
                    id: 'demo_checkout_btn_minus',
                    enabled: true,
                    child: IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                    ),
                  ),
                  AutoTestKey(
                    id: 'demo_checkout_lbl_qty',
                    enabled: true,
                    label: '$_qty',
                    child: Text(
                      '$_qty',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  AutoTestKey(
                    id: 'demo_checkout_btn_plus',
                    enabled: true,
                    child: IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => setState(() => _qty++),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          AutoTestKey(
            id: 'demo_checkout_inp_note',
            enabled: true,
            child: TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Ghi chú đơn hàng',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          AutoTestKey(
            id: 'demo_checkout_lbl_total',
            enabled: true,
            label: '$total',
            child: Text(
              'Tổng tiền: $total ₫',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 16),
          AutoTestKey(
            id: 'demo_checkout_btn_simulate_bad_payload',
            enabled: true,
            child: FilledButton.icon(
              onPressed: _simulateWrongPayload200,
              icon: const Icon(Icons.warning_amber_rounded),
              label: const Text('Giả lập HTTP 200 nhưng sai Payload'),
            ),
          ),
          const SizedBox(height: 8),
          AutoTestKey(
            id: 'demo_checkout_btn_simulate_500',
            enabled: true,
            child: OutlinedButton.icon(
              onPressed: _simulateHttp500,
              icon: const Icon(Icons.error_outline_rounded),
              label: const Text('Giả lập lỗi API HTTP 500'),
            ),
          ),
          const SizedBox(height: 16),
          Text(_status, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}
