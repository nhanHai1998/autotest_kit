import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:autotest_kit/autotest_kit.dart';

void main() {
  group('AutoTestTaxonomy', () {
    test('normalizes Vietnamese names and mixed symbols to testerCode', () {
      expect(AutoTestTaxonomy.normalizeTesterCode('Nguyễn Hải'), 'NGUYENHAI');
      expect(AutoTestTaxonomy.normalizeTesterCode('lan_nt'), 'LANNT');
      expect(AutoTestTaxonomy.normalizeTesterCode('  hung-01 '), 'HUNG01');
      expect(AutoTestTaxonomy.isValidTesterCode('HAINN'), isTrue);
      expect(AutoTestTaxonomy.isValidTesterCode('h'), isFalse);
    });

    test('extracts testerCode embedded in caseCode', () {
      expect(
        AutoTestTaxonomy.extractTesterCodeFromCaseCode(
          'EPM-5475_HAINN_01_ban_hang',
        ),
        'HAINN',
      );
      expect(
        AutoTestTaxonomy.extractTesterCodeFromCaseCode('TC_01_sales @LANNT'),
        'LANNT',
      );
    });
  });

  group('HomeRouteValidator', () {
    test('validates whether recorded steps start from a Home route', () {
      final HomeRouteValidationResult valid = HomeRouteValidator.validateSteps(
        steps: const <RecordedStepModel>[
          RecordedStepModel(
            stepIndex: 1,
            timestampIso: '2026-01-01T00:00:00Z',
            actionType: RecordedActionType.tap,
            route: '/home',
            semanticsId: 'home_btn_pos',
          ),
        ],
      );
      expect(valid.isValid, isTrue);

      final HomeRouteValidationResult invalid =
          HomeRouteValidator.validateSteps(
        steps: const <RecordedStepModel>[
          RecordedStepModel(
            stepIndex: 1,
            timestampIso: '2026-01-01T00:00:00Z',
            actionType: RecordedActionType.tap,
            route: '/product/detail',
            semanticsId: 'btn_save',
          ),
        ],
      );
      expect(invalid.isValid, isFalse);
      expect(invalid.message, contains('/product/detail'));
    });
  });

  group('RecordingDraftStore', () {
    test('persists, reloads, and clears crash-recovery recording drafts',
        () async {
      final Directory tmp =
          await Directory.systemTemp.createTemp('autotest_draft_test_');
      addTearDown(() => tmp.delete(recursive: true));

      final RecordingDraftStore store = RecordingDraftStore(
        directoryProvider: () async => tmp,
      );
      expect(await store.loadDraft(), isNull);

      await store.saveNow(
        const RecordingDraftModel(
          startedAtIso: '2026-12-29T09:00:00Z',
          savedAtIso: '2026-12-29T09:01:00Z',
          route: '/home',
          draftTitle: 'Bán hàng tiền mặt',
          steps: <RecordedStepModel>[
            RecordedStepModel(
              stepIndex: 1,
              timestampIso: '2026-12-29T09:00:05Z',
              actionType: RecordedActionType.tap,
              route: '/home',
              semanticsId: 'home_btn_sell',
            ),
          ],
        ),
      );

      final RecordingDraftModel? loaded = await store.loadDraft();
      expect(loaded, isNotNull);
      expect(loaded!.steps.length, 1);
      expect(loaded.draftTitle, 'Bán hàng tiền mặt');

      await store.clearDraft();
      expect(await store.loadDraft(), isNull);
    });
  });

  group('SavedTestCaseModel 4-axis taxonomy', () {
    test('round-trips JSON and compact share code with 4 taxonomy fields', () {
      const SavedTestCaseModel original = SavedTestCaseModel(
        id: 'c1',
        caseCode: 'EPM-5475_HAINN_01_ban_hang',
        title: 'Bán hàng F&B',
        expectedResult: 'Thành công',
        createdAtIso: '2026-12-29T09:00:00Z',
        groupName: 'sales/checkout',
        businessType: 'F&B',
        squad: 'sales',
        feature: 'checkout',
        testerCode: 'HAINN',
        steps: <RecordedStepModel>[
          RecordedStepModel(
            stepIndex: 1,
            timestampIso: '2026-12-29T09:00:01Z',
            actionType: RecordedActionType.tap,
            route: '/home',
            semanticsId: 'home_btn_sell',
          ),
        ],
      );

      final SavedTestCaseModel fromJson =
          SavedTestCaseModel.fromJson(original.toJson());
      expect(fromJson.businessType, 'F&B');
      expect(fromJson.squad, 'sales');
      expect(fromJson.feature, 'checkout');
      expect(fromJson.effectiveTesterCode, 'HAINN');

      final String code = original.exportShareCode();
      final SavedTestCaseModel? imported =
          SavedTestCaseModel.tryImportShareCode(code);
      expect(imported, isNotNull);
      expect(imported!.businessType, 'F&B');
      expect(imported.squad, 'sales');
      expect(imported.feature, 'checkout');
      expect(imported.testerCode, 'HAINN');
    });
  });

  group('ScreenCatalogStore', () {
    test('loads screenCatalog from bundle JSON and computes hidden diff', () {
      final ScreenCatalogStore store = ScreenCatalogStore();
      store.loadFromBundleJson('''
{
  "schemaVersion": 1,
  "screenCatalog": {
    "/~AREA/RESERVATIONMAIN": [
      {"id": "area_btn_add", "label": "Thêm lịch hẹn"},
      {"id": "area_btn_delete", "label": "Xoá lịch hẹn", "scope": "dialog"},
      {"id": "area_banner_setup", "label": "Thiết lập ngay"}
    ]
  }
}
''');
      expect(store.routeCount, 1);
      final List<ScreenCatalogEntry> hidden = store.hiddenEntriesForRoute(
        route: '/~AREA/RESERVATIONMAIN',
        visibleIds: const <String>['area_btn_add'],
      );
      expect(hidden.length, 2);
      expect(hidden.first.id, 'area_btn_delete');
      expect(hidden.first.scope, 'dialog');
      expect(hidden.last.id, 'area_banner_setup');
    });
  });
}
