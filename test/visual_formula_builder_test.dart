import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('v0.17.0 Excel-Style VisualFormulaBar', () {
    testWidgets('shows live match for v1 - v2 and saves expression cleanly',
        (WidgetTester tester) async {
      const VisualKeyItem cell1 = VisualKeyItem(
        rect: Rect.fromLTWH(10, 100, 100, 30),
        identifier: 'subtotal',
        label: '100.000đ',
        value: '100.000đ',
        isInteractive: false,
        isTextField: false,
      );
      const VisualKeyItem cell2 = VisualKeyItem(
        rect: Rect.fromLTWH(10, 140, 100, 30),
        identifier: 'discount',
        label: '10.000đ',
        value: '10.000đ',
        isInteractive: false,
        isTextField: false,
      );

      String? savedExpr;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: VisualFormulaBar(
              targetLabel: 'total',
              targetValue: '90.000đ',
              tokens: const <VisualFormulaToken>[
                VisualFormulaToken(
                  exprToken: 'v1',
                  displayLabel: 'v1 (100.000đ)',
                  cellItem: cell1,
                  varName: 'v1',
                ),
                VisualFormulaToken(exprToken: '-', displayLabel: '−'),
                VisualFormulaToken(
                  exprToken: 'v2',
                  displayLabel: 'v2 (10.000đ)',
                  cellItem: cell2,
                  varName: 'v2',
                ),
              ],
              onInsertOperator: (_) {},
              onBackspace: () {},
              onCancel: () {},
              onSave: (String expr) => savedExpr = expr,
            ),
          ),
        ),
      );

      expect(find.textContaining('KHỚP!'), findsOneWidget);
      expect(find.text('v1 (100.000đ)'), findsOneWidget);
      expect(find.text('v2 (10.000đ)'), findsOneWidget);

      await tester.tap(find.text('✓ Lưu công thức'));
      await tester.pump();
      expect(savedExpr, 'v1 - v2');
    });

    testWidgets('shows warning when formula differs from displayed value',
        (WidgetTester tester) async {
      const VisualKeyItem cell1 = VisualKeyItem(
        rect: Rect.fromLTWH(10, 100, 100, 30),
        identifier: 'stock_before',
        label: '10',
        value: '10',
        isInteractive: false,
        isTextField: false,
      );
      const VisualKeyItem cell2 = VisualKeyItem(
        rect: Rect.fromLTWH(10, 140, 100, 30),
        identifier: 'qty_added',
        label: '3',
        value: '3',
        isInteractive: false,
        isTextField: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: VisualFormulaBar(
              targetLabel: 'stock_after',
              targetValue: '8',
              tokens: const <VisualFormulaToken>[
                VisualFormulaToken(
                  exprToken: 'v1',
                  displayLabel: 'v1 (10)',
                  cellItem: cell1,
                  varName: 'v1',
                ),
                VisualFormulaToken(exprToken: '-', displayLabel: '−'),
                VisualFormulaToken(
                  exprToken: 'v2',
                  displayLabel: 'v2 (3)',
                  cellItem: cell2,
                  varName: 'v2',
                ),
              ],
              onInsertOperator: (_) {},
              onBackspace: () {},
              onCancel: () {},
              onSave: (_) {},
            ),
          ),
        ),
      );

      expect(find.textContaining('Tạm tính: v1 - v2 = 7'), findsOneWidget);
      expect(find.textContaining('màn hiện 8'), findsOneWidget);
    });
  });
}
