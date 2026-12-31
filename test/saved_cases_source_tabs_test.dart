import 'package:autotest_kit/autotest_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'SavedCasesPage separates Discord/Personal cases from Build-bundled cases via iOS segmented tabs',
    (WidgetTester tester) async {
      await AutoTestKit.init(
        const AutoTestKitConfig(enabled: true, appName: 'EasyPOS'),
      );
      await AutoTestKit.savedCases.clearAll();

      const SavedTestCaseModel bundled = SavedTestCaseModel(
        id: 'bundled_1',
        caseCode: 'TC_BUILD_01',
        title: 'Case đóng gói lúc build',
        expectedResult: 'Pass',
        createdAtIso: '2026-12-30T10:00:00Z',
        sourcePath: 'bundle:sales/tc_build_01.yaml',
        steps: <RecordedStepModel>[],
      );
      const SavedTestCaseModel discordCase = SavedTestCaseModel(
        id: 'discord_1',
        caseCode: 'TC_DISC_01',
        title: 'Case kéo từ Discord',
        expectedResult: 'Pass',
        createdAtIso: '2026-12-30T10:05:00Z',
        sourcePath: 'discord:link',
        steps: <RecordedStepModel>[],
      );

      await AutoTestKit.savedCases.upsert(bundled);
      await AutoTestKit.savedCases.upsert(discordCase);

      expect(bundled.isBundled, isTrue);
      expect(bundled.isPersonalOrDiscord, isFalse);
      expect(discordCase.isFromDiscord, isTrue);
      expect(discordCase.isFromGit, isFalse);
      expect(discordCase.isPersonalOrDiscord, isTrue);

      await tester.pumpWidget(const MaterialApp(home: SavedCasesPage()));
      await tester.pumpAndSettle();

      // Default tab is Discord & Của tôi when personal/Discord cases exist.
      expect(find.text('Discord & Của tôi (1)'), findsOneWidget);
      expect(find.text('Sẵn trong App (1)'), findsOneWidget);
      expect(find.text('Case kéo từ Discord'), findsOneWidget);
      expect(find.text('Case đóng gói lúc build'), findsNothing);

      // Switch to Sẵn trong App tab.
      await tester.tap(find.text('Sẵn trong App (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Case đóng gói lúc build'), findsOneWidget);
      expect(find.text('Case kéo từ Discord'), findsNothing);
    },
  );
}
