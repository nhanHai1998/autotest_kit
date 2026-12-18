import '../../../config/autotest_kit_config.dart';
import '../../../models/recorded_session_model.dart';
import '../../../models/report_channel_model.dart';
import '../../../recorder/autotest_action_recorder.dart';
import '../../../recorder/session_artifacts_builder.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../../storage/saved_cases_store.dart';
import '../../../network/autotest_api_inspector.dart';
import '../../repositories/saved_cases_repository.dart';

/// Input parameters for [ExportSessionUseCase].
class ExportSessionParam {
  const ExportSessionParam({
    required this.caseCode,
    required this.suiteName,
    required this.expectedResult,
    required this.sessionName,
    required this.testerName,
    required this.deviceSummary,
    required this.notes,
    required this.isBaseline,
    required this.channels,
    required this.settings,
    required this.config,
  });

  final String caseCode;
  final String suiteName;
  final String expectedResult;
  final String sessionName;
  final String testerName;
  final String deviceSummary;
  final String notes;
  final bool isBaseline;
  final List<ReportChannelModel> channels;
  final AutoTestRuntimeSettings settings;
  final AutoTestKitConfig config;
}

/// Single-responsibility UseCase: builds a recorded session, persists it into
/// the on-device [SavedCasesRepository], compiles all artifacts (YAML, Excel
/// CSV, AI Prompt, Screen Maps), and dispatches to local & remote channels.
class ExportSessionUseCase {
  const ExportSessionUseCase({
    required AutoTestActionRecorder recorder,
    required SavedCasesRepository savedCasesRepository,
    required AutoTestReporterHub reporterHub,
    required AutoTestApiInspector apiInspector,
  })  : _recorder = recorder,
        _savedCasesRepository = savedCasesRepository,
        _reporterHub = reporterHub,
        _apiInspector = apiInspector;

  final AutoTestActionRecorder _recorder;
  final SavedCasesRepository _savedCasesRepository;
  final AutoTestReporterHub _reporterHub;
  final AutoTestApiInspector _apiInspector;

  Future<List<AutoTestReportResult>> call(ExportSessionParam param) async {
    final RecordedSessionModel session = _recorder.buildSession(
      caseCode: param.caseCode,
      suiteName: param.suiteName,
      expectedResult: param.expectedResult,
      sessionName: param.sessionName,
      testerName: param.testerName,
      deviceSummary: param.deviceSummary,
      notes: param.notes,
      isBaseline: param.isBaseline,
    );

    if (session.steps.isNotEmpty) {
      await _savedCasesRepository.upsert(
        SavedTestCaseModel.fromSession(
          session,
          initialStatus: param.isBaseline
              ? SavedCaseStatus.passed
              : (session.bugs.isNotEmpty
                  ? SavedCaseStatus.failed
                  : SavedCaseStatus.untested),
        ),
      );
    }

    final String draftYaml = _recorder.buildDraftYaml(
      appId: param.config.appId,
    );
    final String excelCsv = SessionArtifactsBuilder.buildExcelCsv(session);
    final String aiPrompt = SessionArtifactsBuilder.buildAiPrompt(session);
    final String screenMapsJson =
        SessionArtifactsBuilder.buildScreenMapsJson(session);

    final AutoTestReportBundle bundle = AutoTestReportBundle(
      kind: AutoTestReportKind.recordedFlow,
      session: session,
      draftYaml: draftYaml,
      excelStepsCsv: excelCsv,
      aiPromptMarkdown: aiPrompt,
      screenMapsJson: screenMapsJson,
      settings: param.settings,
      attachedApis: _apiInspector.recentRelevantEntries(),
    );

    return _reporterHub.dispatchToChannels(
      bundle: bundle,
      channels: param.channels,
      sendLocal: true,
    );
  }
}
