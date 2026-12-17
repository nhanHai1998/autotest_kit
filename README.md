# `autotest_kit`

Thư viện **Flutter QA & Autotest Toolkit** độc lập, gọn nhẹ (chỉ phụ thuộc Flutter SDK + `dio`), giúp biến quá trình test tay hằng ngày của QA thành:
- **Autotest Case chuẩn Semantics ID** (tự ghi thao tác chạm/vuốt/gõ/chuyển màn/ghim Assert).
- **Bug Report trực quan có khoanh vùng ảnh** (nút nổi thu sát mép màn hình, chụp sạch không dính nút nổi, vẽ khung/mũi tên/che thông tin nhạy cảm).
- **Cảnh báo sai dữ liệu gửi lên (Payload Guard) ngay cả khi Server trả `HTTP 200 OK`** (tự soi API ring buffer 50 call, phát hiện trùng API, tự che token & xuất `cURL`, chạm ghim trực tiếp trường JSON bị sai).
- **Gửi đa kênh dạng Plug-in (`AutoTestReporter`):** Lưu máy (`ADB Pull`), **Discord Webhook**, **Jira Bug Ticket** (hỗ trợ cả *Jira Automation Webhook* không cần login lẫn *Jira REST API*).

---

## 1. Cài đặt (Không ảnh hưởng đồng đội không dùng)

### Cách A — Dùng từ repo Git cá nhân / nội bộ (Khuyên dùng)
Thêm vào `pubspec.yaml` của app:
```yaml
dependencies:
  autotest_kit:
    git:
      url: https://github.com/<your-username>/autotest_kit.git
      ref: main
```
*(Nếu đồng đội không cần quan tâm thư viện này, `flutter pub get` vẫn tải bình thường; khi build Production không có `--dart-define=AUTOTEST=true`, toàn bộ UI/hook của thư viện được tắt sạch.)*

### Cách B — Phát triển Local Zero-Touch (Không sửa `pubspec.yaml` của app)
Nếu chỉ muốn chạy riêng trên máy cá nhân khi đang code thư viện (người khác không clone `autotest_kit` hoàn toàn không bị lỗi `pub get`), đặt `autotest_kit` ngang hàng repo app và dùng `pubspec_overrides.yaml` (nằm trong `.gitignore`):
```yaml
dependency_overrides:
  autotest_kit:
    path: ../../autotest_kit
```

---

## 2. Tích hợp vào App Flutter (3 bước)

```dart
import 'package:autotest_kit/autotest_kit.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Khởi tạo (mặc định chỉ bật khi --dart-define=AUTOTEST=true)
  await AutoTestKit.init(
    AutoTestKitConfig(
      appId: 'com.example.pos',
      appName: 'My POS',
      environment: 'staging',
      // (Tuỳ chọn) Cắm luật kiểm tra Request Payload đặc thù của app:
      // payloadValidators: const [PosBillPayloadValidator()],
      metadataProvider: () => <String, String>{
        'branch': 'Chi nhánh A',
      },
    ),
  );

  // 2. Gắn Dio Interceptor để tự bắt lỗi API, Duplicate & sai Payload
  final Dio dio = Dio();
  if (AutoTestKit.isEnabled) {
    dio.interceptors.add(AutoTestKit.dioInterceptor);
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorObservers: <NavigatorObserver>[
        if (AutoTestKit.isEnabled) AutoTestKit.routeObserver,
      ],
      // 3. Bọc tầng root với AutoTestKit.wrap(...)
      builder: (BuildContext context, Widget? child) {
        return AutoTestKit.wrap(child: child ?? const SizedBox.shrink());
      },
      home: const HomeScreen(),
    );
  }
}
```

---

## 3. Cấu hình Keys

### 3.1. Semantics Keys (`id:` trên Widget)
`autotest_kit` đọc trực tiếp chuẩn `SemanticsNode.identifier` của Flutter:
- **Nếu app đã có hệ thống Semantics riêng** (như `AutoTestKeyHelper` / `Semantics(identifier: ...)`): **không cần sửa lại gì cả**, thư viện tự nhận 100%.
- **Nếu app mới chưa có:** dùng widget `AutoTestKey(id: 'home_btn_checkout', child: ...)` đi kèm sẵn.
- **Nếu một nút chưa gắn Key:** thư viện vẫn ghi lại được theo `label`/`text`/`route` và tự gắn cảnh báo `missingTestId: true` để Dev biết cần bổ sung key nào.

### 3.2. Keys kết nối Discord & Jira (Tuyệt đối không commit lên Git)
Copy file mẫu `.env.autotest.example.json` thành `.env.autotest.json` (đã có trong `.gitignore`):

