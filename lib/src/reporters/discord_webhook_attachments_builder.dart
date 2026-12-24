part of 'discord_webhook_reporter.dart';

List<_MultipartAttachment> _buildBundleAttachments({
  required AutoTestReportBundle bundle,
  required RecordedSessionModel session,
  required Map<String, Object?> embed,
}) {
  final List<_MultipartAttachment> attachments = <_MultipartAttachment>[];
  if (bundle.annotatedScreenshotPng != null &&
      bundle.annotatedScreenshotPng!.isNotEmpty) {
    embed['image'] = <String, Object?>{
      'url': 'attachment://bug_annotated.png',
    };
    attachments.add(
      _MultipartAttachment(
        filename: 'bug_annotated.png',
        contentType: 'image/png',
        bytes: bundle.annotatedScreenshotPng!,
      ),
    );
  }

  final String stem = session.fileStem;
  const JsonEncoder pretty = JsonEncoder.withIndent('  ');
  if (bundle.excelStepsCsv.isNotEmpty) {
    attachments.add(
      _MultipartAttachment(
        filename: '${stem}_steps.csv',
        contentType: 'text/csv; charset=utf-8',
        bytes: Uint8List.fromList(utf8.encode(bundle.excelStepsCsv)),
      ),
    );
  }
  if (bundle.aiPromptMarkdown.isNotEmpty) {
    attachments.add(
      _MultipartAttachment(
        filename: '${stem}_ai_prompt.md',
        contentType: 'text/markdown; charset=utf-8',
        bytes: Uint8List.fromList(utf8.encode(bundle.aiPromptMarkdown)),
      ),
    );
  }
  attachments.add(
    _MultipartAttachment(
      filename: '${stem}_session.json',
      contentType: 'application/json',
      bytes: Uint8List.fromList(utf8.encode(pretty.convert(session.toJson()))),
    ),
  );
  attachments.add(
    _MultipartAttachment(
      filename: '${stem}_draft.yaml',
      contentType: 'text/yaml',
      bytes: Uint8List.fromList(utf8.encode(bundle.draftYaml)),
    ),
  );
  if (bundle.screenMapsJson.isNotEmpty) {
    attachments.add(
      _MultipartAttachment(
        filename: '${stem}_screen_maps.json',
        contentType: 'application/json',
        bytes: Uint8List.fromList(utf8.encode(bundle.screenMapsJson)),
      ),
    );
  }

  final List<RecordedApiEntryModel> apisToAttach =
      bundle.attachedApis.isNotEmpty ? bundle.attachedApis : session.apiEntries;
  if (apisToAttach.isNotEmpty) {
    final String apiTrace = pretty.convert(<String, Object?>{
      'count': apisToAttach.length,
      'entries':
          apisToAttach.map((RecordedApiEntryModel a) => a.toJson()).toList(),
    });
    attachments.add(
      _MultipartAttachment(
        filename: 'api_trace.json',
        contentType: 'application/json',
        bytes: Uint8List.fromList(utf8.encode(apiTrace)),
      ),
    );
  }
  return attachments;
}
