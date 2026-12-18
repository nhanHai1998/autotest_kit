import 'package:flutter/foundation.dart';

import '../../../../config/autotest_kit_config.dart';
import '../../../../domain/usecases/session_review/export_session_usecase.dart';
import '../../../../models/recorded_session_model.dart';
import '../../../../models/recorded_step_model.dart';
import '../../../../models/report_channel_model.dart';
import '../../../../recorder/autotest_action_recorder.dart';
import '../../../../reporters/autotest_reporter.dart';

/// Presentation controller (Clean Architecture) for `SessionReviewPage`.
///
/// Owns all UI state & delegates session persistence + artifact dispatch to
/// [ExportSessionUseCase]. Contains zero `BuildContext` / widget imports.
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
    _syncDefaultChannels();
  }

  final AutoTestActionRecorder _recorder;
  final ExportSessionUseCase _exportUseCase;
  final AutoTestKitConfig Function() _readConfig;
  final AutoTestRuntimeSettings Function() _readSettings;
  final Future<void> Function(AutoTestRuntimeSettings) _saveSettings;
  final String _deviceSummary;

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

  String previewYamlPath({
    required String caseCode,
    required String suiteName,
    required String sessionName,
  }) {
    final AutoTestKitConfig config = _readConfig();
    final RecordedSessionModel preview = RecordedSessionModel(
      caseCode: caseCode.trim(),
      suiteName: suiteName.trim(),
      sessionName: sessionName.trim(),
      appId: config.appId,
      appName: config.appName,
      environment: config.environment,
      startedAtIso: '',
      endedAtIso: '',
    );
    return preview.recommendedYamlPath;
  }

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
    required String caseCode,
    required String suiteName,
    required String expectedResult,
    required String sessionName,
    required String notes,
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
          caseCode: caseCode.trim(),
          suiteName: suiteName.trim(),
          expectedResult: expectedResult.trim(),
          sessionName: sessionName.trim(),
          testerName: settings.testerName,
          deviceSummary: _deviceSummary,
          notes: notes.trim(),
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
    _selectedChannelIds = availableChannels
        .where(
          (ReportChannelModel c) =>
              c.enabledByDefault &&
              c.kind != ReportChannelKind.jiraAutomation &&
              c.kind != ReportChannelKind.jiraRest,
        )
        .map((ReportChannelModel c) => c.id)
        .toSet();
  }
}
