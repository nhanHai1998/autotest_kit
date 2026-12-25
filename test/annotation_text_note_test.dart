import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:autotest_kit/src/data/data_src.dart';

Future<ui.Image> _makeTinyImage() async {
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas canvas = Canvas(rec);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 120, 200),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  return rec.endRecording().toImage(120, 200);
}

void main() {
  test('default annotation tool is freehand and addTextNote works', () async {
    const AutoTestKitConfig config = AutoTestKitConfig(enabled: true);
    final AutoTestApiInspector inspector = AutoTestApiInspector(config: config);
    final AutoTestActionRecorder recorder = AutoTestActionRecorder(
      config: config,
      apiInspector: inspector,
    );
    final SavedCasesStore store = SavedCasesStore(config);
    final BugAnnotatorController ctrl = BugAnnotatorController(
      recorder: recorder,
      apiInspector: inspector,
      submitUseCase: SubmitBugReportUseCase(
        recorder: recorder,
        apiInspector: inspector,
        savedCasesRepository: SavedCasesRepositoryImpl(store: store),
        reporterHub: AutoTestReporterHub(
          localReporter: LocalFileReporter(config),
          jiraReporter: const JiraIssueReporter(),
          discordReporter: const DiscordWebhookReporter(),
        ),
      ),
      readConfig: () => config,
      readSettings: () => const AutoTestRuntimeSettings(),
      saveSettings: (_) async {},
      route: '/pos',
      deviceSummary: 'Phone 360x800',
      capturedImage: null,
    );

    expect(ctrl.tool, AnnotationTool.freehand);
    ctrl.selectTool(AnnotationTool.textNote);
    expect(ctrl.tool, AnnotationTool.textNote);

    ctrl.addTextNote(norm: const Offset(0.3, 0.4), text: 'Lệch nút lưu');
    ctrl.addTextNote(norm: const Offset(0.5, 0.6), text: 'Sai tổng tiền');
    expect(ctrl.strokes.length, 2);
    expect(ctrl.strokes.first.tool, AnnotationTool.textNote);
    expect(ctrl.combinedImageNotes, 'Lệch nút lưu · Sai tổng tiền');

    ctrl.dispose();
  });

  testWidgets('AnnotationCanvasStep renders cleanly on 360px phone', (
    WidgetTester tester,
  ) async {
    final ui.Image? img = await tester.runAsync(_makeTinyImage);
    expect(img, isNotNull);

    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var quickSent = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnnotationCanvasStep(
            image: img!,
            strokes: const <AnnotationStroke>[],
            activeStroke: null,
            selectedTool: AnnotationTool.freehand,
            selectedColor: const Color(0xFFDF0000),
            submitting: false,
            onSelectTool: (_) {},
            onSelectColor: (_) {},
            onAddTextNote: (_, __) {},
            onPanStart: (_) {},
            onPanUpdate: (_) {},
            onPanEnd: () {},
            onUndo: () {},
            onClear: () {},
            onSkipScreenshot: () {},
            onQuickSend: () => quickSent = true,
            onContinue: () {},
          ),
        ),
      ),
    );

    expect(find.text('Vẽ tay'), findsOneWidget);
    expect(find.text('Viết chữ'), findsOneWidget);
    expect(find.text('Gửi nhanh'), findsOneWidget);
    expect(find.text('Mô tả'), findsOneWidget);

    await tester.tap(find.text('Gửi nhanh'));
    await tester.pump();
    expect(quickSent, isTrue);

    img.dispose();
  });

  test('BugReportDraftModel preserves strokes, text and merges pinned APIs',
      () {
    const AutoTestKitConfig config = AutoTestKitConfig(enabled: true);
    final AutoTestApiInspector inspector = AutoTestApiInspector(config: config);
    final AutoTestActionRecorder recorder = AutoTestActionRecorder(
      config: config,
      apiInspector: inspector,
    );
    final SavedCasesStore store = SavedCasesStore(config);
    const BugReportDraftModel draft = BugReportDraftModel(
      route: '/order',
      title: 'Lỗi tính tiền',
      description: 'Thiếu giảm giá',
      expectedBehavior: 'Giảm 10%',
      category: BugCategory.wrongApiPayload,
      severity: BugSeverity.medium,
      capturedImage: null,
      includeScreenshot: false,
      strokes: <AnnotationStroke>[
        AnnotationStroke(
          tool: AnnotationTool.textNote,
          points: <Offset>[Offset(0.2, 0.3)],
          color: Color(0xFFDF0000),
          text: 'Sai ở đây',
        ),
      ],
      selectedApiSeqs: <int>{1},
      highlightedFields: <HighlightedFieldModel>[],
      step: 1,
    );
    expect(draft.hasContent, isTrue);

    final BugAnnotatorController ctrl = BugAnnotatorController(
      recorder: recorder,
      apiInspector: inspector,
      submitUseCase: SubmitBugReportUseCase(
        recorder: recorder,
        apiInspector: inspector,
        savedCasesRepository: SavedCasesRepositoryImpl(store: store),
        reporterHub: AutoTestReporterHub(
          localReporter: LocalFileReporter(config),
          jiraReporter: const JiraIssueReporter(),
          discordReporter: const DiscordWebhookReporter(),
        ),
      ),
      readConfig: () => config,
      readSettings: () => const AutoTestRuntimeSettings(),
      saveSettings: (_) async {},
      route: '/order',
      deviceSummary: 'Tablet',
      capturedImage: null,
      initialSelectedApiSeqs: const <int>{2},
      initialDraft: draft,
    );

    expect(ctrl.category, BugCategory.wrongApiPayload);
    expect(ctrl.severity, BugSeverity.medium);
    expect(ctrl.strokes.length, 1);
    expect(ctrl.selectedApiSeqs, containsAll(<int>[1, 2]));
    ctrl.dispose();
  });
}
