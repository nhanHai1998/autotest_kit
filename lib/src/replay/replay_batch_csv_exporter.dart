import 'dart:io';

import 'package:flutter/services.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'replay_state.dart';

/// Generates an Excel-friendly UTF-8 BOM CSV summary from a completed batch
/// [ReplayState] and saves it to local storage while copying to clipboard.
class ReplayBatchCsvExporter {
  ReplayBatchCsvExporter._();

  static String toCsv(ReplayState state) {
    final StringBuffer sb = StringBuffer('\uFEFF')
      ..writeln(
        'STT,Mã Case,Tên Case,Kết quả,Bước đã chạy,Bước lỗi,API lỗi mới,Data sai mới,Ghi chú',
      );
    for (int i = 0; i < state.outcomes.length; i++) {
      final ReplayCaseOutcome o = state.outcomes[i];
      final String verdictLabel = switch (o.verdict) {
        SavedCaseStatus.passed => 'Đạt',
        SavedCaseStatus.failed => 'Lỗi',
        SavedCaseStatus.untested => 'Bỏ qua',
      };
      sb.writeln(
        '${i + 1},'
        '${_csvCell(o.testCase.caseCode)},'
        '${_csvCell(o.testCase.title)},'
        '${_csvCell(verdictLabel)},'
        '${o.stepsExecuted},'
        '${o.stepsFailed},'
        '${o.newApiErrors},'
        '${o.newPayloadErrors},'
        '${_csvCell(o.note)}',
      );
    }
    return sb.toString();
  }

  static Future<String> copyAndSave({
    required ReplayState state,
    required AutoTestKitConfig config,
  }) async {
    final String csv = toCsv(state);
    try {
      await Clipboard.setData(ClipboardData(text: csv));
    } on Object {
      // Clipboard may be unavailable in headless tests.
    }
    try {
      final Directory dir = await config.resolveStorageDirectory();
      final int ts = DateTime.now().millisecondsSinceEpoch;
      final File file = File('${dir.path}/batch_summary_$ts.csv');
      await file.writeAsString(csv);
      return '📊 Đã copy CSV tổng kết & lưu tại ${file.path}';
    } on Object {
      return '📊 Đã copy CSV tổng kết (${state.outcomes.length} case) vào Clipboard!';
    }
  }

  static String _csvCell(String raw) {
    final String clean = raw.replaceAll('\r', ' ').replaceAll('\n', ' ');
    if (clean.contains(',') || clean.contains('"')) {
      return '"${clean.replaceAll('"', '""')}"';
    }
    return clean;
  }
}
