import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/presentation/views/overlay/widgets/widgets_src.dart';
import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

void main() {
  group('BaselineScreenMapStore & ScreenMapDiffModel', () {
    test('detects missing keys, changed labels, added keys, and persists baseline across reloads', () async {
      final Directory tmp = Directory.systemTemp.createTempSync('atk_base_');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });

      final AutoTestKitConfig cfg = AutoTestKitConfig(
        enabled: true,
        storageDirectoryProvider: () async => tmp,
      );
      final BaselineScreenMapStore store = BaselineScreenMapStore(cfg);
      await store.init(cfg);

      const ScreenSnapshotModel baseline = ScreenSnapshotModel(
        screenKey: '/bill/create',
        route: '/bill/create',
        capturedAtIso: '2026-12-18T00:00:00Z',
        trigger: 'baseline_save',
        keys: <String, String>{
          'bill_btn_pay': 'Thanh toán',
          'bill_res_total': 'Tổng cộng',
          'bill_btn_cancel': 'Huỷ đơn',
        },
      );

      // Before saving baseline -> hasBaseline == false
      expect(store.compare(baseline).hasBaseline, isFalse);

      await store.saveBaseline(baseline);

      // Reload from disk in a brand-new store instance.
      final BaselineScreenMapStore reloaded = BaselineScreenMapStore(cfg);
      await reloaded.init(cfg);
      expect(reloaded.getForRoute('/bill/create'), isNotNull);

      // Exact match -> no regression.
      final ScreenMapDiffModel exact = reloaded.compare(baseline);
      expect(exact.hasBaseline, isTrue);
      expect(exact.hasRegression, isFalse);
      expect(exact.missingKeys, isEmpty);
      expect(exact.changedLabels, isEmpty);

      // Drift on new build: missing `bill_btn_cancel`, changed `bill_btn_pay`, added `bill_btn_print`.
      const ScreenSnapshotModel nextBuild = ScreenSnapshotModel(
        screenKey: '/bill/create',
        route: '/bill/create',
        capturedAtIso: '2026-12-18T01:00:00Z',
        trigger: 'xray_compare',
        keys: <String, String>{
          'bill_btn_pay': 'Thu tiền',
          'bill_res_total': 'Tổng cộng',
          'bill_btn_print': 'In tạm tính',
        },
      );
      final ScreenMapDiffModel diff = reloaded.compare(nextBuild);
      expect(diff.hasRegression, isTrue);
      expect(diff.missingKeys, <String>['bill_btn_cancel']);
      expect(diff.changedLabels.length, 1);
      expect(diff.changedLabels.first.key, 'bill_btn_pay');
      expect(diff.changedLabels.first.baselineLabel, 'Thanh toán');
      expect(diff.changedLabels.first.currentLabel, 'Thu tiền');
      expect(diff.addedKeys, <String>['bill_btn_print']);
    });
  });

  group('AssertPinMapOverlay', () {
    testWidgets('displays full map, picks multiple items continuously, and only closes on Xong', (WidgetTester tester) async {
      final List<VisualKeyItem> items = <VisualKeyItem>[
        const VisualKeyItem(
          identifier: 'bill_res_subtotal',
          label: '100.000đ',
          value: '',
          rect: Rect.fromLTWH(20, 220, 160, 40),
          isInteractive: false,
          isTextField: false,
        ),
        const VisualKeyItem(
          identifier: 'bill_res_total',
          label: '90.000đ',
          value: '',
          rect: Rect.fromLTWH(20, 280, 160, 40),
          isInteractive: false,
          isTextField: false,
        ),
      ];

      final List<String> pickedIds = <String>[];
      var closed = false;
      final Set<String> pinnedSigs = <String>{};

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return Scaffold(
                body: Stack(
                  children: <Widget>[
                    AssertPinMapOverlay(
                      route: '/bill',
                      items: items,
                      pinnedCount: pickedIds.length,
                      pinnedSignatures: pinnedSigs,
                      onPickItem: (VisualKeyItem it) {
                        setState(() {
                          pickedIds.add(it.identifier);
                          pinnedSigs.add(AssertPinMapOverlay.signatureOf(it));
                        });
                      },
                      onRescan: () {},
                      onDone: () => setState(() => closed = true),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap first item on canvas.
      await tester.tapAt(const Offset(80, 240));
      await tester.pumpAndSettle();
      expect(pickedIds, <String>['bill_res_subtotal']);
      expect(closed, isFalse);

      // Tap second item continuously without overlay closing.
      await tester.tapAt(const Offset(80, 300));
      await tester.pumpAndSettle();
      expect(pickedIds, <String>['bill_res_subtotal', 'bill_res_total']);
      expect(closed, isFalse);
      expect(find.text('Xong (2)'), findsOneWidget);

      // Tap Xong to exit cleanly.
      await tester.tap(find.text('Xong (2)'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
    });
  });
}
