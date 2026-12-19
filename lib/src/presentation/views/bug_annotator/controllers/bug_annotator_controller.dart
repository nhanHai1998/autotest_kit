import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color, Offset;

import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/network/network_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';

/// Presentation controller (Clean Architecture) for `BugAnnotatorPage`.
///
/// Owns canvas strokes, form classification state, API attachments, and
/// delegates bug report submission to [SubmitBugReportUseCase]. Zero `BuildContext`.
class BugAnnotatorController extends ChangeNotifier {
  BugAnnotatorController({
    required AutoTestActionRecorder recorder,
    required AutoTestApiInspector apiInspector,
    required SubmitBugReportUseCase submitUseCase,
    required AutoTestKitConfig Function() readConfig,
    required AutoTestRuntimeSettings Function() readSettings,
    required Future<void> Function(AutoTestRuntimeSettings) saveSettings,
    required this.route,
    required this.deviceSummary,
    required this.capturedImage,
    Set<int> initialSelectedApiSeqs = const <int>{},
    List<HighlightedFieldModel> initialHighlightedFields =
        const <HighlightedFieldModel>[],
    BugCategory? initialCategory,
    BugSeverity? initialSeverity,
    int initialStep = 0,
  })  : _recorder = recorder,
        _apiInspector = apiInspector,
        _submitUseCase = submitUseCase,
        _readConfig = readConfig,
        _readSettings = readSettings,
        _saveSettings = saveSettings {
    _includeScreenshot = capturedImage != null;
    _step = capturedImage == null ? 1 : initialStep.clamp(0, 1);
    if (initialSeverity != null) _severity = initialSeverity;
    _bootstrapAttachments(
      initialSelectedApiSeqs: initialSelectedApiSeqs,
      initialHighlightedFields: initialHighlightedFields,
      initialCategory: initialCategory,
    );
    _syncDefaultChannels();
  }

  final AutoTestActionRecorder _recorder;
  final AutoTestApiInspector _apiInspector;
  final SubmitBugReportUseCase _submitUseCase;
  final AutoTestKitConfig Function() _readConfig;
  final AutoTestRuntimeSettings Function() _readSettings;
  final Future<void> Function(AutoTestRuntimeSettings) _saveSettings;

  final String route;
  final String deviceSummary;
  final ui.Image? capturedImage;

  final List<AnnotationStroke> _strokes = <AnnotationStroke>[];
  AnnotationStroke? _activeStroke;
  AnnotationTool _tool = AnnotationTool.rectangle;
  Color _color = const Color(0xFFDC2626);
  bool _includeScreenshot = true;
  int _step = 0;

  BugCategory _category = BugCategory.uiLayout;
  BugSeverity _severity = BugSeverity.high;
  Set<int> _selectedApiSeqs = <int>{};
  List<HighlightedFieldModel> _highlightedFields = <HighlightedFieldModel>[];
  Set<String> _selectedChannelIds = <String>{};

  bool _submitting = false;
  String _warningNotice = '';
  List<AutoTestReportResult> _results = const <AutoTestReportResult>[];
  String _suggestedInitialTitle = '';

  List<AnnotationStroke> get strokes =>
      List<AnnotationStroke>.unmodifiable(_strokes);
  AnnotationStroke? get activeStroke => _activeStroke;
  AnnotationTool get tool => _tool;
  Color get color => _color;
  bool get includeScreenshot => _includeScreenshot;
  int get step => _step;
  BugCategory get category => _category;
  BugSeverity get severity => _severity;
  Set<int> get selectedApiSeqs => Set<int>.unmodifiable(_selectedApiSeqs);
  List<HighlightedFieldModel> get highlightedFields =>
      List<HighlightedFieldModel>.unmodifiable(_highlightedFields);
  Set<String> get selectedChannelIds =>
      Set<String>.unmodifiable(_selectedChannelIds);
  bool get submitting => _submitting;
  String get warningNotice => _warningNotice;
  List<AutoTestReportResult> get results =>
      List<AutoTestReportResult>.unmodifiable(_results);
  String get suggestedInitialTitle => _suggestedInitialTitle;

