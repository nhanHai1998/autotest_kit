part of 'discord_webhook_reporter.dart';

Map<String, Object?> _buildReplaySummaryPayload({
  required String appName,
  required String environment,
  required String testerName,
  required int totalCount,
  required int passedCount,
  required int failedCount,
  required int skippedCount,
  required bool autoMode,
  required List<String> failureLines,
}) {
  final int color = failedCount > 0 ? 0xE11D48 : 0x16A34A;
  final String who = testerName.trim().isNotEmpty ? testerName.trim() : 'QA';
  final List<Map<String, Object?>> fields = <Map<String, Object?>>[
    <String, Object?>{'name': 'Người chạy', 'value': who, 'inline': true},
    <String, Object?>{
      'name': 'Môi trường',
      'value': environment,
      'inline': true,
    },
    <String, Object?>{
      'name': 'Chế độ',
      'value': autoMode ? 'Chạy thông suốt (Tự động)' : 'Hỏi từng case',
      'inline': true,
    },
    <String, Object?>{
      'name': 'Kết quả',
      'value':
          '✅ **$passedCount** Đạt · ❌ **$failedCount** Lỗi · ⏭ **$skippedCount** Bỏ qua (Tổng $totalCount)',
      'inline': false,
    },
    if (failureLines.isNotEmpty)
      <String, Object?>{
        'name': 'Danh sách case lỗi',
        'value': _truncateDiscordText(failureLines.take(15).join('\n'), 950),
        'inline': false,
      },
  ];

  return <String, Object?>{
    'username': '$appName Autotest Kit',
    'embeds': <Map<String, Object?>>[
      <String, Object?>{
        'title': failedCount > 0
            ? '❌ [REPLAY SUMMARY] $passedCount/$totalCount Đạt ($failedCount lỗi)'
            : '✅ [REPLAY SUMMARY] $passedCount/$totalCount Đạt 100%',
        'color': color,
        'fields': fields,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      },
    ],
  };
}

({
  Map<String, Object?> payloadJson,
  List<_MultipartAttachment> attachments,
}) _buildBundlePayloadAndAttachments(AutoTestReportBundle bundle) {
  final bool isBug = bundle.kind == AutoTestReportKind.bugReport;
  final RecordedBugModel? bug = bundle.bug;
  final RecordedSessionModel session = bundle.session;
  final String tester = session.testerName.isNotEmpty
      ? session.testerName
      : (bundle.settings.testerName.isNotEmpty
          ? bundle.settings.testerName
          : 'QA Tester');

  final String codeTag = session.caseCode.trim().isNotEmpty
      ? '[${session.caseCode.trim().toUpperCase()}] '
      : '';
  final String baselineTag = session.isBaseline ? '⭐ [BẢN CHUẨN] ' : '';
  final String title = isBug && bug != null
      ? '🚩 [BUG REPORT] $codeTag${bug.title}'
      : '⏺ $baselineTag[TEST JOURNEY] $codeTag${session.sessionName}';

  final int color = isBug
      ? (bug?.severity == BugSeverity.high ? 0xDF0000 : 0xF59E0B)
      : 0x16A34A;

  final List<Map<String, Object?>> fields = _buildBundleEmbedFields(
    bundle: bundle,
    isBug: isBug,
    bug: bug,
    session: session,
    tester: tester,
  );

  final StringBuffer desc = StringBuffer();
  if (isBug && bug != null) {
    if (bug.description.isNotEmpty) {
      desc.writeln('**Mô tả:** ${bug.description}');
    }
    if (bug.expectedBehavior.isNotEmpty) {
      desc.writeln('**Kỳ vọng:** ${bug.expectedBehavior}');
    }
  } else if (session.notes.isNotEmpty) {
    desc.writeln('**Ghi chú:** ${session.notes}');
  }

  final Map<String, Object?> embed = <String, Object?>{
    'title': _truncateDiscordText(title, 250),
    if (desc.isNotEmpty)
      'description': _truncateDiscordText(desc.toString(), 3500),
    'color': color,
    'fields': fields,
    'timestamp': DateTime.now().toUtc().toIso8601String(),
  };

  final List<_MultipartAttachment> attachments = _buildBundleAttachments(
    bundle: bundle,
    session: session,
    embed: embed,
  );

  return (
    payloadJson: <String, Object?>{
      'username': '${session.appName} Autotest Kit',
      'embeds': <Map<String, Object?>>[embed],
    },
    attachments: attachments,
  );
}

