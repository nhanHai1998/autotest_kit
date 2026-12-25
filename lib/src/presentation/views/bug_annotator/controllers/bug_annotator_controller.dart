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

part 'bug_annotator_controller_actions.dart';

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
    BugReportDraftModel? initialDraft,
    this.safeAreaOverlay,
  })  : _recorder = recorder,
        _apiInspector = apiInspector,
        _submitUseCase = submitUseCase,
        _readConfig = readConfig,
        _readSettings = readSettings,
        _saveSettings = saveSettings {
    _includeScreenshot = initialDraft?.includeScreenshot ?? (capturedImage != null);
    _step = capturedImage == null
        ? 1
        : (initialDraft?.step ?? initialStep).clamp(0, 1);
    if (initialDraft != null) {
      _category = initialDraft.category;
      _severity = initialDraft.severity;
      _strokes.addAll(initialDraft.strokes);
    }
    if (initialSeverity != null) _severity = initialSeverity;
    _bootstrapAttachments(
      initialSelectedApiSeqs: <int>{
        ...initialSelectedApiSeqs,
        if (initialDraft != null) ...initialDraft.selectedApiSeqs,
      },
      initialHighlightedFields: <HighlightedFieldModel>[
        ...initialHighlightedFields,
        if (initialDraft != null) ...initialDraft.highlightedFields,
      ],
      initialCategory: initialCategory ?? initialDraft?.category,
    );
    _selectedStepIndices = Set<int>.from(
      List<int>.generate(_recorder.steps.length, (int i) => i),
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
  final SafeAreaOverlaySpec? safeAreaOverlay;

  final List<AnnotationStroke> _strokes = <AnnotationStroke>[];
  AnnotationStroke? _activeStroke;
  AnnotationTool _tool = AnnotationTool.freehand;
  Color _color = const Color(0xFFDC2626);
  bool _includeScreenshot = true;
  bool _showSafeAreaOverlay = false;
  int _step = 0;

  BugCategory _category = BugCategory.uiLayout;
  BugSeverity _severity = BugSeverity.high;
  Set<int> _selectedApiSeqs = <int>{};
  Set<int> _selectedStepIndices = <int>{};
  List<HighlightedFieldModel> _highlightedFields = <HighlightedFieldModel>[];
  Set<String> _selectedChannelIds = <String>{};

  bool _submitting = false;
  String _warningNotice = '';
  List<AutoTestReportResult> _results = const <AutoTestReportResult>[];
  String _suggestedInitialTitle = '';

  void _notify() => notifyListeners();

  List<AnnotationStroke> get strokes =>
      List<AnnotationStroke>.unmodifiable(_strokes);
  AnnotationStroke? get activeStroke => _activeStroke;
  AnnotationTool get tool => _tool;
  Color get color => _color;
  bool get includeScreenshot => _includeScreenshot;
  bool get showSafeAreaOverlay => _showSafeAreaOverlay;
  SafeAreaOverlaySpec? get activeSafeAreaOverlay =>
      _showSafeAreaOverlay ? safeAreaOverlay : null;
  int get step => _step;
  BugCategory get category => _category;
  BugSeverity get severity => _severity;
  Set<int> get selectedApiSeqs => Set<int>.unmodifiable(_selectedApiSeqs);
  List<HighlightedFieldModel> get highlightedFields =>
      List<HighlightedFieldModel>.unmodifiable(_highlightedFields);
  Set<String> get selectedChannelIds =>
      Set<String>.unmodifiable(_selectedChannelIds);
  bool get submitting => _submitting;
  bool get hasSubmittedSuccessfully =>
      _results.any((AutoTestReportResult r) => r.success);
  String get warningNotice => _warningNotice;
  List<AutoTestReportResult> get results =>
      List<AutoTestReportResult>.unmodifiable(_results);
  String get suggestedInitialTitle => _suggestedInitialTitle;

  List<RecordedStepModel> get recordedSteps => _recorder.steps;
  Set<int> get selectedStepIndices =>
      Set<int>.unmodifiable(_selectedStepIndices);
  int get recordedStepCount => _selectedStepIndices.length;
  int get flutterErrorCount => _recorder.flutterErrors.length;
  bool get isRecording => _recorder.isRecording.value;
  bool get hasPickedChannel => _readSettings().hasPickedChannel;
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

  void addTextNote({required Offset norm, required String text}) {
    final String clean = text.trim();
    if (clean.isEmpty) return;
    _strokes.add(
      AnnotationStroke(
        tool: AnnotationTool.textNote,
        points: <Offset>[norm],
        color: _color,
        text: clean,
      ),
    );
    notifyListeners();
  }

  /// Concatenates any on-image text notes so quick-send reports carry a
  /// meaningful title even when QA skips the full form.
  String get combinedImageNotes => _strokes
      .where(
        (AnnotationStroke s) =>
            s.tool == AnnotationTool.textNote && s.text.trim().isNotEmpty,
      )
      .map((AnnotationStroke s) => s.text.trim())
      .join(' · ');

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

  void toggleSafeAreaOverlay() {
    _showSafeAreaOverlay = !_showSafeAreaOverlay;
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

  void toggleStepSelection(int index) {
    if (index < 0 || index >= _recorder.steps.length) return;
    if (!_selectedStepIndices.remove(index)) {
      _selectedStepIndices.add(index);
    }
    notifyListeners();
  }

  void toggleSelectAllSteps() {
    final int total = _recorder.steps.length;
    if (_selectedStepIndices.length == total) {
      _selectedStepIndices.clear();
    } else {
      _selectedStepIndices = Set<int>.from(
        List<int>.generate(total, (int i) => i),
      );
    }
    notifyListeners();
  }
}