  int get recordedStepCount => _recorder.steps.length;
  int get flutterErrorCount => _recorder.flutterErrors.length;
  bool get isRecording => _recorder.isRecording.value;
  String get appName => _readConfig().appName;
  List<ReportChannelModel> get availableChannels =>
      _readSettings().effectiveChannels;
  List<ReportChannelModel> get chosenChannels => availableChannels
      .where((ReportChannelModel c) => _selectedChannelIds.contains(c.id))
      .toList();

  void selectTool(AnnotationTool next) {
    _tool = next;
    notifyListeners();
  }

  void selectColor(Color next) {
    _color = next;
    notifyListeners();
  }

  void startStroke(Offset norm) {
    _activeStroke = AnnotationStroke(
      tool: _tool,
      points: <Offset>[norm],
      color: _color,
    );
    notifyListeners();
  }

  void updateStroke(Offset norm) {
    final AnnotationStroke? active = _activeStroke;
    if (active == null) return;
    final List<Offset> pts = _tool == AnnotationTool.freehand
        ? <Offset>[...active.points, norm]
        : <Offset>[active.points.first, norm];
    _activeStroke = AnnotationStroke(
      tool: active.tool,
      points: pts,
      color: active.color,
    );
    notifyListeners();
  }

  void endStroke() {
    final AnnotationStroke? active = _activeStroke;
    if (active == null) return;
    _strokes.add(active);
    _activeStroke = null;
    notifyListeners();
  }

  void undoStroke() {
    if (_strokes.isEmpty) return;
    _strokes.removeLast();
    notifyListeners();
  }

  void clearStrokes() {
    _strokes.clear();
    notifyListeners();
  }

  void goToCanvasStep() {
    _step = 0;
    notifyListeners();
  }

  void proceedToForm({required bool includeScreenshot}) {
    _includeScreenshot = includeScreenshot;
    _step = 1;
    notifyListeners();
  }

  void setCategory(BugCategory next) {
    _category = next;
    notifyListeners();
  }

