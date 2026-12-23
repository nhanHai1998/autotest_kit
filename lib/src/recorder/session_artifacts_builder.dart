import 'dart:convert';

import 'package:autotest_kit/src/models/models_src.dart';

/// Builds Excel-ready UTF-8 BOM CSV tables of recorded steps AND a ready-to-paste
/// AI Prompt so QA can generate standardized YAML test cases with zero guesswork.
class SessionArtifactsBuilder {
  const SessionArtifactsBuilder._();

  /// Serializes all captured [ScreenSnapshotModel] entries into a golden
  /// screen-contract JSON file (`*_screen_maps.json`) for baseline diffing.
  static String buildScreenMapsJson(RecordedSessionModel session) {
    if (session.screenSnapshots.isEmpty) return '';
    const JsonEncoder pretty = JsonEncoder.withIndent('  ');
    final List<String> sortedRoutes = session.screenSnapshots.keys.toList()
      ..sort();
    final Map<String, Object?> screens = <String, Object?>{
      for (final String key in sortedRoutes)
        key: session.screenSnapshots[key]!.toJson(),
    };
    return pretty.convert(<String, Object?>{
      'schemaVersion': 1,
      'appId': session.appId,
      'appName': session.appName,
      'environment': session.environment,
      'isBaseline': session.isBaseline,
      'capturedAtIso': session.endedAtIso,
      'screenCount': screens.length,
      'screens': screens,
    });
  }

  /// Generates a UTF-8 BOM (`.csv`) spreadsheet that opens cleanly in Microsoft
  /// Excel and Google Sheets with full Vietnamese diacritics support.
  static String buildExcelCsv(RecordedSessionModel session) {
    final StringBuffer sb = StringBuffer()
      ..write('\uFEFF')
      ..writeln(
        'Ma_TC,Module,Ten_Kich_Ban,STT,Man_Hinh,Hanh_Dong,Semantics_ID,Nhan_Hien_Thi,Du_Lieu_Nhap,Thieu_ID,Ky_Vong,Ghi_Chu',
      );

    final String code =
        session.caseCode.trim().isNotEmpty ? session.caseCode.trim() : 'TC_NEW';
    final String suite = session.suiteName.trim().isNotEmpty
        ? session.suiteName.trim()
        : 'recorded';

    for (final RecordedStepModel s in session.steps) {
      String expectedCell =
          s.stepIndex == session.steps.length ? session.expectedResult : '';
      if (s.actionType == RecordedActionType.assertPin) {
        final String exp =
            s.expectedValue.isNotEmpty ? s.expectedValue : s.textValue;
        expectedCell = '[${s.assertRule.labelVi}] $exp';
      }
      final List<String> row = <String>[
        code,
        suite,
        session.sessionName,
        '${s.stepIndex}',
        s.route,
        s.actionType.value,
        s.semanticsId,
        s.fallbackLabel,
        s.masked ? r'${TEST_PASSWORD}' : s.textValue,
        s.missingTestId ? 'CO' : 'KHONG',
        expectedCell,
        s.note,
      ];
      sb.writeln(row.map(_csvCell).join(','));
    }
    return sb.toString();
  }