List<Map<String, Object?>> _buildBundleEmbedFields({
  required AutoTestReportBundle bundle,
  required bool isBug,
  required RecordedBugModel? bug,
  required RecordedSessionModel session,
  required String tester,
}) {
  final List<Map<String, Object?>> fields = <Map<String, Object?>>[
    <String, Object?>{'name': 'Người test', 'value': tester, 'inline': true},
    <String, Object?>{
      'name': 'Môi trường',
      'value': '${session.environment} (${session.appId})',
      'inline': true,
    },
    if (session.deviceSummary.isNotEmpty)
      <String, Object?>{
        'name': 'Thiết bị',
        'value': session.deviceSummary,
        'inline': true,
      },
    if (isBug && bug != null) ...<Map<String, Object?>>[
      <String, Object?>{
        'name': 'Loại lỗi / Mức độ',
        'value': '${bug.category.labelVi} · **${bug.severity.labelVi}**',
        'inline': true,
      },
      <String, Object?>{
        'name': 'Màn hình (Route)',
        'value': '`${bug.route}`',
        'inline': true,
      },
    ],
    if (session.caseCode.isNotEmpty || session.suiteName.isNotEmpty)
      <String, Object?>{
        'name': 'Mã TC / Thư mục đích',
        'value':
            '`${session.caseCode.isEmpty ? '-' : session.caseCode}` → `${session.recommendedYamlPath}`',
        'inline': false,
      },
    if (session.expectedResult.isNotEmpty)
      <String, Object?>{
        'name': 'Kết quả kỳ vọng',
        'value': _truncateDiscordText(session.expectedResult, 500),
        'inline': false,
      },
    <String, Object?>{
      'name': 'Tóm tắt phiên',
      'value':
          '${session.steps.length} bước · ${session.missingTestIdCount} thiếu ID · ${session.screenSnapshots.length} Map màn · ${session.apiErrorCount} lỗi API · ${session.payloadViolationCount} lỗi Payload',
      'inline': false,
    },
  ];

  if (bundle.externalIssueUrl.isNotEmpty) {
    fields.add(<String, Object?>{
      'name': 'Jira Ticket',
      'value':
          '[${bundle.externalIssueKey.isEmpty ? bundle.externalIssueUrl : bundle.externalIssueKey}](${bundle.externalIssueUrl})',
      'inline': false,
    });
  }

  if (isBug && bug != null && bug.highlightedFields.isNotEmpty) {
    final String fieldLines = bug.highlightedFields
        .take(6)
        .map(
          (HighlightedFieldModel f) =>
              '• `${f.apiPath}` → `${f.section}.${f.fieldPath}` = `${f.actualValue}`'
              '${f.expectedNote.isNotEmpty ? ' (kỳ vọng: ${f.expectedNote})' : ''}',
        )
        .join('\n');
    fields.add(<String, Object?>{
      'name': 'Trường Data nghi sai',
      'value': _truncateDiscordText(fieldLines, 950),
      'inline': false,
    });
  }

  final List<RecordedApiEntryModel> issueApis = bundle.attachedApis
      .where((RecordedApiEntryModel a) => a.hasAnyIssue)
      .take(5)
      .toList();
  if (issueApis.isNotEmpty) {
    final String apiLines = issueApis
        .map(
          (RecordedApiEntryModel a) =>
              '• `${a.method} ${a.path}` (${a.statusCode}, ${a.durationMs}ms)'
              '${a.errorSummary.isNotEmpty ? ' — ${a.errorSummary}' : ''}',
        )
        .join('\n');
    fields.add(<String, Object?>{
      'name': 'API cảnh báo / lỗi',
      'value': _truncateDiscordText(apiLines, 950),
      'inline': false,
    });
  }
  return fields;
}

String _truncateDiscordText(String s, int maxLen) {
  if (s.length <= maxLen) return s;
  return '${s.substring(0, maxLen - 3)}...';
}
