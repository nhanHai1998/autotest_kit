# `autotest_kit`

Thư viện **Flutter QA, Action Recorder & Bug Reporting Toolkit** độc lập, gọn nhẹ (chỉ phụ thuộc Flutter SDK + `dio`), áp dụng được cho **mọi ứng dụng Flutter** (E-commerce, Fintech, Booking, ERP, SaaS, Mobile App...).

Biến thao tác test tay hằng ngày của QA/Dev thành **tài sản kiểm thử thực thụ**:
- **Ghi hành trình chuẩn Semantics ID (`AutoTestActionRecorder`):** Tự bắt chạm, gõ chữ *(tự ẩn mật khẩu thành `${TEST_PASSWORD}`)*, vuốt, chuyển màn, tự nhận diện chạm tắt bàn phím (`- hideKeyboard`) & chạm đóng popup/dialog (`point: "X%,Y%"`).
- **Ghim điều kiện Đúng / Sai (`📌 Assert`):** 1 chạm mở bảng chọn quy tắc kiểm tra (`Khớp chính xác`, `Chứa chuỗi`, `Theo công thức động`, `Phải hiển thị`, `Không hiển thị`) để test case phân biệt được **Đúng vs Sai** chứ không chỉ bấm chạy qua loa.
- **Tự lưu Bản đồ Key từng màn hình (`Screen Key Map` + `diff_screen_maps.py`):** Tự động chụp toàn bộ `Semantics ID → Text` và các dòng chữ chưa gắn ID của từng màn hình, đánh dấu **⭐ Bản Chuẩn (Baseline)** ngay trên app để so sánh giữa các bản build — bắt ngay lỗi mất nút, đổi tên key, mất dòng UI hoặc vỡ đa ngôn ngữ.
- **Báo lỗi trực quan có khoanh ảnh (`BugAnnotatorPage`):** Nút nổi thu gọn sát mép màn hình, chụp sạch màn hình app không dính nút nổi, khoanh vùng/vẽ mũi tên/che thông tin nhạy cảm. Báo lỗi giữa chừng xong bấm **Tiếp tục chạy & ghi tiếp** không mất bước cũ.
- **Soi API & Giỏ ghim nhiều lỗi Data (`ApiLogInspectorPage`):** Lưu 50 request gần nhất, hiện đủ **Request Body + Query Params + Headers** (tự che token), xem **JSON gốc** nền tối, xuất `cURL`, tự bắt lỗi payload ngay cả khi server trả `HTTP 200 OK` (qua plug-in `AutoTestPayloadValidator`), ghim nhiều trường sai trên nhiều API khác nhau rồi bấm **Gửi tất cả** 1 lần.
- **Gửi đa kênh linh hoạt theo từng Dev (`AutoTestReporter`):** Mỗi QA tự dán & lưu nhiều Webhook ngay trên thiết bị (**Discord**, **Jira Automation**, **Jira REST API**, **Slack / Lark / Teams / Custom Webhook**). Khi gửi chọn nhanh **1 Dev phụ trách task** hoặc **Gửi nhiều kênh** cùng lúc — có mã sao lưu 1 dòng (`autotestkit://cfg/...`) để chuyển máy trong 1 giây.
- **Xuất sẵn trọn bộ cho QA & AI:** Tự đính kèm file **Excel UTF-8 BOM (`_steps.csv`)**, **AI Prompt (`_ai_prompt.md`)**, **Screen Maps (`_screen_maps.json`)**, **Session (`_session.json`)**, **Draft YAML (`_draft.yaml`)** và **API Trace (`api_trace.json`)**.

---

## 1. Cài đặt vào bất kỳ App Flutter nào

### Cách A — Kéo từ Git (Khuyên dùng)
Thêm vào `pubspec.yaml` của dự án:
```yaml
dependencies:
  autotest_kit:
    git:
      url: https://github.com/nhanHai1998/autotest_kit.git
      ref: v0.18.1 # Luôn ưu tiên tag mới nhất trong CHANGELOG.md
```

