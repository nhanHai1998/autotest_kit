import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const TestAccountProfileModel acc82Admin = TestAccountProfileModel(
    id: 'acc_82',
    label: 'Bán lẻ 82 - Admin',
    environment: '82',
    role: 'Admin',
    username: '09876548899',
  );
  const TestAccountProfileModel accUatFnbCashier = TestAccountProfileModel(
    id: 'acc_uat_fnb',
    label: 'Quán ăn F&B UAT',
    environment: 'UAT',
    role: 'Thu ngân',
    username: '0911222333',
  );

  group('AccountPreflightChecker', () {
    test('returns ok silently when case has no requirements or matches active account',
        () {
      const SavedTestCaseModel genericCase = SavedTestCaseModel(
        id: 'c1',
        caseCode: 'TC_01',
        title: 'Case chung',
        expectedResult: 'OK',
        createdAtIso: '2026-04-15T10:00:00Z',
        steps: <RecordedStepModel>[],
      );
      expect(
        AccountPreflightChecker.check(
          cases: const <SavedTestCaseModel>[genericCase],
          activeAccount: acc82Admin,
          allAccounts: const <TestAccountProfileModel>[acc82Admin],
        ).hasMismatch,
        isFalse,
      );

      const SavedTestCaseModel uatFnbCase = SavedTestCaseModel(
        id: 'c2',
        caseCode: 'TC_UAT_FNB',
        title: 'Bán hàng F&B',
        expectedResult: 'OK',
        createdAtIso: '2026-04-15T10:00:00Z',
        environment: 'UAT',
        requiredRole: 'Thu ngân',
        businessType: 'F&B',
        steps: <RecordedStepModel>[],
      );
      expect(
        AccountPreflightChecker.check(
          cases: const <SavedTestCaseModel>[uatFnbCase],
          activeAccount: accUatFnbCashier,
          allAccounts: const <TestAccountProfileModel>[
            acc82Admin,
            accUatFnbCashier,
          ],
        ).hasMismatch,
        isFalse,
      );
    });

    test('detects mismatch and suggests matching account for 1-tap switch', () {
      const SavedTestCaseModel uatFnbCase = SavedTestCaseModel(
        id: 'c2',
        caseCode: 'TC_UAT_FNB',
        title: 'Bán hàng F&B',
        expectedResult: 'OK',
        createdAtIso: '2026-04-15T10:00:00Z',
        environment: 'UAT',
        requiredRole: 'Thu ngân',
        businessType: 'F&B',
        steps: <RecordedStepModel>[],
      );

      final AccountPreflightResult res = AccountPreflightChecker.check(
        cases: const <SavedTestCaseModel>[uatFnbCase],
        activeAccount: acc82Admin,
        allAccounts: const <TestAccountProfileModel>[
          acc82Admin,
          accUatFnbCashier,
        ],
        liveEnvironment: '82',
      );
      expect(res.hasMismatch, isTrue);
      expect(res.reasons.length, 3);
      expect(res.matchingAccounts, <TestAccountProfileModel>[accUatFnbCashier]);
    });
  });

  testWidgets('showAccountPreflightDialog renders on 360px phone and switches account in 1 tap',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const AccountPreflightResult mismatch = AccountPreflightResult.mismatch(
      reasons: <String>[
        'Case cần môi trường [UAT], nhưng máy đang ở [82].',
        'Case yêu cầu quyền "Thu ngân", hiện tại quyền "Admin".',
      ],
      requiredSummary: 'Môi trường UAT · Quyền Thu ngân',
      matchingAccounts: <TestAccountProfileModel>[accUatFnbCashier],
    );

    AccountPreflightDecision? decision;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  decision = await showAccountPreflightDialog(
                    context: context,
                    result: mismatch,
                    activeAccount: acc82Admin,
                  );
                },
                child: const Text('Check'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Quán ăn F&B UAT'));
    await tester.pumpAndSettle();
    expect(decision?.action, AccountPreflightAction.switchAccount);
    expect(decision?.selectedAccount?.id, 'acc_uat_fnb');
  });
}