```json
{
  "AUTOTEST": "true",
  "AUTOTEST_TESTER_NAME": "Lan QA",
  "AUTOTEST_DISCORD_WEBHOOK": "https://discord.com/api/webhooks/...",
  "AUTOTEST_JIRA_AUTOMATION_WEBHOOK": "https://automation.atlassian.com/pro/hooks/..."
}
```

> **Không bắt Tester đăng nhập rườm rà:**
> - **Discord:** Dùng Webhook URL → Tester chỉ cần nhập tên 1 lần (hoặc truyền sẵn khi build bản test nội bộ).
> - **Jira:** Khuyên dùng **Jira Automation Incoming Webhook** (1 URL duy nhất để tự tạo Bug, không cần nhập Email/Token cá nhân). Nếu bắt buộc dùng tài khoản cá nhân, điền thêm `AUTOTEST_JIRA_BASE_URL`, `AUTOTEST_JIRA_PROJECT_KEY`, `AUTOTEST_JIRA_EMAIL`, `AUTOTEST_JIRA_API_TOKEN` (hoặc nhập 1 lần trong mục **Cài đặt** ngay trên thanh nổi).

---

## 4. Cách chạy & Xuất Test Case YAML

### Chạy app kèm Autotest Kit
```bash
flutter run --dart-define-from-file=.env.autotest.json
# Hoặc chỉ bật cờ nhanh:
flutter run --dart-define=AUTOTEST=true
```

### Chạy ứng dụng Demo độc lập (test thử ngay trong 1 phút)
```bash
cd example
flutter pub get
flutter run --dart-define=AUTOTEST=true
```

### Mở Web Control Panel (Bảng điều khiển 5 tab trên trình duyệt — macOS & Windows)
Thuần Python 3 stdlib, dùng ~20 MB RAM, không cần cài Node/Docker:
```bash
# macOS / Linux:
./tools/start_dashboard.sh --project ../easy_pos_autotest --app-repo ../easy_pos

# Windows:
tools\start_dashboard.bat --project ..\easy_pos_autotest --app-repo ..\easy_pos
```
Mở `http://127.0.0.1:8765` gồm 5 tab: **Trung tâm Chạy Test** (chọn thiết bị, engine Fast ADB/Maestro/Droidsim, Re-run case FAIL, stream log trực tiếp) · **Hộp thư Ghi thao tác** (ADB Pull / kéo-thả `session.json` → sinh YAML) · **Báo cáo & Top Flaky** · **Lint & Key Contract Check** · **Cấu hình `.env` & Ping Discord**.

### Chuyển `session.json` thành file YAML chuẩn (có sẵn `assertApiPayload`)
```bash
# Từ file session.json tải về từ Discord / Jira:
python3 tools/import_recorded_session.py path/to/session.json -o flows/tc_new.yaml

# Hoặc kéo trực tiếp phiên mới nhất từ điện thoại Android đang cắm cáp:
python3 tools/import_recorded_session.py --pull --package com.example.pos -o flows/tc_new.yaml
```

---

## 5. Viết Payload Validator riêng cho App của bạn

Bất kỳ app nào cũng có thể tự cắm luật kiểm tra dữ liệu gửi lên (bắt lỗi ngay cả khi backend trả `HTTP 200 OK`):

```dart
class MyOrderValidator implements AutoTestPayloadValidator {
  @override
  String get name => 'MyOrderValidator';

  @override
  bool matches({required String method, required String path}) =>
      method == 'POST' && path.contains('/orders');

  @override
  List<PayloadViolationModel> validate(AutoTestPayloadContext context) {
    final Object? body = context.requestBody;
    if (body is! Map<Object?, Object?>) return const <PayloadViolationModel>[];
    if (body['warehouseId'] == null) {
      return const <PayloadViolationModel>[
        PayloadViolationModel(
          ruleId: 'MISSING_WAREHOUSE',
          fieldPath: 'warehouseId',
          message: 'Thiếu warehouseId khi tạo đơn',
          actualValue: 'null',
          expectedValue: 'non-null',
        ),
      ];
    }
    return const <PayloadViolationModel>[];
  }
}
```

Xem ví dụ hoàn chỉnh cho POS tại [adapters/pos_sample/pos_bill_payload_validator.dart](adapters/pos_sample/pos_bill_payload_validator.dart).

---

## 6. Tài liệu Quy chuẩn & Hướng dẫn cho QA / Tester
- **Quy chuẩn viết & tổ chức thư mục Test Case (cho cả QA & AI):** [docs/TEST_CASE_STANDARD.md](docs/TEST_CASE_STANDARD.md)
- **Hướng dẫn sử dụng ngắn gọn cho QA / Tester:** [docs/QA_GUIDE.md](docs/QA_GUIDE.md)
