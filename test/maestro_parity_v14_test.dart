import 'package:autotest_kit/autotest_kit.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('v0.14.0 Maestro Parity & Regex Text Matching', () {
    test('parses scrollUntilVisible, clearAndInputText, eraseText & swipe', () {
      const String yaml = '''
appId: vn.softdreams.easypos
---
- tapOn:
    id: "search_box"
- clearAndInputText: "Soju"
- scrollUntilVisible:
    element:
      text: "(?s).*Lẩu Nướng Hà Phong.*"
    direction: DOWN
    maxScrolls: 7
    optional: true
- eraseText
- swipe:
    direction: LEFT
''';
      final SavedTestCaseModel parsed = MaestroYamlCaseParser.parse(
        yamlText: yaml,
        filePath: 'flows/common/demo_scroll.yaml',
      )!;
      expect(parsed.steps.length, 5);

      expect(parsed.steps[1].actionType, RecordedActionType.input);
      expect(parsed.steps[1].textValue, 'Soju');

      final RecordedStepModel scrollStep = parsed.steps[2];
      expect(scrollStep.actionType, RecordedActionType.swipe);
      expect(scrollStep.fallbackLabel, '(?s).*Lẩu Nướng Hà Phong.*');
      expect(scrollStep.swipeDirection, 'down');
      expect(scrollStep.optional, isTrue);
      expect(scrollStep.note, 'scrollUntilVisible:7');

      expect(parsed.steps[3].actionType, RecordedActionType.input);
      expect(parsed.steps[3].textValue, isEmpty);
      expect(parsed.steps[3].note, 'eraseText');

      expect(parsed.steps[4].actionType, RecordedActionType.swipe);
      expect(parsed.steps[4].swipeDirection, 'left');
    });

    test('parses multiline clearAndInputText + extendedWaitUntil gate timeout', () {
      const String yaml = '''
appId: vn.softdreams.easypos.dev
---
- extendedWaitUntil:
    visible:
      id: "account_pagebuilder_tap_tab_create_order"
    timeout: 15000
- clearAndInputText: "tai2602"
''';
      final SavedTestCaseModel parsed = MaestroYamlCaseParser.parse(
        yamlText: yaml,
        filePath: 'flows/auth/00_demo.yaml',
      )!;
      expect(parsed.steps.length, 2);
      expect(parsed.steps[0].timeoutMs, 15000);
      expect(parsed.steps[1].actionType, RecordedActionType.input);
      expect(parsed.steps[1].textValue, 'tai2602');
    });
  });
}
