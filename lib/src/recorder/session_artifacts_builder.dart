import 'dart:convert';

import '../models/recorded_api_entry_model.dart';
import '../models/recorded_session_model.dart';
import '../models/recorded_step_model.dart';
import '../models/screen_snapshot_model.dart';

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
  static String buildAiPrompt(RecordedSessionModel session) {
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
      ..writeln('4. Kiểm tra lại bằng linter trước khi bàn giao.');

    return sb.toString();
  }

  static String _csvCell(String raw) {
    final String escaped = raw.replaceAll('"', '""');
    return '"$escaped"';
  }
}
