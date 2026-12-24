part of 'jira_issue_reporter.dart';

String _buildJiraDescription(AutoTestReportBundle bundle) {
  final RecordedBugModel? bug = bundle.bug;
  final RecordedSessionModel session = bundle.session;
  final String tester = session.testerName.isNotEmpty
      ? session.testerName
      : bundle.settings.testerName;

  final StringBuffer sb = StringBuffer()
    ..writeln('h3. Thông tin chung')
    ..writeln('* *App:* ${session.appName} (`${session.appId}`)')
    ..writeln('* *Môi trường:* ${session.environment}')
    ..writeln('* *Người báo lỗi:* ${tester.isEmpty ? 'QA Tester' : tester}')
    ..writeln('* *Thiết bị:* ${session.deviceSummary}')
    ..writeln('* *Màn hình:* `${bug?.route ?? '-'}`');

  if (session.metadata.isNotEmpty) {
    session.metadata.forEach((String k, String v) {
      sb.writeln('* *$k:* $v');
    });
  }

  if (bug != null) {
    sb
      ..writeln('')
      ..writeln('h3. Mô tả lỗi')
      ..writeln(bug.description.isEmpty ? '(Không có mô tả)' : bug.description);
    if (bug.expectedBehavior.isNotEmpty) {
      sb
        ..writeln('')
        ..writeln('h3. Kết quả mong đợi')
        ..writeln(bug.expectedBehavior);
    }
  }

  if (session.steps.isNotEmpty) {
    sb
      ..writeln('')
      ..writeln('h3. Các bước tái hiện (Steps to Reproduce)');
    for (final RecordedStepModel step in session.steps) {
      sb.writeln('# ${step.describe()}');
    }
  }

  if (bug != null && bug.highlightedFields.isNotEmpty) {
    sb
      ..writeln('')
      ..writeln('h3. Trường dữ liệu (Payload / Response) nghi sai');
    for (final HighlightedFieldModel f in bug.highlightedFields) {
      sb.writeln(
        '* `${f.apiPath}` -> `${f.section}.${f.fieldPath}` = `${f.actualValue}`'
        '${f.expectedNote.isNotEmpty ? ' (Kỳ vọng: ${f.expectedNote})' : ''}',
      );
    }
  }

  final List<RecordedApiEntryModel> issueApis = bundle.attachedApis
      .where((RecordedApiEntryModel a) => a.hasAnyIssue)
      .toList();
  if (issueApis.isNotEmpty) {
    sb
      ..writeln('')
      ..writeln('h3. API lỗi / vi phạm Payload');
    for (final RecordedApiEntryModel api in issueApis.take(5)) {
      sb.writeln(
        '* *${api.method} ${api.path}* (HTTP ${api.statusCode}, ${api.durationMs}ms): ${api.errorSummary}',
      );
      for (final PayloadViolationModel v in api.payloadViolations) {
        sb.writeln('** [${v.fieldPath}] ${v.message}');
      }
    }
  }

  if (bundle.session.flutterErrors.isNotEmpty) {
    sb
      ..writeln('')
      ..writeln('h3. Flutter UI / Overflow Errors')
      ..writeln('{code}');
    for (final String e in bundle.session.flutterErrors.take(5)) {
      sb.writeln(e);
    }
    sb.writeln('{code}');
  }

  return sb.toString();
}