  /// Generates a concise Markdown prompt that QA can paste directly to an AI
  /// assistant (alongside `session.json`) to produce a standardized YAML flow
  /// in the exact target folder.
  ///
  /// [examples] are full YAML cases appended under `## Ví dụ mẫu (EX)` so an
  /// external AI (without repo access) can imitate the exact house style. When
  /// empty, [defaultAiPromptExample] is used.
  static String buildAiPrompt(
    RecordedSessionModel session, {
    List<String> examples = const <String>[],
  }) {
    final String code =
        session.caseCode.trim().isNotEmpty ? session.caseCode.trim() : 'TC_NEW';
    final String suite = session.suiteName.trim().isNotEmpty
        ? session.suiteName.trim()
        : 'recorded';
    final String targetPath = session.recommendedYamlPath;

    final StringBuffer sb = StringBuffer()
      ..writeln('# Prompt sinh Auto Test Case từ hành trình đã ghi')
      ..writeln('')
      ..writeln('Hãy giúp tôi chuyển file `session.json` đính kèm thành file Autotest YAML hoàn chỉnh theo đúng quy chuẩn `docs/TEST_CASE_STANDARD.md` và `RULES.md`:')
      ..writeln('')
      ..writeln('## Thông tin Test Case')
      ..writeln('- **Mã Test Case:** `$code`')
      ..writeln('- **Module / Suite:** `$suite`')
      ..writeln('- **Tên kịch bản:** ${session.sessionName}')
      ..writeln('- **File đích bắt buộc:** `$targetPath`')
      ..writeln('- **App / Môi trường:** `${session.appId}` (`${session.environment}`)')
      ..writeln('- **Người ghi:** ${session.testerName.isEmpty ? 'QA' : session.testerName}')
      ..writeln('- **Kết quả kỳ vọng:** ${session.expectedResult.isEmpty ? '(Kiểm tra theo các bước đã ghim Assert)' : session.expectedResult}')
      ..writeln('')
      ..writeln('## Tóm tắt hành trình (${session.steps.length} bước)');

    for (final RecordedStepModel step in session.steps) {
      sb.writeln('${step.stepIndex}. ${step.describe()}');
    }

    final List<RecordedStepModel> asserts = session.steps
        .where((RecordedStepModel s) => s.actionType == RecordedActionType.assertPin)
        .toList();
    if (asserts.isNotEmpty) {
      sb
        ..writeln('')
        ..writeln(
          '## Các điểm kiểm tra (Assert) QA đã ghim — BẮT BUỘC phải khớp Đúng/Sai',
        );
      for (final RecordedStepModel a in asserts) {
        final String exp =
            a.expectedValue.isNotEmpty ? a.expectedValue : a.textValue;
        sb.writeln(
          '- Bước ${a.stepIndex} (`${a.route}`): **[${a.assertRule.labelVi}]** '
          'target=`${a.semanticsId.isNotEmpty ? a.semanticsId : a.fallbackLabel}` '
          '→ kỳ vọng: `$exp` (giá trị thực tế lúc ghi: `${a.textValue}`)',
        );
      }
    }

    final List<RecordedApiEntryModel> mutApis = session.apiEntries
        .where((RecordedApiEntryModel a) => a.isMutation || a.hasAnyIssue)
        .take(8)
        .toList();
    if (mutApis.isNotEmpty) {
      sb
        ..writeln('')
        ..writeln('## API đã ghi nhận trong hành trình (dùng để thêm `assertApiPayload` nếu cần)');
      for (final RecordedApiEntryModel a in mutApis) {
        sb.writeln(
          '- `${a.method} ${a.path}` (HTTP ${a.statusCode})'
          '${a.hasPayloadViolation ? ' — ⚠️ ${a.payloadViolations.length} lỗi payload' : ''}',
        );
      }
    }

    sb
      ..writeln('')
      ..writeln('## Yêu cầu bắt buộc khi sinh YAML')
      ..writeln('1. Đặt file đúng tại `$targetPath` (cập nhật vào `SUITE_${suite.toUpperCase()}_*.yaml` / `ALL_${suite.toUpperCase()}_TEST.yaml` nếu có).')
      ..writeln('2. Không hardcode số tiền/tổng tiền (dùng `captureVar` + `assertFormula`), không hardcode mã sản phẩm (`_sp123` -> `_sp.*`), không dùng tọa độ pixel.')
      ..writeln('3. Các bước bị đánh dấu `[thiếu ID]` hãy tra `screen_maps/` để thay bằng `id:` chuẩn nếu đã có, hoặc liệt kê riêng để Dev bổ sung key.')
      ..writeln('4. Kiểm tra lại bằng linter trước khi bàn giao.')
      ..writeln(
        '5. **CHỈ dùng các lệnh app chạy được** (lệnh khác sẽ bị bỏ qua im lặng): '
        '`tapOn`, `inputText`, `clearAndInputText`, `assertVisible`, `assertNotVisible`, '
        '`extendedWaitUntil`, `scrollUntilVisible`, `swipe`, `back`, `hideKeyboard`, '
        '`captureVar`, `assertFormula`, `assertApiPayload` (chỉ `notNull`/`nonEmpty`), '
        '`assertApiResponse` (chỉ `statusCode`/`notNull`), `runFlow`. '
        'Không dùng `repeat`, `evalScript`, `captureId`, `assertIdChanged`, `equalsText`.',
      )
      ..writeln(
        '6. Nếu trả nhiều file: ngăn cách bằng dòng `# ===== file: <đường dẫn>.yaml =====` '
        'để dán một lần vào app (Kho case → Nhập Case).',
      )
      ..writeln('')
      ..writeln('## Ví dụ mẫu (EX) — bắt chước đúng văn phong & cú pháp')
      ..writeln('')
      ..writeln(
        'Chỉ dùng làm KHUÔN. Không chép `id:` hay số liệu của ví dụ vào case mới; '
        'mọi `id:` phải lấy từ `session.json` / `screen_maps/`.',
      );
    final List<String> exs = examples
        .where((String e) => e.trim().isNotEmpty)
        .toList(growable: false);
    final List<String> shown =
        exs.isEmpty ? <String>[defaultAiPromptExample] : exs;
    for (int i = 0; i < shown.length; i++) {
      sb
        ..writeln('')
        ..writeln('### EX ${i + 1}')
        ..writeln('```yaml')
        ..writeln(shown[i].trimRight())
        ..writeln('```');
    }

    return sb.toString();
  }

  /// Generic worked example covering the five iron rules (dynamic `id:`
  /// regex, `captureVar` + `assertFormula`, `${TEST_PASSWORD}`,
  /// `assertApiPayload` / `assertApiResponse`, no pixel coordinates).
  static const String defaultAiPromptExample = r'''
# Title: Thanh toán tiền mặt đơn 1 sản phẩm, tổng tiền = đơn giá x SL
# Case: TC_SALES_001
# Route: /APP_ORDER/CREATEORDER
# Expected: Tổng cộng = đơn giá x 2, POST /order/create HTTP 200 status=true
appId: com.example.app
---
- runFlow: ../../../subflows/reset_home.yaml
- tapOn:
    id: "order_create_tap_product_card_.*"   # KHÔNG dùng mã cứng kiểu _sp747
    index: 0
- captureVar:
    name: "unit_price"                       # KHÔNG hardcode số tiền
    id: "order_create_res_product_price"
- tapOn:
    id: "order_create_qty_plus"
- assertFormula:
    id: "order_create_res_total"
    expr: "unit_price * 2"
    tolerance: 1
- tapOn:
    id: "order_create_btn_pay"               # KHÔNG đặt optional: true ở bước Thanh toán
- extendedWaitUntil:
    visible:
      id: "payment_btn_cash"
    timeout: 8000
- tapOn:
    id: "payment_btn_cash"
- assertApiPayload:
    endpoint: "/order/create"
    notNull: "paymentMethod"
- assertApiResponse:
    endpoint: "/order/create"
    statusCode: 200
    notNull: "status"
- assertVisible:
    id: "payment_success_title"
''';

  static String _csvCell(String raw) {
    final String escaped = raw.replaceAll('"', '""');
    return '"$escaped"';
  }
}
