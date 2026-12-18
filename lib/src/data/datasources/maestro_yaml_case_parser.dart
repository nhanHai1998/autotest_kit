import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Lightweight zero-dependency parser that turns Maestro `.yaml`/`.yml` flow
/// files (from GitLab/GitHub test repositories) into executable
/// [SavedTestCaseModel] instances for the on-device `InAppReplayEngine`.
class MaestroYamlCaseParser {
  const MaestroYamlCaseParser._();

  static final RegExp _commentKeyValue = RegExp(
    r'^#\s*(title|case|case_code|route|start_route|expected|role|required_role)\s*:\s*(.+)$',
    caseSensitive: false,
  );
  static final RegExp _inlineIdPattern = RegExp(
    r'''id\s*:\s*["']?([^"',}\s]+)["']?''',
  );
  static final RegExp _inlineTextPattern = RegExp(
    r'''text\s*:\s*["']([^"']+)["']''',
  );

  /// Parses a Maestro YAML flow string into a [SavedTestCaseModel].
  /// Returns `null` if no replayable actions are found.
  static SavedTestCaseModel? parse({
    required String yamlText,
    required String filePath,
  }) {
    final List<String> lines = yamlText.split(RegExp(r'\r?\n'));
    String title = '';
    String caseCode = '';
    String startRoute = '/';
    String expected = '';
    String requiredRole = '';
    final Map<String, String> envVariables = <String, String>{};
    var inHeader = true;
    var inEnvBlock = false;

    final List<RecordedStepModel> steps = <RecordedStepModel>[];
    final DateTime baseTime = DateTime.now();
    var stepIndex = 0;

    void addStep({
      required RecordedActionType actionType,
      String semanticsId = '',
      String fallbackLabel = '',
      String textValue = '',
      String swipeDirection = '',
      AssertRuleType assertRule = AssertRuleType.visible,
      String expectedValue = '',
      String note = '',
    }) {
      stepIndex++;
      steps.add(
        RecordedStepModel(
          stepIndex: stepIndex,
          timestampIso:
              baseTime.add(Duration(milliseconds: stepIndex * 100)).toIso8601String(),
          actionType: actionType,
          route: startRoute,
          semanticsId: semanticsId,
          fallbackLabel: fallbackLabel,
          textValue: textValue,
          missingTestId:
              actionType == RecordedActionType.tap && semanticsId.isEmpty,
          swipeDirection: swipeDirection,
          assertRule: assertRule,
          expectedValue: expectedValue,
          note: note,
        ),
      );
    }

    String? pendingCommand;
    String pendingId = '';
    String pendingText = '';

    void flushPending() {
      if (pendingCommand == null) return;
      final String cmd = pendingCommand!;
      final String id = pendingId.trim();
      final String text = pendingText.trim();
      pendingCommand = null;
      pendingId = '';
      pendingText = '';

      if (cmd == 'tapOn' && (id.isNotEmpty || text.isNotEmpty)) {
        addStep(
          actionType: RecordedActionType.tap,
          semanticsId: id,
          fallbackLabel: text,
        );
      } else if ((cmd == 'assertVisible' || cmd == 'extendedWaitUntil') &&
          (id.isNotEmpty || text.isNotEmpty)) {
        addStep(
          actionType: RecordedActionType.assertPin,
          semanticsId: id,
          fallbackLabel: text,
          assertRule: AssertRuleType.visible,
          expectedValue: text,
        );
      } else if (cmd == 'assertNotVisible' &&
          (id.isNotEmpty || text.isNotEmpty)) {
        addStep(
          actionType: RecordedActionType.assertPin,
          semanticsId: id,
          fallbackLabel: text,
          assertRule: AssertRuleType.notVisible,
          expectedValue: text,
        );
      }
    }

    for (final String rawLine in lines) {
      final String trimmed = rawLine.trim();
      if (trimmed.isEmpty) continue;

      if (trimmed.startsWith('#')) {
        final RegExpMatch? meta = _commentKeyValue.firstMatch(trimmed);
        if (meta != null) {
          final String k = meta.group(1)!.toLowerCase();
          final String v = meta.group(2)!.trim();
          if (k == 'title' && title.isEmpty) title = v;
          if ((k == 'case' || k == 'case_code') && caseCode.isEmpty) {
            caseCode = v;
          }
          if ((k == 'route' || k == 'start_route') && v.isNotEmpty) {
            startRoute = v;
          }
          if (k == 'expected' && expected.isEmpty) expected = v;
          if ((k == 'role' || k == 'required_role') && requiredRole.isEmpty) {
            requiredRole = v;
          }
        }
        continue;
      }

      if (trimmed == '---') {
        inHeader = false;
        inEnvBlock = false;
        flushPending();
        continue;
      }

      if (inHeader) {
        if (trimmed == 'env:') {
          inEnvBlock = true;
          continue;
        }
        if (inEnvBlock) {
          final bool isIndented =
              rawLine.startsWith(' ') || rawLine.startsWith('\t');
          if (!isIndented) {
            inEnvBlock = false;
          } else {
            final int colonIdx = trimmed.indexOf(':');
            if (colonIdx > 0) {
              final String k = trimmed.substring(0, colonIdx).trim();
              final String v = _unquote(trimmed.substring(colonIdx + 1));
              if (k.isNotEmpty) {
                envVariables[k] = v;
              }
            }
            continue;
          }
        }
      }

      if (trimmed.startsWith('- ')) {
        flushPending();
        final String body = trimmed.substring(2).trim();

        if (body == 'back' || body == 'pressKey: back') {
          addStep(
            actionType: RecordedActionType.tap,
            semanticsId: 'back',
            fallbackLabel: 'Quay lại',
            note: 'back',
          );
          continue;
        }
        if (body == 'hideKeyboard') {
          addStep(actionType: RecordedActionType.dismissKeyboard);
          continue;
        }
        if (body == 'scroll' || body.startsWith('scroll:')) {
          addStep(
            actionType: RecordedActionType.swipe,
            swipeDirection: 'up',
          );
          continue;
        }
        if (body.startsWith('inputText:')) {
          final String val = _unquote(body.substring('inputText:'.length));
          if (val.isNotEmpty) {
            addStep(
              actionType: RecordedActionType.input,
              textValue: val,
            );
          }
          continue;
        }
        if (body.startsWith('tapOn:')) {
          final String rest = body.substring('tapOn:'.length).trim();
          if (rest.isEmpty) {
            pendingCommand = 'tapOn';
          } else {
            _emitInlineTarget(
              rest: rest,
              actionType: RecordedActionType.tap,
              emit: addStep,
            );
          }
          continue;
        }
        if (body.startsWith('assertVisible:')) {
          final String rest = body.substring('assertVisible:'.length).trim();
          if (rest.isEmpty) {
            pendingCommand = 'assertVisible';
          } else {
            _emitInlineTarget(
              rest: rest,
              actionType: RecordedActionType.assertPin,
              assertRule: AssertRuleType.visible,
              emit: addStep,
            );
          }
          continue;
        }
        if (body.startsWith('assertNotVisible:')) {
          final String rest =
              body.substring('assertNotVisible:'.length).trim();
          if (rest.isEmpty) {
            pendingCommand = 'assertNotVisible';
          } else {
            _emitInlineTarget(
              rest: rest,
              actionType: RecordedActionType.assertPin,
              assertRule: AssertRuleType.notVisible,
              emit: addStep,
            );
          }
          continue;
        }
        if (body.startsWith('extendedWaitUntil:')) {
          pendingCommand = 'extendedWaitUntil';
          continue;
        }
        continue;
      }

      if (pendingCommand != null) {
        if (trimmed.startsWith('id:')) {
          pendingId = _unquote(trimmed.substring(3));
        } else if (trimmed.startsWith('text:')) {
          pendingText = _unquote(trimmed.substring(5));
        } else if (trimmed.startsWith('visible:')) {
          final String rest = trimmed.substring('visible:'.length).trim();
          if (rest.isNotEmpty) {
            final RegExpMatch? idMatch = _inlineIdPattern.firstMatch(rest);
            if (idMatch != null) {
              pendingId = idMatch.group(1)!.trim();
            } else {
              pendingText = _unquote(rest);
            }
          }
        }
      }
    }
    flushPending();

    if (steps.isEmpty) return null;

    final String fileName = _fileStem(filePath);
    final String groupName = _extractGroupName(filePath);
    return SavedTestCaseModel(
      id: 'git_${_slug(filePath)}',
      caseCode: caseCode.isNotEmpty ? caseCode : fileName.toUpperCase(),
      title: title.isNotEmpty ? title : _humanizeName(fileName),
      expectedResult: expected,
      createdAtIso: baseTime.toIso8601String(),
      steps: List<RecordedStepModel>.unmodifiable(steps),
      route: startRoute,
      sourcePath: filePath,
      groupName: groupName,
      envVariables: Map<String, String>.unmodifiable(envVariables),
      requiredRole: requiredRole,
    );
  }

