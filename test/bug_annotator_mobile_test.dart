import 'dart:ui' as ui;

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> _createDummyImage(int width, int height) async {
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas canvas = Canvas(rec);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFFE5E7EB),
  );
  final ui.Picture pic = rec.endRecording();
  final ui.Image img = await pic.toImage(width, height);
  pic.dispose();
  return img;
}

void main() {
  testWidgets(
    'BugAnnotatorPage works without overflow on narrow 360px phone screen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final ui.Image img = await tester.runAsync(
        () => _createDummyImage(360, 780),
      ) as ui.Image;
      addTearDown(img.dispose);

      await AutoTestKit.init(
        const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
      );
      AutoTestKit.recorder.isRecording.value = true;
      AutoTestKit.recorder.handlePointerDown(const Offset(50, 50), pointer: 1);
      AutoTestKit.recorder.handlePointerUp(const Offset(50, 50), pointer: 1);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 740),
              textScaler: TextScaler.linear(1.15),
            ),
            child: BugAnnotatorPage(
              capturedImage: img,
              route: '/order',
              deviceSummary: 'Phone 360x740 @3.0x',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 0: canvas screen fits 360px without overflow & continue button is tappable.
      expect(tester.takeException(), isNull);
      expect(find.text('Mô tả'), findsOneWidget);
      expect(find.text('Gửi nhanh'), findsOneWidget);

      await tester.tap(find.text('Mô tả'));
      await tester.pumpAndSettle();

      // Step 1: form + journey step checkboxes + bottom bar fit 360px without overflow.
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.textContaining('BƯỚC HÀNH TRÌNH ĐÍNH KÈM'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('BƯỚC HÀNH TRÌNH ĐÍNH KÈM'), findsOneWidget);
      expect(find.text('Bỏ chọn hết'), findsOneWidget);

      await tester.tap(find.text('Bỏ chọn hết'));
      await tester.pump();
      expect(find.text('Chọn tất cả'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('GỬI BÁO LỖI CHO DEV'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
