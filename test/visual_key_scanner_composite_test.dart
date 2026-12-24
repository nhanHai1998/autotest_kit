import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/autotest_kit.dart';

void main() {
  testWidgets(
    'Soi Key UI scans individual cards inside a tappable parent container instead of merging into one giant red box',
    (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GestureDetector(
              onTap: () {},
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  InkWell(
                    onTap: () {},
                    child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Giảm 50.000đ'),
                    ),
                  ),
                  InkWell(
                    onTap: () {},
                    child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Tưng bừng cuối năm giảm 50%'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final List<VisualKeyItem> items =
          SemanticsScreenScanner.captureVisualKeyItems();
      final List<VisualKeyItem> interactive =
          items.where((VisualKeyItem i) => i.isInteractive).toList();

      expect(interactive.length, 2);
      expect(interactive[0].label, contains('Giảm 50.000đ'));
      expect(interactive[1].label, contains('Tưng bừng cuối năm'));
      handle.dispose();
    },
  );
}