### Cách B — Dùng Local không sửa `pubspec.yaml` chung của team
Nếu bạn chỉ muốn gắn tạm trên máy cá nhân (đồng đội không cần tải repo), đặt `autotest_kit` cạnh dự án và dùng `pubspec_overrides.yaml` (trong `.gitignore`):
```yaml
dependency_overrides:
  autotest_kit:
    path: ../autotest_kit
```

---

## 2. Tích hợp vào App Flutter (3 bước — Bật/Tắt bằng 1 biến `bool`)

Truyền cờ `enabled: true/false` tường minh (ví dụ theo `--dart-define=AUTOTEST=true`). Khi `enabled: false` hoặc gọi `await AutoTestKit.disable()` lúc thu hồi quyền runtime, **toàn bộ Overlay, Error Hook, Recorder, Replay Engine, Dio Interceptor và bộ đệm RAM tắt sạch hoàn toàn với 0 overhead**. Truyền thêm `secretStore` (VD bọc `flutter_secure_storage`) để lưu mật khẩu tài khoản test / PAT / API token trong Keychain/Keystore thay vì JSON thường.

```dart
import 'package:autotest_kit/autotest_kit.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

const bool kEnableAutoTestKit = bool.fromEnvironment('AUTOTEST');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Khởi tạo với cờ enabled: true / false
  await AutoTestKit.init(
    AutoTestKitConfig(
      enabled: kEnableAutoTestKit,
      appId: 'com.example.myapp',
      appName: 'My App',
      environment: 'staging',
      // (Tuỳ chọn) Cắm luật kiểm tra Request Payload đặc thù của app:
      // payloadValidators: const [MyOrderPayloadValidator()],
      metadataProvider: () => <String, String>{
        'env': 'staging',
      },
    ),
  );

  // 2. Gắn Dio Interceptor (tự no-op khi enabled == false)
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
      // 3. Bọc tầng root bằng AutoTestKit.wrap(enabled: ...)
      builder: (BuildContext context, Widget? child) {
        return AutoTestKit.wrap(
          enabled: kEnableAutoTestKit,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const HomeScreen(),
    );
  }
}
```

### Chạy app bật / tắt toolkit
```bash
# Chạy thường (TẮT hoàn toàn autotest_kit — 0 overhead):
flutter run

# Chạy bản QA / Autotest (BẬT nút nổi, recorder, API inspector):
flutter run --dart-define=AUTOTEST=true
```

---

## 3. Gắn Semantics Key & Kết nối Webhook (Không cần đăng nhập)

### 3.1. Semantics Key (`id:` trên Widget)
`autotest_kit` đọc chuẩn `SemanticsNode.identifier` gốc của Flutter:
- Nếu app đã gắn sẵn `Semantics(identifier: '...')` → **tự nhận 100%**, không cần sửa gì.
- Nếu app chưa có → dùng widget `AutoTestKey(id: 'checkout_btn_submit', child: ...)` đi kèm sẵn.
- Nếu nút nào chưa gắn key → tool vẫn ghi được theo chữ hiển thị / tọa độ `%` màn hình và đánh dấu `missingTestId: true` để Dev bổ sung.

### 3.2. Gán nhiều kênh Webhook ngay trên App (theo từng Dev / Dự án)
Không cần hardcode webhook vào code app hay bắt QA đăng nhập phức tạp:
1. Kéo thanh nổi ở mép màn hình → bấm **Kết nối**.
2. Nhập **Tên Người kiểm thử** (lưu bền trên thiết bị, tắt mở app không phải nhập lại).
3. Chạm ô **Discord**, **Jira Webhook**, **Jira API**, hoặc **Webhook khác** (Slack/Lark/Teams) → bấm **Dán** từ Clipboard → bấm **Gửi thử (Ping)** → **Lưu & Kết nối**.
4. Có thể lưu nhiều kênh cho từng Dev khác nhau (vd: `Dev A`, `Dev B`, `Jira Dự án`). Khi gửi báo lỗi hoặc hành trình, chọn nhanh chế độ **`Chọn 1 Dev`** hoặc **`Gửi nhiều kênh`** (tự nhớ lựa chọn cho các lần gửi tiếp theo).
5. Dùng **Copy mã cấu hình / Dán khôi phục** (`autotestkit://cfg/...`) để chuyển toàn bộ danh sách kênh sang máy khác trong 1 giây.

