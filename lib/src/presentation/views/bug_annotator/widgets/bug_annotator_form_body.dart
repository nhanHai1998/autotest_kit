import 'package:flutter/material.dart';

import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/controllers/bug_annotator_controller.dart';
import 'bug_api_attachment_card.dart';
import 'bug_context_badges.dart';
import 'bug_description_card.dart';
import 'bug_journey_steps_card.dart';

/// Scrollable Step-1 bug description, journey steps, API attachment & channel
/// picker body extracted from `BugAnnotatorPage`.
class BugAnnotatorFormBody extends StatelessWidget {
  const BugAnnotatorFormBody({
    super.key,
    required this.scrollController,
    required this.controller,
    required this.route,
    required this.hasCapturedImage,
    required this.restoredFromDraft,
    required this.titleController,
    required this.descriptionController,
    required this.expectedController,
    required this.channels,
    required this.onDiscardDraft,
    required this.onOpenApiPicker,
    required this.onAddChannel,
  });

  final ScrollController scrollController;
  final BugAnnotatorController controller;
  final String route;
  final bool hasCapturedImage;
  final bool restoredFromDraft;
  final TextEditingController titleController;
  final TextEditingController descriptionController;
  final TextEditingController expectedController;
  final List<ReportChannelModel> channels;
  final VoidCallback onDiscardDraft;
  final VoidCallback onOpenApiPicker;
  final VoidCallback onAddChannel;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        if (restoredFromDraft) BugDraftRestoredBanner(onDiscard: onDiscardDraft),
        ReportStatusBanners(
          results: controller.results,
          warningNotice: controller.warningNotice,
          onDismissWarning: () => controller.setWarningNotice(''),
          includeReferenceUrl: true,
        ),
        BugContextBadgesRow(
          route: route,
          recordedStepCount: controller.recordedStepCount,
          hasScreenshot: controller.includeScreenshot && hasCapturedImage,
          strokeCount: controller.strokes.length,
          flutterErrorCount: controller.flutterErrorCount,
        ),
        const SizedBox(height: 14),
        BugDescriptionCard(
          titleController: titleController,
          descriptionController: descriptionController,
          expectedController: expectedController,
          category: controller.category,
          severity: controller.severity,
          onCategoryChanged: controller.setCategory,
          onSeverityChanged: controller.setSeverity,
        ),
        const SizedBox(height: 14),
        if (controller.recordedSteps.isNotEmpty) ...<Widget>[
          BugJourneyStepsCard(
            steps: controller.recordedSteps,
            selectedIndices: controller.selectedStepIndices,
            onToggleStep: controller.toggleStepSelection,
            onToggleSelectAll: controller.toggleSelectAllSteps,
          ),
          const SizedBox(height: 14),
        ],
        BugApiAttachmentCard(
          selectedApiCount: controller.selectedApiSeqs.length,
          highlightedFields: controller.highlightedFields,
          onOpenPicker: onOpenApiPicker,
          onRemoveField: controller.removeHighlightedField,
        ),
        const SizedBox(height: 14),
        ChannelPickerSection(
          title: 'Gửi báo lỗi cho Dev / Kênh nào?',
          subtitle:
              'Chọn nhanh đúng kênh Dev phụ trách task này (tự nhớ cho lần gửi sau)',
          channels: channels,
          selectedIds: controller.selectedChannelIds,
          onChanged: controller.setSelectedChannelIds,
          onAddChannel: onAddChannel,
        ),
      ],
    );
  }
}