  void setSeverity(BugSeverity next) {
    _severity = next;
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

  void applyPickedApis({
    required Set<int> selectedSeqs,
    required List<HighlightedFieldModel> highlightedFields,
  }) {
    _selectedApiSeqs = Set<int>.from(selectedSeqs);
    _highlightedFields = List<HighlightedFieldModel>.from(highlightedFields);
    if (_highlightedFields.isNotEmpty && _category == BugCategory.uiLayout) {
      _category = BugCategory.wrongApiPayload;
    }
    notifyListeners();
  }

  void removeHighlightedField(HighlightedFieldModel target) {
    _highlightedFields = _highlightedFields
        .where((HighlightedFieldModel x) => x != target)
        .toList();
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

  Future<List<AutoTestReportResult>> submit({
    required String rawTitle,
    required String description,
    required String expectedBehavior,
    required bool allowLocalOnly,
  }) async {
    final String title = rawTitle.trim().isNotEmpty
        ? rawTitle.trim()
        : '${_category.labelVi} tại $route';
    final List<ReportChannelModel> targetChannels =
        allowLocalOnly ? const <ReportChannelModel>[] : chosenChannels;

    _submitting = true;
    _warningNotice = '';
    _results = const <AutoTestReportResult>[];
    notifyListeners();

    try {
      final AutoTestRuntimeSettings settings = _readSettings();
      final List<AutoTestReportResult> res = await _submitUseCase(
        SubmitBugReportParam(
          title: title,
          category: _category,
          severity: _severity,
          description: description.trim(),
          expectedBehavior: expectedBehavior.trim(),
          route: route,
          deviceSummary: deviceSummary,
          includeScreenshot: _includeScreenshot,
          capturedImage: capturedImage,
          strokes: List<AnnotationStroke>.unmodifiable(_strokes),
          selectedApiSeqs: _selectedApiSeqs,
          highlightedFields: _highlightedFields,
          channels: targetChannels,
          settings: settings,
          config: _readConfig(),
        ),
      );

      final bool allRemoteOk = res
          .where((AutoTestReportResult r) => r.reporterId != 'local')
          .every((AutoTestReportResult r) => r.success);
      if (res.any((AutoTestReportResult r) => r.success) && allRemoteOk) {
        _apiInspector.clearPinnedBugs();
        if (_selectedChannelIds.isNotEmpty) {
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
      }
      _results = res;
      return res;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }

  void _bootstrapAttachments({
    required Set<int> initialSelectedApiSeqs,
    required List<HighlightedFieldModel> initialHighlightedFields,
    required BugCategory? initialCategory,
  }) {
    final List<RecordedApiEntryModel> relevant =
        _apiInspector.recentRelevantEntries();
    _selectedApiSeqs = <int>{
      ...relevant
          .where((RecordedApiEntryModel a) => a.hasAnyIssue)
          .map((RecordedApiEntryModel a) => a.seq),
      ..._apiInspector.pinnedApiSeqs.value,
      ...initialSelectedApiSeqs,
    };

    final List<HighlightedFieldModel> autoFields = <HighlightedFieldModel>[
      ...initialHighlightedFields,
    ];
    for (final HighlightedFieldModel h in _apiInspector.pinnedFields.value) {
      final bool exists = autoFields.any(
        (HighlightedFieldModel x) =>
            x.apiSeq == h.apiSeq &&
            x.section == h.section &&
            x.fieldPath == h.fieldPath,
      );
      if (!exists) autoFields.add(h);
    }
    for (final RecordedApiEntryModel api in relevant) {
      for (final PayloadViolationModel v in api.payloadViolations) {
        final bool alreadyAdded = autoFields.any(
          (HighlightedFieldModel h) =>
              h.apiSeq == api.seq && h.fieldPath == v.fieldPath,
        );
        if (!alreadyAdded) {
          autoFields.add(
            HighlightedFieldModel(
              apiSeq: api.seq,
              apiPath: api.path,
              section: 'request',
              fieldPath: v.fieldPath,
              actualValue: v.actualValue,
              expectedNote:
                  v.expectedValue.isNotEmpty ? v.expectedValue : v.message,
            ),
          );
        }
      }
    }
    _highlightedFields = autoFields;

    final bool openedFromApi = initialSelectedApiSeqs.isNotEmpty ||
        initialHighlightedFields.isNotEmpty ||
        _apiInspector.pinnedFields.value.isNotEmpty;

    if (initialCategory != null) {
      _category = initialCategory;
    } else if (openedFromApi && autoFields.isNotEmpty) {
      _category = BugCategory.wrongApiPayload;
      if (initialHighlightedFields.isNotEmpty) {
        final HighlightedFieldModel first = initialHighlightedFields.first;
        _suggestedInitialTitle =
            'Sai dữ liệu ${first.section}.${first.fieldPath} (${first.apiPath})';
      }
    } else if (openedFromApi && _selectedApiSeqs.isNotEmpty) {
      _category = BugCategory.apiServerError;
    } else {
      _category = BugCategory.uiLayout;
    }
  }

  void _syncDefaultChannels() {
    final List<ReportChannelModel> routed = availableChannels
        .where((ReportChannelModel c) => c.matchesRoute(route))
        .toList();
    if (routed.isNotEmpty) {
      _selectedChannelIds =
          routed.map((ReportChannelModel c) => c.id).toSet();
      return;
    }
    _selectedChannelIds = availableChannels
        .where((ReportChannelModel c) => c.enabledByDefault)
        .map((ReportChannelModel c) => c.id)
        .toSet();
  }
}