  static void _emitInlineTarget({
    required String rest,
    required RecordedActionType actionType,
    AssertRuleType assertRule = AssertRuleType.visible,
    required void Function({
      required RecordedActionType actionType,
      String semanticsId,
      String fallbackLabel,
      String textValue,
      String swipeDirection,
      AssertRuleType assertRule,
      String expectedValue,
      String note,
    }) emit,
  }) {
    final RegExpMatch? idMatch = _inlineIdPattern.firstMatch(rest);
    final RegExpMatch? textMatch = _inlineTextPattern.firstMatch(rest);
    if (idMatch != null || textMatch != null) {
      final String id = idMatch?.group(1)?.trim() ?? '';
      final String text = textMatch?.group(1)?.trim() ?? '';
      emit(
        actionType: actionType,
        semanticsId: id,
        fallbackLabel: text,
        assertRule: assertRule,
        expectedValue:
            actionType == RecordedActionType.assertPin ? text : '',
      );
      return;
    }
    final String literal = _unquote(rest);
    if (literal.isNotEmpty) {
      emit(
        actionType: actionType,
        fallbackLabel: literal,
        assertRule: assertRule,
        expectedValue:
            actionType == RecordedActionType.assertPin ? literal : '',
      );
    }
  }

  static String _unquote(String raw) {
    String s = raw.trim();
    if (s.length >= 2 &&
        ((s.startsWith('"') && s.endsWith('"')) ||
            (s.startsWith("'") && s.endsWith("'")))) {
      s = s.substring(1, s.length - 1);
    }
    return s.trim();
  }

  static String _fileStem(String path) {
    final String name = path.split('/').last;
    final int dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  static String _extractGroupName(String path) {
    final List<String> segs =
        path.split('/').where((String s) => s.isNotEmpty).toList();
    if (segs.length >= 2) {
      return segs[segs.length - 2];
    }
    return 'git';
  }

  static String _humanizeName(String stem) {
    return stem
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _slug(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
}