*(Hoặc truyền mặc định lúc build qua `--dart-define-from-file=.env.autotest.json` — xem mẫu [.env.autotest.example.json](.env.autotest.example.json).)*

---

## 4. Bộ công cụ dòng lệnh & Web Control Panel (`tools/`)

### 4.1. Chạy ứng dụng Demo độc lập
```bash
cd example
flutter pub get
flutter run --dart-define=AUTOTEST=true
```

### 4.2. Chuyển `session.json` thành YAML chuẩn & file Excel (`.csv`)
```bash
# Tự đặt YAML vào đúng flows/<module>/cases/ và xuất file Excel UTF-8 BOM:
python3 tools/import_recorded_session.py path/to/session.json --project ../my_autotest_repo --csv

# Hoặc kéo trực tiếp phiên mới nhất từ máy Android đang cắm cáp:
python3 tools/import_recorded_session.py --pull --package com.example.myapp --project ../my_autotest_repo --csv
```

### 4.3. So sánh Bản đồ Key từng màn hình (phát hiện mất nút / mất dòng / sai text)
```bash
# Bước 1: Chốt bản chuẩn (sau khi QA duyệt bản app đang chạy ĐÚNG):
python3 tools/diff_screen_maps.py \
  --baseline screen_maps/baseline.json \
  --current TC_ORDER_001_screen_maps.json \
  --update-baseline

# Bước 2: So sánh bản build mới với bản chuẩn (trả exit code 1 nếu mất key/mất chữ/đổi text; trả 2 nếu màn chưa có bản chuẩn):
python3 tools/diff_screen_maps.py \
  --baseline screen_maps/baseline.json \
  --current new_run_screen_maps.json
```

### 4.4. Mở Web Control Panel (5 tab trên trình duyệt — macOS & Windows)
Thuần Python 3 stdlib (~20 MB RAM, không cần cài Node/Docker):
```bash
# macOS / Linux:
./tools/start_dashboard.sh --project ../my_autotest_repo --app-repo ../my_flutter_app

# Windows:
tools\start_dashboard.bat --project ..\my_autotest_repo --app-repo ..\my_flutter_app
```
Mở `http://127.0.0.1:8765`: **Trung tâm Chạy Test** (chọn thiết bị, stream log live, Re-run case FAIL) · **Hộp thư Ghi thao tác** · **Báo cáo & Top Flaky** · **Lint & Key Contract Check** · **Cấu hình**.

---

## 5. Viết Payload Validator riêng cho nghiệp vụ App của bạn

Cắm bất kỳ luật kiểm tra Request/Response nào để tự bắt lỗi gửi sai trường data ngay cả khi server trả `HTTP 200 OK`:

```dart
class MyCheckoutValidator implements AutoTestPayloadValidator {
  const MyCheckoutValidator();

  @override
  String get name => 'MyCheckoutValidator';

  @override
  bool matches({required String method, required String path}) =>
      method == 'POST' && path.contains('/orders');

  @override
  List<PayloadViolationModel> validate(AutoTestPayloadContext context) {
    final Object? body = context.requestBody;
    if (body is! Map<Object?, Object?>) return const <PayloadViolationModel>[];
    if (body['items'] is List && (body['items']! as List<Object?>).isEmpty) {
      return const <PayloadViolationModel>[
        PayloadViolationModel(
          ruleId: 'EMPTY_ITEMS',
          fieldPath: 'items',
          message: 'Không được gửi đơn hàng với danh sách items rỗng',
          actualValue: '[]',
          expectedValue: 'items.length >= 1',
        ),
      ];
    }
    return const <PayloadViolationModel>[];
  }
}
```

