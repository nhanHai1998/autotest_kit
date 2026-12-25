import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/api_inspector/api_inspector_src.dart';
import 'package:autotest_kit/src/presentation/views/settings/settings_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/controllers/bug_annotator_controller.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/widgets/widgets_src.dart';

/// Full-screen screenshot Bug Annotator + bug form + API picker.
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
    this.onQuickSent,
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
  final VoidCallback? onQuickSent;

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
    final res = await Navigator.of(context).push<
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
    _controller.applyPickedApis(selectedSeqs: res.selectedSeqs, highlightedFields: res.highlightedFields);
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
      await _scrollCtrl.animateTo(0, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    }
  }

  Future<void> _onQuickSendFromCanvas() async {
    if (_controller.chosenChannels.isEmpty) {
      _controller
        ..proceedToForm(includeScreenshot: true)
        ..setWarningNotice('Vui lòng chọn ít nhất 1 kênh Discord rồi bấm Gửi.');
      return;
    }
    final String notes = _controller.combinedImageNotes;
    final String fallback = _titleCtrl.text.trim().isNotEmpty
        ? _titleCtrl.text.trim()
        : 'Báo lỗi nhanh tại ${widget.route}';
    final List<AutoTestReportResult> res = await _controller.submit(
      rawTitle: notes.isNotEmpty ? notes : fallback,
      description: _descCtrl.text.trim().isNotEmpty
          ? _descCtrl.text.trim()
          : (notes.isNotEmpty ? 'Ghi chú trên ảnh: $notes' : ''),
      expectedBehavior: _expectedCtrl.text.trim(),
      allowLocalOnly: false,
    );
    if (!mounted) return;
    if (res.isNotEmpty && res.every((AutoTestReportResult r) => r.success)) {
      widget.onQuickSent?.call();
      Navigator.of(context).pop(false);
    } else {
      _controller.proceedToForm(includeScreenshot: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, _) {
        if (_controller.step == 0 && widget.capturedImage != null) {
          return BugAnnotationCanvasScaffold(
            image: widget.capturedImage!,
            controller: _controller,
            onQuickSend: _onQuickSendFromCanvas,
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
              ReportStatusBanners(
                results: _controller.results,
                warningNotice: _controller.warningNotice,
                onDismissWarning: () => _controller.setWarningNotice(''),
                includeReferenceUrl: true,
              ),
              BugContextBadgesRow(
                route: widget.route,
                recordedStepCount: _controller.recordedStepCount,
                hasScreenshot: _controller.includeScreenshot &&
                    widget.capturedImage != null,
                strokeCount: _controller.strokes.length,
                flutterErrorCount: _controller.flutterErrorCount,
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
              if (_controller.recordedSteps.isNotEmpty) ...<Widget>[
                BugJourneyStepsCard(
                  steps: _controller.recordedSteps,
                  selectedIndices: _controller.selectedStepIndices,
                  onToggleStep: _controller.toggleStepSelection,
                  onToggleSelectAll: _controller.toggleSelectAllSteps,
                ),
                const SizedBox(height: 14),
              ],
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
