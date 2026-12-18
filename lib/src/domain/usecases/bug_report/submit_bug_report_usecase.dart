import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../../capture/screen_capture_service.dart';
import '../../../config/autotest_kit_config.dart';
import '../../../models/recorded_api_entry_model.dart';
import '../../../models/recorded_bug_model.dart';
import '../../../models/recorded_session_model.dart';
import '../../../models/report_channel_model.dart';
import '../../../network/autotest_api_inspector.dart';
import '../../../recorder/autotest_action_recorder.dart';
import '../../../recorder/session_artifacts_builder.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../../storage/saved_cases_store.dart';
import '../../repositories/saved_cases_repository.dart';

/// Input parameters for [SubmitBugReportUseCase].
class SubmitBugReportParam {
  const SubmitBugReportParam({
    required this.title,
    required this.category,
    required this.severity,
    required this.description,
    required this.expectedBehavior,
    required this.route,
    required this.deviceSummary,
    required this.includeScreenshot,
    required this.capturedImage,
    required this.strokes,
    required this.selectedApiSeqs,
    required this.highlightedFields,
    required this.channels,
    required this.settings,
    required this.config,
  });

  final String title;
  final BugCategory category;
  final BugSeverity severity;
  final String description;
  final String expectedBehavior;
  final String route;
  final String deviceSummary;
  final bool includeScreenshot;
  final ui.Image? capturedImage;
  final List<AnnotationStroke> strokes;
  final Set<int> selectedApiSeqs;
  final List<HighlightedFieldModel> highlightedFields;
  final List<ReportChannelModel> channels;
  final AutoTestRuntimeSettings settings;
  final AutoTestKitConfig config;
}

/// Single-responsibility UseCase: renders the annotated screenshot, records the
/// bug into the active session, saves the failing replay case on-device, and
/// dispatches the report bundle to local & selected remote channels.
class SubmitBugReportUseCase {
  const SubmitBugReportUseCase({
    required AutoTestActionRecorder recorder,
    required AutoTestApiInspector apiInspector,
    required SavedCasesRepository savedCasesRepository,
    required AutoTestReporterHub reporterHub,
  })  : _recorder = recorder,
        _apiInspector = apiInspector,
        _savedCasesRepository = savedCasesRepository,
        _reporterHub = reporterHub;

  final AutoTestActionRecorder _recorder;
  final AutoTestApiInspector _apiInspector;
  final SavedCasesRepository _savedCasesRepository;
  final AutoTestReporterHub _reporterHub;

  Future<List<AutoTestReportResult>> call(SubmitBugReportParam param) async {
    Uint8List? pngBytes;
    if (param.includeScreenshot && param.capturedImage != null) {
      pngBytes = await AutoTestScreenCapture.renderAnnotatedPng(
        baseImage: param.capturedImage!,
        strokes: param.strokes,
      );
    }

    final List<RecordedApiEntryModel> attachedApis = _apiInspector.entries
        .where((RecordedApiEntryModel a) => param.selectedApiSeqs.contains(a.seq))
        .toList();

    final RecordedBugModel bug = RecordedBugModel(
      title: param.title,
      category: param.category,
      severity: param.severity,
      description: param.description,
      expectedBehavior: param.expectedBehavior,
      route: param.route,
      timestampIso: DateTime.now().toIso8601String(),
      selectedApiSeqs: param.selectedApiSeqs.toList()..sort(),
      highlightedFields: List<HighlightedFieldModel>.unmodifiable(
        param.highlightedFields,
      ),
      flutterErrors: _recorder.flutterErrors,
      hasAnnotatedImage: pngBytes != null && pngBytes.isNotEmpty,
    );

    _recorder.addBugReport(bug);

    final RecordedSessionModel session = _recorder.buildSession(
      sessionName: param.title,
      testerName: param.settings.testerName,
      deviceSummary: param.deviceSummary,
      notes: param.description,
      expectedResult: param.expectedBehavior,
    );
    if (session.steps.isNotEmpty) {
      await _savedCasesRepository.upsert(
        SavedTestCaseModel.fromSession(
          session,
          initialStatus: SavedCaseStatus.failed,
          note: param.description,
        ),
      );
    }

    final String draftYaml = _recorder.buildDraftYaml(
      appId: param.config.appId,
      apis: attachedApis,
    );
    final String screenMapsJson =
        SessionArtifactsBuilder.buildScreenMapsJson(session);

    final AutoTestReportBundle bundle = AutoTestReportBundle(
      kind: AutoTestReportKind.bugReport,
      session: session,
      draftYaml: draftYaml,
      screenMapsJson: screenMapsJson,
      settings: param.settings,
      bug: bug,
      annotatedScreenshotPng: pngBytes,
      attachedApis: attachedApis,
    );

    return _reporterHub.dispatchToChannels(
      bundle: bundle,
      channels: param.channels,
      sendLocal: true,
    );
  }
}
