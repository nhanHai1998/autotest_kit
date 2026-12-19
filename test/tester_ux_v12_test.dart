import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('v0.12.0 Tester UX', () {
    test(
        'exportTeamConfigCode strips personal testerName & testAccounts and import preserves teammate locals',
        () async {
      AutoTestRuntimeSettings stored = const AutoTestRuntimeSettings(
        testerName: 'Lead QA',
        channels: <ReportChannelModel>[
          ReportChannelModel(
            id: 'ch-bill',
            name: 'Bill Discord',
            kind: ReportChannelKind.discord,
            url: 'https://discord.com/api/webhooks/123/abc',
            moduleTags: 'bill, order',
          ),
        ],
        testAccounts: <TestAccountProfileModel>[
          TestAccountProfileModel(
            id: 'acc-lead',
            label: 'Lead Acc',
            username: 'lead_user',
            password: 'super_secret_password',
          ),
        ],
        activeAccountId: 'acc-lead',
      );

      final AutoTestSettingsController leadCtrl = AutoTestSettingsController(
        readConfig: () => const AutoTestKitConfig(),
        readSettings: () => stored,
        saveSettings: (AutoTestRuntimeSettings next) async {
          stored = next;
        },
      );

      final String teamCode = leadCtrl.exportTeamConfigCode();
      final AutoTestRuntimeSettings? parsed =
          AutoTestRuntimeSettings.tryParseConfigCode(teamCode);
      expect(parsed, isNotNull);
      expect(parsed!.testerName, isEmpty);
      expect(parsed.testAccounts, isEmpty);
      expect(parsed.effectiveChannels.length, 1);
      expect(parsed.effectiveChannels.first.moduleTags, 'bill, order');

      AutoTestRuntimeSettings teammateStored = const AutoTestRuntimeSettings(
        testerName: 'Lan Tester',
        testAccounts: <TestAccountProfileModel>[
          TestAccountProfileModel(
            id: 'acc-lan',
            label: 'Lan Acc',
            username: 'lan_user',
            password: 'lan_password',
          ),
        ],
        activeAccountId: 'acc-lan',
      );

      final AutoTestSettingsController teammateCtrl = AutoTestSettingsController(
        readConfig: () => const AutoTestKitConfig(),
        readSettings: () => teammateStored,
        saveSettings: (AutoTestRuntimeSettings next) async {
          teammateStored = next;
        },
      );

      final String? restoredName =
          await teammateCtrl.importConfigCode(teamCode);
      expect(restoredName, 'Lan Tester');
      expect(teammateCtrl.testerName, 'Lan Tester');
      expect(teammateCtrl.testAccounts.length, 1);
      expect(teammateCtrl.testAccounts.first.username, 'lan_user');
      expect(teammateCtrl.channels.length, 1);
      expect(teammateCtrl.channels.first.name, 'Bill Discord');

      leadCtrl.dispose();
      teammateCtrl.dispose();
    });

    testWidgets(
        'ReplayCompletedCard shows failed case reasons and reruns only failed cases',
        (WidgetTester tester) async {
      const SavedTestCaseModel passCase = SavedTestCaseModel(
        id: 'tc-1',
        caseCode: 'TC_01',
        title: 'Tạo đơn tiền mặt',
        route: '/order',
        expectedResult: 'Tạo thành công',
        createdAtIso: '2026-12-19T00:00:00Z',
        steps: <RecordedStepModel>[],
      );
      const SavedTestCaseModel failCase = SavedTestCaseModel(
        id: 'tc-2',
        caseCode: 'TC_02',
        title: 'Áp voucher CKKM',
        route: '/payment',
        expectedResult: 'Giảm giá đúng',
        createdAtIso: '2026-12-19T00:00:00Z',
        steps: <RecordedStepModel>[],
      );

      const ReplayState state = ReplayState(
        phase: ReplayPhase.completed,
        autoMode: true,
        outcomes: <ReplayCaseOutcome>[
          ReplayCaseOutcome(
            testCase: passCase,
            verdict: SavedCaseStatus.passed,
            stepsExecuted: 5,
            stepsFailed: 0,
            newApiErrors: 0,
            newPayloadErrors: 0,
          ),
          ReplayCaseOutcome(
            testCase: failCase,
            verdict: SavedCaseStatus.failed,
            stepsExecuted: 4,
            stepsFailed: 1,
            newApiErrors: 1,
            newPayloadErrors: 0,
            note: 'Timeout nút Áp dụng',
          ),
        ],
      );

      List<SavedTestCaseModel>? rerunQueue;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: ReplayCompletedCard(
              state: state,
              onRerunFailed: (List<SavedTestCaseModel> cases) {
                rerunQueue = cases;
              },
              onClose: () {},
            ),
          ),
        ),
      );

      expect(find.textContaining('Áp voucher CKKM'), findsOneWidget);
      expect(find.textContaining('Timeout nút Áp dụng'), findsOneWidget);
      expect(find.text('🔄 Chạy lại 1 lỗi'), findsOneWidget);

      await tester.tap(find.text('🔄 Chạy lại 1 lỗi'));
      await tester.pump();
      expect(rerunQueue, isNotNull);
      expect(rerunQueue!.length, 1);
      expect(rerunQueue!.first.id, 'tc-2');
    });
  });
}
