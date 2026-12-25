import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:autotest_kit/src/autotest_kit.dart';
import 'package:autotest_kit/src/capture/capture_src.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/views/bug_annotator/bug_annotator_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/replay/replay_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Pure presentation/report coordinators extracted from
/// `AutoTestFloatingOverlay` so the overlay widget stays focused on layout and
/// interactive state.
class OverlayReportHelpers {
  const OverlayReportHelpers._();

  static String deviceSummary(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final double dpr = MediaQuery.devicePixelRatioOf(context);
    final String form = size.shortestSide >= 600 ? 'Tablet' : 'Phone';
    return '$form ${size.width.round()}x${size.height.round()} @${dpr.toStringAsFixed(1)}x';
  }

  /// Captures an annotated X-Ray screenshot highlighting [missingItems] and
  /// returns a pre-filled [BugAnnotatorPage] ready to push.
  static Future<BugAnnotatorPage> buildMissingKeysBugPage({
    required Size logicalSize,
    required String device,
    required String route,
    required List<VisualKeyItem> missingItems,
    required List<VisualKeyItem> keyedItems,
  }) async {
    final ui.Image? rawShot = await AutoTestScreenCapture.captureImage();
    ui.Image? annotatedShot = rawShot;
    if (rawShot != null) {
      try {
        annotatedShot = await AutoTestScreenCapture.renderKeyXrayImage(
          baseImage: rawShot,
          logicalScreenSize: logicalSize,
          missingItems: missingItems,
          keyedItems: keyedItems,
        );
        rawShot.dispose();
      } catch (_) {
        annotatedShot = rawShot;
      }
    }

    final int interactiveCount =
        missingItems.where((VisualKeyItem e) => e.isInteractive).length;
    final StringBuffer desc = StringBuffer()
      ..writeln('Màn hình: $route')
      ..writeln(
        'Tổng quét: ${keyedItems.length} có Key · ${missingItems.length} thiếu Key'
        '${interactiveCount > 0 ? ' ($interactiveCount nút/ô nhập)' : ''}',
      )
      ..writeln()
      ..writeln('Danh sách phần tử THIẾU KEY (khớp số # khoanh đỏ trên ảnh):');
    for (var i = 0; i < missingItems.length; i++) {
      final VisualKeyItem item = missingItems[i];
      final String kind = item.isTextField
          ? 'Ô nhập'
          : (item.isInteractive ? 'Nút bấm' : 'Chữ');
      final String suggested = item.suggestKey(route);
      desc
        ..writeln('#${i + 1} [$kind] "${item.displayText}"')
        ..writeln(
          '   → Gợi ý Key: `$suggested` '
          '(${item.rect.left.round()},${item.rect.top.round()} · '
          '${item.rect.width.round()}x${item.rect.height.round()})',
        );
    }

    final String title = missingItems.length == 1
        ? '[Thiếu Key] Màn $route — "${missingItems.first.displayText}"'
        : '[Thiếu Key] Màn $route thiếu ${missingItems.length} Key UI';

    return BugAnnotatorPage(
      capturedImage: annotatedShot,
      route: route,
      deviceSummary: device,
      initialCategory: BugCategory.missingTestId,
      initialSeverity: BugSeverity.medium,
      initialTitle: title,
      initialDescription: desc.toString().trimRight(),
      initialExpectedBehavior:
          'Gắn Semantics / AutoTestKey cho các phần tử đánh dấu đỏ (#1..#${missingItems.length}) trên ảnh để autotest nhận diện chính xác.',
    );
  }

  /// Captures a screenshot and builds a pre-filled [BugAnnotatorPage] for a
  /// failed replayed test case.
  static Future<BugAnnotatorPage> buildFailedReplayBugPage({
    required SavedTestCaseModel testCase,
    required ReplayState replayState,
    required String route,
    required String device,
  }) async {
    final ui.Image? captured = await AutoTestScreenCapture.captureImage();

    final StringBuffer desc = StringBuffer()
      ..writeln('Chạy lại Case: ${testCase.title} (${testCase.caseCode})')
      ..writeln(
        'Tiến độ: ${replayState.currentStepIndex}/${replayState.totalStepsInCase} bước · '
        'API lỗi mới: ${replayState.newApiErrorCount} · '
        'Data sai mới: ${replayState.newPayloadErrorCount}',
      );
    if (replayState.stepFailures.isNotEmpty) {
      desc
        ..writeln()
        ..writeln('Lỗi hệ thống phát hiện:');
      for (final String f in replayState.stepFailures) {
        desc.writeln('- $f');
      }
    }

    return BugAnnotatorPage(
      capturedImage: captured,
      route: route,
      deviceSummary: device,
      initialCategory: replayState.newPayloadErrorCount > 0
          ? BugCategory.wrongApiPayload
          : (replayState.newApiErrorCount > 0
              ? BugCategory.apiServerError
              : BugCategory.uiLayout),
      initialTitle: '[Re-test FAIL] ${testCase.title}',
      initialDescription: desc.toString().trimRight(),
      initialExpectedBehavior: testCase.expectedResult,
    );
  }