Xem thêm ví dụ mẫu tại [adapters/pos_sample/pos_bill_payload_validator.dart](adapters/pos_sample/pos_bill_payload_validator.dart).

---

## 6. Tài liệu Quy chuẩn & Hướng dẫn
- **Quy chuẩn viết & tổ chức thư mục Test Case (cho QA & AI):** [docs/TEST_CASE_STANDARD.md](docs/TEST_CASE_STANDARD.md)
- **Hướng dẫn sử dụng nhanh cho QA / Tester:** [docs/QA_GUIDE.md](docs/QA_GUIDE.md)
- **Lịch sử phiên bản:** [CHANGELOG.md](CHANGELOG.md)

## Quy tắc đặt Key (Key naming rule)

Bộ công cụ dùng **đúng quy tắc app sinh Key lúc chạy** (`AutoTestKeyHelper.resolveId` trong Easy POS):

```
<màn>_<loại>_<tên>             account_pagebuilder_btn_common_action_save
<màn>_<loại>_<tên>_<mã dòng>   sale_order_tap_select_product_sp01
```

- `màn`: route bỏ `/` hoặc `/~`, chữ thường, ký tự lạ → `_` (`/~SALE/ORDER` ⇒ `sale_order`, `/` ⇒ `root`);
  trong popup là `sheet_<tên>` / `dialog_<tên>` / `tab_<tên>`
- `loại` (theo widget): `inp` ô nhập · `btn` nút · `tap` vùng chạm/dòng list · `qty` tăng/giảm SL ·
  `res` giá trị kết quả · `sw` công tắc · `nav` dòng điều hướng · `act` nút thanh tiêu đề · `txt` chữ
- `tên`: **ưu tiên khoá LocaleKeys** của đúng chữ đó (chữ "Lưu" ⇒ `common_action_save`); không có thì bỏ dấu,
  ký tự lạ → `_`; icon `.svg` ⇒ tên file
- `mã dòng`: mã SP / mã đơn / số thứ tự của dòng trong list (`AutoTestItemScope`)

`KeyNamingRule` có 2 hook để app cắm bộ sinh thật của mình (`nameResolver`, `screenResolver`) — Easy POS đã cắm
trong `autotest_kit_bootstrap.dart`, nên gợi ý trong **Bổ sung Key** trùng với Key app sẽ sinh. Phần `loại`
phụ thuộc widget cụ thể (BaseButton → `btn`, BaseTap → `tap`...) nên tester chọn trong hộp thoại; màn hình thật
(`account_pagebuilder`...) được suy ra từ các bước đã có Key cùng route.

Công cụ dùng quy tắc này: **Bổ sung Key**, **Gửi Dev thiếu Key**, **Soi Key** và các mẫu testcase có sẵn.

## Ghép / tách / sắp xếp hành trình

- **Tách case**: trong Case Studio bấm `✂ Tách case`, chạm đường ✂ giữa hai bước (hoặc `Gợi ý theo màn`).
- **Ghép hành trình**: `Ghép hành trình` (Kho Case) hoặc `+ Ghép Case/Mẫu` (Case Studio) — lấy BẤT KỲ bước nào
  của BẤT KỲ case nào vào giỏ, kéo ☰ đổi thứ tự rồi tạo hành trình mới.
- **Thứ tự chạy**: chọn nhiều case rồi bấm Chạy → sắp xếp thứ tự trước khi chạy.
- **Thay thao tác**: sửa bước (✏️) để đổi Chạm ↔ Nhập ↔ Vuốt…, đổi Key/nhãn khi giao diện thay đổi.
