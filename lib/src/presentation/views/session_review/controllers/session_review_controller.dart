import 'package:flutter/widgets.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';

/// Presentation controller (Clean Architecture) for `SessionReviewPage`.
///
/// Owns all form controllers, UI state & delegates session persistence +
/// artifact dispatch to [ExportSessionUseCase]. Contains zero `BuildContext`.
class SessionReviewController extends ChangeNotifier {
  SessionReviewController({
    required AutoTestActionRecorder recorder,
    required ExportSessionUseCase exportUseCase,
    required AutoTestKitConfig Function() readConfig,
    required AutoTestRuntimeSettings Function() readSettings,
    required Future<void> Function(AutoTestRuntimeSettings) saveSettings,
    required String deviceSummary,
  })  : _recorder = recorder,
        _exportUseCase = exportUseCase,
        _readConfig = readConfig,
        _readSettings = readSettings,
        _saveSettings = saveSettings,
        _deviceSummary = deviceSummary {
    final String module = _recorder.draftGroupName.isNotEmpty
        ? _recorder.draftGroupName.split('/').first
        : inferModuleFromSteps();
    final DateTime now = DateTime.now();
    final String shortSeq =
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    suiteController = TextEditingController(text: module);
    codeController = TextEditingController(
      text: _recorder.draftParentCaseCode.isNotEmpty
          ? '${_recorder.draftParentCaseCode}_V$shortSeq'
          : 'TC_${module.toUpperCase()}_$shortSeq',
    );
    nameController = TextEditingController(
      text: _recorder.draftTitle.isNotEmpty
          ? _recorder.draftTitle
          : 'Hành trình $module ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} (${steps.length} bước)',
    );
    if (_recorder.draftExpected.isNotEmpty) {
      expectedController.text = _recorder.draftExpected;
    }
    _syncDefaultChannels();
  }

  /// Default DI factory wired to [AutoTestKit] singletons.
  factory SessionReviewController.fromKit({required String deviceSummary}) {
    return SessionReviewController(
      recorder: AutoTestKit.recorder,
      exportUseCase: ExportSessionUseCase(
        recorder: AutoTestKit.recorder,
        savedCasesRepository: AutoTestKit.savedCasesRepository,
        reporterHub: AutoTestKit.reporterHub,
        apiInspector: AutoTestKit.apiInspector,
        baselineScreenMapStore: AutoTestKit.baselineMaps,
      ),
      readConfig: () => AutoTestKit.config,
      readSettings: () => AutoTestKit.settings,
      saveSettings: AutoTestKit.saveSettings,
      deviceSummary: deviceSummary,
    );
  }

  final AutoTestActionRecorder _recorder;
  final ExportSessionUseCase _exportUseCase;
  final AutoTestKitConfig Function() _readConfig;
  final AutoTestRuntimeSettings Function() _readSettings;
  final Future<void> Function(AutoTestRuntimeSettings) _saveSettings;
  final String _deviceSummary;

  late final TextEditingController codeController;
  late final TextEditingController suiteController;
  late final TextEditingController nameController;
  final TextEditingController expectedController = TextEditingController();
  final TextEditingController notesController = TextEditingController();

  bool _isBaseline = false;
  bool _showAdvanced = false;
  Set<String> _selectedChannelIds = <String>{};
  final Set<int> _selectedStepIndices = <int>{};
  bool _submitting = false;
  String _warningNotice = '';
  List<AutoTestReportResult> _results = const <AutoTestReportResult>[];

  bool get isBaseline => _isBaseline;
  bool get showAdvanced => _showAdvanced;
  Set<String> get selectedChannelIds =>
      Set<String>.unmodifiable(_selectedChannelIds);
  Set<int> get selectedStepIndices =>
      Set<int>.unmodifiable(_selectedStepIndices);
  bool get submitting => _submitting;
  String get warningNotice => _warningNotice;
  List<AutoTestReportResult> get results =>
      List<AutoTestReportResult>.unmodifiable(_results);

  List<RecordedStepModel> get steps => _recorder.steps;
  int get screenMapCount => _recorder.screenSnapshots.length;
  String get testerName => _readSettings().testerName;
  List<ReportChannelModel> get availableChannels =>
      _readSettings().effectiveChannels;

  int get keyedStepCount => steps
      .where((RecordedStepModel s) => s.expectsWidgetKey && s.hasKey)
      .length;

  int get missingKeyStepCount => steps
      .where((RecordedStepModel s) => s.expectsWidgetKey && !s.hasKey)
      .length;

  int get assertStepCount => steps
      .where((RecordedStepModel s) => s.actionType == RecordedActionType.assertPin)
      .length;

  String get previewYamlPath {
    final AutoTestKitConfig config = _readConfig();
    return RecordedSessionModel(
      caseCode: codeController.text.trim(),
      suiteName: suiteController.text.trim(),
      sessionName: nameController.text.trim(),
      appId: config.appId,
      appName: config.appName,
      environment: config.environment,
      startedAtIso: '',
      endedAtIso: '',
    ).recommendedYamlPath;
  }

