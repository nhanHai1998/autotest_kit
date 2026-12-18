import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../autotest_kit.dart';
import '../../../domain/usecases/bug_report/submit_bug_report_usecase.dart';
import '../../../models/recorded_bug_model.dart';
import '../../../models/report_channel_model.dart';
import '../../../reporters/autotest_reporter.dart';
import '../../theme/autotest_theme.dart';
import '../../widgets/autotest_ui_primitives.dart';
import '../../widgets/channel_picker_section.dart';
import '../../widgets/missing_channel_dialog.dart';
import '../api_inspector/api_log_inspector_page.dart';
import '../settings/widgets/channel_editor_dialog.dart';
import 'controllers/bug_annotator_controller.dart';
import 'widgets/annotation_canvas_step.dart';
import 'widgets/bug_annotator_bottom_bar.dart';
import 'widgets/bug_api_attachment_card.dart';
import 'widgets/bug_description_card.dart';

/// Full-screen interactive screenshot Bug Annotator + bug form + API / Payload
/// field picker + unified multi-channel submission.
///
/// Pure presentation View: all state & dispatch live in
/// [BugAnnotatorController] and [SubmitBugReportUseCase].
class BugAnnotatorPage extends StatefulWidget {
  const BugAnnotatorPage({
    super.key,
    required this.capturedImage,
    required this.route,
    required this.deviceSummary,
    this.initialSelectedApiSeqs = const <int>{},
    this.initialHighlightedFields = const <HighlightedFieldModel>[],
    this.initialCategory,
    this.initialSeverity,
    this.initialTitle = '',
    this.initialDescription = '',
    this.initialExpectedBehavior = '',
    this.initialStep = 0,
    this.controller,
  });

  final ui.Image? capturedImage;
  final String route;
  final String deviceSummary;
  final Set<int> initialSelectedApiSeqs;
  final List<HighlightedFieldModel> initialHighlightedFields;
  final BugCategory? initialCategory;
  final BugSeverity? initialSeverity;
  final String initialTitle;
  final String initialDescription;
  final String initialExpectedBehavior;
  final int initialStep;
  final BugAnnotatorController? controller;

  @override
  State<BugAnnotatorPage> createState() => _BugAnnotatorPageState();
}

class _BugAnnotatorPageState extends State<BugAnnotatorPage> {
  late final BugAnnotatorController _controller;
  late final bool _ownsController;

  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _expectedCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    final BugAnnotatorController? injected = widget.controller;
    if (injected != null) {
      _controller = injected;
      _ownsController = false;
    } else {
      _controller = BugAnnotatorController(
        recorder: AutoTestKit.recorder,
        apiInspector: AutoTestKit.apiInspector,
        submitUseCase: SubmitBugReportUseCase(
          recorder: AutoTestKit.recorder,
          apiInspector: AutoTestKit.apiInspector,
          savedCasesRepository: AutoTestKit.savedCasesRepository,
          reporterHub: AutoTestKit.reporterHub,
        ),
        readConfig: () => AutoTestKit.config,
        readSettings: () => AutoTestKit.settings,
        saveSettings: AutoTestKit.saveSettings,
        route: widget.route,
        deviceSummary: widget.deviceSummary,
        capturedImage: widget.capturedImage,
        initialSelectedApiSeqs: widget.initialSelectedApiSeqs,
        initialHighlightedFields: widget.initialHighlightedFields,
        initialCategory: widget.initialCategory,
        initialSeverity: widget.initialSeverity,
        initialStep: widget.initialStep,
      );
      _ownsController = true;
    }