  /// Sends a completed batch replay summary (plus up to 4 failure screenshots)
  /// to all configured Discord webhooks and returns a human-readable toast.
  static Future<String> sendReplaySummaryToDiscord(ReplayState state) async {
    final List<ReportChannelModel> discordChannels = AutoTestKit
        .settings
        .effectiveChannels
        .where((ReportChannelModel c) => c.kind == ReportChannelKind.discord)
        .toList();
    if (discordChannels.isEmpty) {
      return 'Chưa gắn kênh Discord nào — vào Kết nối để gắn Webhook trước.';
    }

    final List<String> failureLines = state.outcomes
        .where((ReplayCaseOutcome o) => o.verdict == SavedCaseStatus.failed)
        .map(
          (ReplayCaseOutcome o) =>
              '• **${o.testCase.caseCode}** (${o.testCase.title}): ${o.note.isNotEmpty ? o.note : 'Lỗi'}',
        )
        .toList();

    final List<({String filename, Uint8List bytes})> failureScreenshots =
        <({String filename, Uint8List bytes})>[];
    var shotIdx = 1;
    for (final ReplayCaseOutcome o in state.outcomes) {
      if (o.verdict == SavedCaseStatus.failed &&
          o.screenshotBytes != null &&
          o.screenshotBytes!.isNotEmpty &&
          failureScreenshots.length < 4) {
        final String safeCode = o.testCase.caseCode
            .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
        failureScreenshots.add((
          filename: 'fail_${shotIdx}_$safeCode.png',
          bytes: o.screenshotBytes!,
        ));
        shotIdx++;
      }
    }

    var okCount = 0;
    for (final ReportChannelModel ch in discordChannels) {
      final AutoTestReportResult res =
          await const DiscordWebhookReporter().sendReplaySummary(
        webhookUrl: ch.url,
        appName: AutoTestKit.config.appName,
        environment: AutoTestKit.config.environment,
        testerName: AutoTestKit.settings.testerName,
        totalCount: state.outcomes.length,
        passedCount: state.passedCount,
        failedCount: state.failedCount,
        skippedCount: state.skippedCount,
        autoMode: state.autoMode,
        failureLines: failureLines,
        failureScreenshots: failureScreenshots,
        threadId: ch.threadId,
        threadName: ch.threadName,
      );
      if (res.success) okCount++;
    }
    return okCount > 0
        ? '✅ Đã gửi báo cáo tổng kết lên $okCount/${discordChannels.length} kênh Discord!'
        : '❌ Gửi báo cáo tổng kết thất bại.';
  }

  /// Captures the current screen and immediately sends a lightweight bug report
  /// (screenshot + route + device + recent API errors) to active channel(s).
  /// Returns `(ok, toastMessage)`.
  static Future<({bool ok, String message})> quickSubmitScreenshotReport({
    required String route,
    required String device,
  }) async {
    final List<ReportChannelModel> channels =
        AutoTestKit.settings.effectiveChannels;
    if (channels.isEmpty) {
      return (
        ok: false,
        message: 'Chưa gắn kênh Discord — mở Vẽ & Ghi chú để chọn kênh.',
      );
    }
    final ui.Image? captured = await AutoTestScreenCapture.captureImage();
    final SubmitBugReportUseCase useCase = SubmitBugReportUseCase(
      recorder: AutoTestKit.recorder,
      apiInspector: AutoTestKit.apiInspector,
      savedCasesRepository: AutoTestKit.savedCasesRepository,
      reporterHub: AutoTestKit.reporterHub,
    );
    final List<AutoTestReportResult> results = await useCase(
      SubmitBugReportParam(
        config: AutoTestKit.config,
        settings: AutoTestKit.settings,
        route: route,
        deviceSummary: device,
        title: 'Báo lỗi nhanh (chụp màn hình) tại $route',
        description:
            'Gửi nhanh từ thao tác chụp màn hình hệ thống (không điền form).',
        expectedBehavior: '',
        category: BugCategory.uiLayout,
        severity: BugSeverity.high,
        capturedImage: captured,
        includeScreenshot: captured != null,
        strokes: const <AnnotationStroke>[],
        selectedApiSeqs: AutoTestKit.apiInspector
            .recentRelevantEntries()
            .where((RecordedApiEntryModel e) => e.hasAnyIssue)
            .take(3)
            .map((RecordedApiEntryModel e) => e.seq)
            .toSet(),
        highlightedFields: const <HighlightedFieldModel>[],
        channels: channels,
      ),
    );
    captured?.dispose();
    final int okCount =
        results.where((AutoTestReportResult r) => r.success).length;
    if (okCount > 0) {
      return (
        ok: true,
        message: '⚡ Đã gửi báo lỗi nhanh lên $okCount kênh!',
      );
    }
    return (
      ok: false,
      message: results.isNotEmpty
          ? '❌ ${results.first.message}'
          : '❌ Gửi nhanh thất bại.',
    );
  }
}