  String inferModuleFromSteps() {
    for (int i = steps.length - 1; i >= 0; i--) {
      final String r = steps[i].route.trim();
      if (r.isEmpty || r == '/') continue;
      final List<String> segs = r
          .replaceAll('/~', '')
          .split('/')
          .where((String s) => s.trim().isNotEmpty)
          .toList();
      if (segs.isNotEmpty) {
        final String clean = segs.first
            .toLowerCase()
            .replaceAll(RegExp(r'^app_'), '')
            .replaceAll(RegExp(r'[^a-z0-9_]+'), '');
        if (clean.isNotEmpty) return clean;
      }
    }
    return 'recorded';
  }

  void applyQuickExpected(String value) {
    expectedController.text = value;
    notifyListeners();
  }

  void onMetadataEdited() => notifyListeners();

  void setBaseline(bool value) {
    if (_isBaseline == value) return;
    _isBaseline = value;
    notifyListeners();
  }

  void toggleAdvanced() {
    _showAdvanced = !_showAdvanced;
    notifyListeners();
  }

  void setWarningNotice(String message) {
    _warningNotice = message;
    notifyListeners();
  }

  void setSelectedChannelIds(Set<String> next) {
    _selectedChannelIds = Set<String>.from(next);
    if (_selectedChannelIds.isNotEmpty) _warningNotice = '';
    notifyListeners();
  }

  void toggleStepSelection(int index) {
    if (!_selectedStepIndices.add(index)) {
      _selectedStepIndices.remove(index);
    }
    notifyListeners();
  }

  void toggleSelectAllSteps() {
    if (_selectedStepIndices.length == steps.length) {
      _selectedStepIndices.clear();
    } else {
      _selectedStepIndices
        ..clear()
        ..addAll(List<int>.generate(steps.length, (int i) => i));
    }
    notifyListeners();
  }

  void markApiErrorExpected(int index) {
    _recorder.markApiErrorExpected(index);
    _selectedStepIndices.clear();
    notifyListeners();
  }

  void deleteSteps(Set<int> indices) {
    _recorder.removeStepsAt(indices);
    _selectedStepIndices.clear();
    notifyListeners();
  }

  Future<void> addConnectedChannel(ReportChannelModel channel) async {
    final AutoTestRuntimeSettings current = _readSettings();
    final List<ReportChannelModel> nextList =
        List<ReportChannelModel>.from(current.effectiveChannels)..add(channel);
    await _saveSettings(
      AutoTestRuntimeSettings(
        testerName: current.testerName,
        channels: List<ReportChannelModel>.unmodifiable(nextList),
      ),
    );
    _selectedChannelIds.add(channel.id);
    _warningNotice = '';
    notifyListeners();
  }

  List<ReportChannelModel> resolveSelectedChannels({
    required bool sendToRemoteChannels,
  }) {
    if (!sendToRemoteChannels) return const <ReportChannelModel>[];
    return availableChannels
        .where((ReportChannelModel c) => _selectedChannelIds.contains(c.id))
        .toList();
  }

  Future<List<AutoTestReportResult>> export({
    required bool sendToRemoteChannels,
  }) async {
    final List<ReportChannelModel> chosen = resolveSelectedChannels(
      sendToRemoteChannels: sendToRemoteChannels,
    );
    _submitting = true;
    _warningNotice = '';
    _results = const <AutoTestReportResult>[];
    notifyListeners();

    try {
      final AutoTestRuntimeSettings settings = _readSettings();
      final List<AutoTestReportResult> res = await _exportUseCase(
        ExportSessionParam(
          caseCode: codeController.text.trim(),
          suiteName: suiteController.text.trim(),
          expectedResult: expectedController.text.trim(),
          sessionName: nameController.text.trim(),
          testerName: settings.testerName,
          deviceSummary: _deviceSummary,
          notes: notesController.text.trim(),
          isBaseline: _isBaseline,
          channels: chosen,
          settings: settings,
          config: _readConfig(),
        ),
      );

      if (sendToRemoteChannels && _selectedChannelIds.isNotEmpty) {
        final List<ReportChannelModel> updatedChannels = settings
            .effectiveChannels
            .map(
              (ReportChannelModel c) => c.copyWith(
                enabledByDefault: _selectedChannelIds.contains(c.id),
              ),
            )
            .toList();
        await _saveSettings(
          AutoTestRuntimeSettings(
            testerName: settings.testerName,
            channels: List<ReportChannelModel>.unmodifiable(updatedChannels),
          ),
        );
      }

      _results = res;
      return res;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }

  void _syncDefaultChannels() {
    final String mod = inferModuleFromSteps();
    final List<ReportChannelModel> nonJira = availableChannels
        .where(
          (ReportChannelModel c) =>
              c.kind != ReportChannelKind.jiraAutomation &&
              c.kind != ReportChannelKind.jiraRest,
        )
        .toList();
    final List<ReportChannelModel> routed = nonJira
        .where((ReportChannelModel c) => c.matchesRoute(mod))
        .toList();
    if (routed.isNotEmpty) {
      _selectedChannelIds =
          routed.map((ReportChannelModel c) => c.id).toSet();
      return;
    }
    _selectedChannelIds = nonJira
        .where((ReportChannelModel c) => c.enabledByDefault)
        .map((ReportChannelModel c) => c.id)
        .toSet();
  }

  @override
  void dispose() {
    codeController.dispose();
    suiteController.dispose();
    nameController.dispose();
    expectedController.dispose();
    notesController.dispose();
    super.dispose();
  }
}
