import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/presentation/views/saved_cases/controllers/saved_cases_controller.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

void main() {
  group('v0.11.0 On-Device Tester UX', () {
    test('ReportChannelModel.matchesRoute matches moduleTags cleanly', () {
      const ReportChannelModel billCh = ReportChannelModel(
        id: 'ch_bill',
        kind: ReportChannelKind.discord,
        name: 'Dev Bán Hàng',
        url: 'https://discord.com/api/webhooks/1/a',
        moduleTags: 'bill, order, payment',
      );
      expect(billCh.matchesRoute('/~APP_ORDER/CREATEORDER'), isTrue);
      expect(billCh.matchesRoute('/~BILL/SPLIT'), isTrue);
      expect(billCh.matchesRoute('/~PRODUCT/LIST'), isFalse);

      final ReportChannelModel restored =
          ReportChannelModel.fromJson(billCh.toJson());
      expect(restored.moduleTags, 'bill, order, payment');
    });

    test('SavedCasesStore tracks previousStatus & lastTestedVersion for regression badges', () async {
      final Directory tmp = Directory.systemTemp.createTempSync('atk_v11_');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });
      final AutoTestKitConfig cfg = AutoTestKitConfig(
        enabled: true,
        storageDirectoryProvider: () async => tmp,
      );
      final SavedCasesStore store = SavedCasesStore(cfg);
      await store.init(cfg);

      const SavedTestCaseModel item = SavedTestCaseModel(
        id: 'tc_reg',
        caseCode: 'TC_REG',
        title: 'Regression check',
        expectedResult: 'OK',
        createdAtIso: '2026-12-19T00:00:00Z',
        steps: <RecordedStepModel>[],
      );
      await store.upsert(item);

      // Build #425 passes.
      await store.updateVerdict(
        id: 'tc_reg',
        status: SavedCaseStatus.passed,
        appVersion: '#425',
      );
      SavedTestCaseModel c = store.cases.value.first;
      expect(c.status, SavedCaseStatus.passed);
      expect(c.lastTestedVersion, '#425');
      expect(c.isNewRegression, isFalse);

      // Build #426 fails -> flagged as NEW regression!
      await store.updateVerdict(
        id: 'tc_reg',
        status: SavedCaseStatus.failed,
        note: 'Sai tiền',
        appVersion: '#426',
      );
      c = store.cases.value.first;
      expect(c.isNewRegression, isTrue);
      expect(c.isNewlyFixed, isFalse);
      expect(c.lastTestedVersion, '#426');

      // Build #427 passes -> flagged as NEWLY FIXED!
      await store.updateVerdict(
        id: 'tc_reg',
        status: SavedCaseStatus.passed,
        appVersion: '#427',
      );
      c = store.cases.value.first;
      expect(c.isNewlyFixed, isTrue);
      expect(c.isNewRegression, isFalse);
      expect(c.lastTestedVersion, '#427');
    });

    test('SavedCasesController filters contextual Màn này cases', () async {
      final Directory tmp = Directory.systemTemp.createTempSync('atk_route_');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });
      final AutoTestKitConfig cfg = AutoTestKitConfig(
        enabled: true,
        storageDirectoryProvider: () async => tmp,
      );
      final SavedCasesStore store = SavedCasesStore(cfg);
      await store.init(cfg);
      await store.upsert(
        const SavedTestCaseModel(
          id: 'c_bill',
          caseCode: 'TC_BILL',
          title: 'Tạo đơn',
          expectedResult: '',
          createdAtIso: '2026-12-19T00:00:00Z',
          route: '/~BILL/CREATE',
          steps: <RecordedStepModel>[],
        ),
      );
      await store.upsert(
        const SavedTestCaseModel(
          id: 'c_prod',
          caseCode: 'TC_PROD',
          title: 'Lọc SP',
          expectedResult: '',
          createdAtIso: '2026-12-19T00:00:00Z',
          route: '/~PRODUCT/LIST',
          steps: <RecordedStepModel>[],
        ),
      );

      final SavedCasesRepositoryImpl repo =
          SavedCasesRepositoryImpl(store: store);
      final SavedCasesController ctrl = SavedCasesController(
        repository: repo,
        importUseCase: ImportSavedCasesUseCase(repo),
        backupUseCase: const BackupSavedCasesUseCase(),
        deleteStepsUseCase: DeleteSavedCaseStepsUseCase(repo),
        shareUseCase: const ShareSavedCaseUseCase(),
        currentRoute: '/~BILL/CREATE',
      );
      addTearDown(ctrl.dispose);

      expect(ctrl.currentRouteCount, 1);
      expect(ctrl.filteredCases.length, 2);

      ctrl.toggleCurrentRouteOnly();
      expect(ctrl.onlyCurrentRoute, isTrue);
      expect(ctrl.filteredCases.length, 1);
      expect(ctrl.filteredCases.first.id, 'c_bill');
    });
  });
}