    _titleCtrl.text = widget.initialTitle.isNotEmpty
        ? widget.initialTitle
        : _controller.suggestedInitialTitle;
    if (widget.initialDescription.isNotEmpty) {
      _descCtrl.text = widget.initialDescription;
    }
    if (widget.initialExpectedBehavior.isNotEmpty) {
      _expectedCtrl.text = widget.initialExpectedBehavior;
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _expectedCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _openApiPicker() async {
    final ({
      Set<int> selectedSeqs,
      List<HighlightedFieldModel> highlightedFields,
    })? res = await Navigator.of(context).push<
        ({
          Set<int> selectedSeqs,
          List<HighlightedFieldModel> highlightedFields,
        })>(
      MaterialPageRoute(
        builder: (_) => ApiLogInspectorPage(
          pickerMode: true,
          initialSelectedSeqs: _controller.selectedApiSeqs,
          initialHighlightedFields: _controller.highlightedFields,
        ),
      ),
    );
    if (res == null || !mounted) return;
    _controller.applyPickedApis(
      selectedSeqs: res.selectedSeqs,
      highlightedFields: res.highlightedFields,
    );
  }

  Future<void> _connectChannelInline() async {
    final ReportChannelModel? saved = await ChannelEditorDialog.show(
      context,
      initialKind: ReportChannelKind.discord,
      testerName: AutoTestKit.settings.testerName,
    );
    if (saved == null || !mounted) return;
    await _controller.addConnectedChannel(saved);
  }

  Future<void> _onSubmitPressed({bool allowLocalOnly = false}) async {
    if (!allowLocalOnly && _controller.chosenChannels.isEmpty) {
      final MissingChannelAction action = await showMissingChannelDialog(
        context: context,
        savedChannelCount: _controller.availableChannels.length,
        subjectLabel: 'báo cáo',
      );
      if (!mounted) return;
      switch (action) {
        case MissingChannelAction.connect:
          await _connectChannelInline();
        case MissingChannelAction.localOnly:
          await _onSubmitPressed(allowLocalOnly: true);
        case MissingChannelAction.pick:
          _controller.setWarningNotice(
            'Vui lòng chọn ít nhất 1 Dev / Kênh nhận bên dưới rồi bấm Gửi lại.',
          );
          if (_scrollCtrl.hasClients) {
            await _scrollCtrl.animateTo(
              _scrollCtrl.position.maxScrollExtent,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOut,
            );
          }
        case MissingChannelAction.cancel:
          break;
      }
      return;
    }

    await _controller.submit(
      rawTitle: _titleCtrl.text,
      description: _descCtrl.text,
      expectedBehavior: _expectedCtrl.text,
      allowLocalOnly: allowLocalOnly,
    );
    if (mounted && _scrollCtrl.hasClients) {
      await _scrollCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, _) {
        if (_controller.step == 0 && widget.capturedImage != null) {
          return Scaffold(
            backgroundColor: AutoTestColors.darkGlass,
            appBar: AppBar(
              backgroundColor: AutoTestColors.darkGlass,
              foregroundColor: Colors.white,
              elevation: 0,
              title: const Text(
                'Khoanh vùng lỗi trên ảnh',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            body: AnnotationCanvasStep(
              image: widget.capturedImage!,
              strokes: _controller.strokes,
              activeStroke: _controller.activeStroke,
              selectedTool: _controller.tool,
              selectedColor: _controller.color,
              onSelectTool: _controller.selectTool,
              onSelectColor: _controller.selectColor,
              onPanStart: _controller.startStroke,
              onPanUpdate: _controller.updateStroke,
              onPanEnd: _controller.endStroke,
              onUndo: _controller.undoStroke,
              onClear: _controller.clearStrokes,
              onSkipScreenshot: () =>
                  _controller.proceedToForm(includeScreenshot: false),
              onContinue: () =>
                  _controller.proceedToForm(includeScreenshot: true),
            ),
          );
        }

        final List<ReportChannelModel> channels = _controller.availableChannels;
        return AutoTestPageShell(
          title: 'Báo cáo lỗi',
          subtitle: '${_controller.appName} · ${widget.deviceSummary}',
          bottomBar: BugAnnotatorBottomBar(
            results: _controller.results,
            submitting: _controller.submitting,
            isRecording: _controller.isRecording,
            hasCapturedImage: widget.capturedImage != null,
            allChannelsCount: channels.length,
            chosenChannels: _controller.chosenChannels,
            onEditImage: _controller.goToCanvasStep,
            onSubmit: _onSubmitPressed,
            onPop: (bool stopRecording) =>
                Navigator.of(context).pop(stopRecording),
          ),
          body: ListView(
            controller: _scrollCtrl,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: <Widget>[
              if (_controller.results.isNotEmpty) ...<Widget>[
                for (final AutoTestReportResult r in _controller.results)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AutoTestStatusBanner(
                      message: '[${r.reporterId}] ${r.message}'
                          '${r.referenceUrl.isNotEmpty ? '\n${r.referenceUrl}' : ''}',
                      isSuccess: r.success,
                    ),
                  ),
                const SizedBox(height: 6),
              ],
              if (_controller.warningNotice.isNotEmpty) ...<Widget>[
                AutoTestStatusBanner(
                  message: _controller.warningNotice,
                  isSuccess: false,
                  onClose: () => _controller.setWarningNotice(''),
                ),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  AutoTestBadge(
                    label: widget.route,
                    color: AutoTestColors.primary,
                    backgroundColor: AutoTestColors.primarySoft,
                    icon: Icons.route_rounded,
                  ),
                  AutoTestBadge(
                    label: '${_controller.recordedStepCount} bước tái hiện',
                    color: AutoTestColors.inkSecondary,
                    backgroundColor: AutoTestColors.surface,
                    icon: Icons.touch_app_rounded,
                  ),
                  if (_controller.includeScreenshot &&
                      widget.capturedImage != null)
                    AutoTestBadge(
                      label: 'Ảnh khoanh (${_controller.strokes.length} nét)',
                      color: AutoTestColors.success,
                      backgroundColor: AutoTestColors.successSoft,
                      icon: Icons.image_rounded,
                    ),
                  if (_controller.flutterErrorCount > 0)
                    AutoTestBadge(
                      label: '${_controller.flutterErrorCount} lỗi Flutter UI',
                      color: AutoTestColors.danger,
                      backgroundColor: AutoTestColors.dangerSoft,
                      icon: Icons.warning_amber_rounded,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              BugDescriptionCard(
                titleController: _titleCtrl,
                descriptionController: _descCtrl,
                expectedController: _expectedCtrl,
                category: _controller.category,
                severity: _controller.severity,
                onCategoryChanged: _controller.setCategory,
                onSeverityChanged: _controller.setSeverity,
              ),
              const SizedBox(height: 14),
              BugApiAttachmentCard(
                selectedApiCount: _controller.selectedApiSeqs.length,
                highlightedFields: _controller.highlightedFields,
                onOpenPicker: _openApiPicker,
                onRemoveField: _controller.removeHighlightedField,
              ),
              const SizedBox(height: 14),
              ChannelPickerSection(
                title: 'Gửi báo lỗi cho Dev / Kênh nào?',
                subtitle:
                    'Chọn nhanh đúng kênh Dev phụ trách task này (tự nhớ cho lần gửi sau)',
                channels: channels,
                selectedIds: _controller.selectedChannelIds,
                onChanged: _controller.setSelectedChannelIds,
                onAddChannel: _connectChannelInline,
              ),
            ],
          ),
        );
      },
    );
  }
}
