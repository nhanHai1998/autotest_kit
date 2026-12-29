import 'dart:io';

import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() async {
    await AutoTestKit.disable();
  });

  testWidgets(
    'Báo lỗi from the floating bar opens the reporter and sending (local only) reports a result',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final Directory tmp = Directory.systemTemp.createTempSync('atk_bug_');
      addTearDown(() => tmp.deleteSync(recursive: true));

      await AutoTestKit.init(
        AutoTestKitConfig(
          enabled: true,
          appId: 'dev.test.bug',
          appName: 'Bug Flow',
          storageDirectoryProvider: () async => tmp,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          // Same arrangement as the real apps: overlay ABOVE the Navigator.
          builder: (BuildContext context, Widget? child) =>
              AutoTestKit.wrap(child: child!),
          home: const Scaffold(body: Center(child: Text('Màn chính'))),
        ),
      );
      await tester.pumpAndSettle();

      // Docked handle -> expand toolbar -> Báo lỗi.
      final Finder handle = find.byType(DockedEdgeHandle);
      expect(handle, findsOneWidget);
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(find.text('Báo lỗi'), findsOneWidget);

      await tester.tap(find.text('Báo lỗi'));
      // Screenshot capture uses the real engine; give it real time.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(BugAnnotatorPage), findsOneWidget);

      // Step 0 (canvas) -> form.
      final Finder next = find.byIcon(Icons.arrow_forward_rounded);
      if (next.evaluate().isNotEmpty) {
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('Báo cáo lỗi'), findsWidgets);

      // Fill title and send locally (no webhook connected).
      await tester.enterText(find.byType(TextField).first, 'Lỗi thử nghiệm');
      await tester.pump();
      final Finder send = find.byIcon(CupertinoIcons.link);
      await tester.ensureVisible(send.first);
      await tester.tap(send.first);
      await tester.pumpAndSettle();
      // Missing-channel dialog -> "only save on this device".
      expect(find.textContaining('Chưa gắn kênh nhận báo cáo'), findsWidgets);
    },
  );
}
