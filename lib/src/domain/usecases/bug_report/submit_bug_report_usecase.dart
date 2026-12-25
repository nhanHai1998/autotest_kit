import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/domain/repositories/saved_cases_repository.dart';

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
    this.selectedSteps,
    this.safeAreaOverlay,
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

  /// Optional subset of recorded steps ticked by the tester in the Bug
  /// Reporter. When `null`, all steps in the active recorder session are used.
  final List<RecordedStepModel>? selectedSteps;

  /// Optional system SafeArea (Status Bar / Nav Bar) overlay to composite onto
  /// the exported PNG when enabled by QA/Dev.
  final SafeAreaOverlaySpec? safeAreaOverlay;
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
        safeAreaOverlay: param.safeAreaOverlay,
      );
    }

    final List<RecordedApiEntryModel> attachedApis = _apiInspector.entries
        .where(
            (RecordedApiEntryModel a) => param.selectedApiSeqs.contains(a.seq))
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

    final RecordedSessionModel fullSession = _recorder.buildSession(
      sessionName: param.title,
      testerName: param.settings.testerName,
      deviceSummary: param.deviceSummary,
      notes: param.description,
      expectedResult: param.expectedBehavior,
    );
    final List<RecordedStepModel>? chosenSteps = param.selectedSteps;
    final RecordedSessionModel session = chosenSteps == null
        ? fullSession
        : RecordedSessionModel(
            sessionName: fullSession.sessionName,
            caseCode: fullSession.caseCode,
            suiteName: fullSession.suiteName,
            expectedResult: fullSession.expectedResult,
            isBaseline: fullSession.isBaseline,
            appId: fullSession.appId,
            appName: fullSession.appName,
            environment: fullSession.environment,
            appVersion: fullSession.appVersion,
            testerName: fullSession.testerName,
            deviceSummary: fullSession.deviceSummary,
            startedAtIso: fullSession.startedAtIso,
            endedAtIso: fullSession.endedAtIso,
            metadata: fullSession.metadata,
            steps: List<RecordedStepModel>.generate(
              chosenSteps.length,
              (int i) => chosenSteps[i].copyWith(stepIndex: i + 1),
            ),
            bugs: fullSession.bugs,
            apiEntries: fullSession.apiEntries,
            flutterErrors: fullSession.flutterErrors,
            screenSnapshots: fullSession.screenSnapshots,
            notes: fullSession.notes,
          );
    if (session.steps.isNotEmpty) {
      await _savedCasesRepository.upsert(
        SavedTestCaseModel.fromSession(
          session,
          initialStatus: SavedCaseStatus.failed,
          note: param.description,
          taskKey: param.config.defaultTaskKey,
          existing: _savedCasesRepository.getAll(),
        ),
      );
    }

    final String draftYaml = chosenSteps == null
        ? _recorder.buildDraftYaml(
            appId: param.config.appId,
            apis: attachedApis,
          )
        : DraftYamlBuilder.build(
            appId: param.config.appId,
            steps: session.steps,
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
