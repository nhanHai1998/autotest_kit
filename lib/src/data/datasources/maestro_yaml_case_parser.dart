import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

part 'maestro_yaml_case_parser_state.dart';
part 'maestro_yaml_case_parser_flusher.dart';
part 'maestro_yaml_case_parser_line_handler.dart';
part 'maestro_yaml_case_parser_options.dart';
part 'maestro_yaml_case_parser_utils.dart';

/// What the parser could NOT turn into replayable steps. Surfaced to QA so a
/// case never looks "passed" while silently missing assertions.
class MaestroParseReport {
  MaestroParseReport();

  /// Top-level commands that are not supported (e.g. `captureId`, `repeat`).
  final Set<String> ignoredCommands = <String>{};

  /// Unsupported options of supported commands (e.g. `assertApiResponse.equalsText`).
  final Set<String> ignoredOptions = <String>{};

  /// `runFlow` targets whose file content was not available (not inlined).
  final Set<String> missingSubflows = <String>{};

  bool get hasWarnings =>
      ignoredCommands.isNotEmpty ||
      ignoredOptions.isNotEmpty ||
      missingSubflows.isNotEmpty;

  /// Human readable (Vietnamese) one-line-per-issue summary.
  List<String> describe() => <String>[
        for (final String c in ignoredCommands) 'Lệnh chưa hỗ trợ, bị bỏ qua: $c',
        for (final String o in ignoredOptions) 'Tuỳ chọn chưa hỗ trợ, bị bỏ qua: $o',
        for (final String f in missingSubflows)
          'Thiếu file subflow (runFlow không được chạy): $f',
      ];
}

/// Result of [MaestroYamlCaseParser.parseWithReport].
class MaestroParseResult {
  const MaestroParseResult({required this.caseModel, required this.report});

  final SavedTestCaseModel? caseModel;
  final MaestroParseReport report;
}

/// Lightweight zero-dependency parser that turns Maestro `.yaml`/`.yml` flow
/// files (from GitLab/GitHub or build-time bundles) into executable
/// [SavedTestCaseModel] instances for the on-device `InAppReplayEngine`.
///
/// Supports:
/// - Metadata comments: `# Title:`, `# Case:`, `# Route:`, `# Expected:`, `# Role:`
/// - Header `env:` default variables
/// - Recursive `runFlow:` inlining via [referencedFiles] (e.g. `../../subflows/...`)
/// - `tapOn`, `inputText`, `assertVisible`, `assertNotVisible`, `extendedWaitUntil`
/// - `captureVar` (`name`, `id`) & `assertFormula` (`id`, `expr`, `tolerance`)
/// - `optional: true`, `timeout: <ms>`, `back` / `pressKey: back`, `scroll`, `hideKeyboard`
/// - 2-level group extraction (`flows/<submodule>/<feature>/file.yaml` -> `<submodule>/<feature>`)
class MaestroYamlCaseParser {
  const MaestroYamlCaseParser._();

  /// Parses a Maestro YAML flow string into a [SavedTestCaseModel].
  /// Returns `null` if no replayable actions are found.
  ///
  /// Pass [referencedFiles] (normalized repo-relative path -> YAML content) to
  /// automatically inline nested `runFlow:` calls (such as `../../subflows/...`).
  static SavedTestCaseModel? parse({
    required String yamlText,
    required String filePath,
    Map<String, String> referencedFiles = const <String, String>{},
  }) {
    return parseWithReport(
      yamlText: yamlText,
      filePath: filePath,
      referencedFiles: referencedFiles,
    ).caseModel;
  }

  /// Same as [parse] but also reports every command / option / subflow that
  /// was dropped, so callers can warn QA instead of failing silently.
  static MaestroParseResult parseWithReport({
    required String yamlText,
    required String filePath,
    Map<String, String> referencedFiles = const <String, String>{},
  }) {
    final MaestroParseReport report = MaestroParseReport();
    final DateTime baseTime = DateTime.now();
    final Map<String, String> normalizedRefs = <String, String>{};
    for (final MapEntry<String, String> e in referencedFiles.entries) {
      normalizedRefs[_normalizePath(e.key)] = e.value;
    }

    final _ParsedFlow parsed = _parseMaestroFlowInternal(
      yamlText: yamlText,
      filePath: _normalizePath(filePath),
      referencedFiles: normalizedRefs,
      visitedPaths: <String>{_normalizePath(filePath)},
      depth: 0,
      baseTime: baseTime,
      report: report,
    );

    if (parsed.steps.isEmpty) {
      return MaestroParseResult(caseModel: null, report: report);
    }

    // Re-index steps sequentially 1..N after inlining any runFlow subflows.
    final List<RecordedStepModel> indexedSteps = <RecordedStepModel>[];
    for (var i = 0; i < parsed.steps.length; i++) {
      indexedSteps.add(parsed.steps[i].copyWith(stepIndex: i + 1));
    }

    final String fileName = _fileStem(filePath);
    final String groupName = extractGroupName(filePath);
    final SavedTestCaseModel model = SavedTestCaseModel(
      id: 'git_${_slug(filePath)}',
      caseCode: parsed.caseCode.isNotEmpty
          ? parsed.caseCode
          : fileName.toUpperCase(),
      title: parsed.title.isNotEmpty ? parsed.title : _humanizeName(fileName),
      expectedResult: parsed.expected,
      createdAtIso: baseTime.toIso8601String(),
      steps: List<RecordedStepModel>.unmodifiable(indexedSteps),
      route: parsed.startRoute,
      sourcePath: filePath,
      groupName: groupName,
      envVariables: Map<String, String>.unmodifiable(parsed.envVariables),
      requiredRole: parsed.requiredRole,
    );
    return MaestroParseResult(caseModel: model, report: report);
  }

  /// Resolves a relative path (e.g. `../../subflows/dismiss.yaml`) against
  /// [baseFilePath] (e.g. `flows/product/product_management/01.yaml`).
  static String resolveRelativePath({
    required String baseFilePath,
    required String relativePath,
  }) {
    final String rel = relativePath.trim().replaceAll('\\', '/');
    if (rel.startsWith('/')) {
      return _normalizePath(rel.substring(1));
    }
    final List<String> baseParts = _normalizePath(baseFilePath).split('/');
    if (baseParts.isNotEmpty) {
      baseParts.removeLast(); // Drop file name, keep directory segments.
    }
    final List<String> combined = <String>[...baseParts, ...rel.split('/')];
    final List<String> stack = <String>[];
    for (final String seg in combined) {
      if (seg.isEmpty || seg == '.') continue;
      if (seg == '..') {
        if (stack.isNotEmpty) stack.removeLast();
      } else {
        stack.add(seg);
      }
    }
    return stack.join('/');
  }

  /// Extracts a clean group label from a flow path:
  /// - `flows/product/product_management/01.yaml` -> `product/product_management`
  /// - `flows/voucher/01.yaml` -> `voucher`
  /// - `01.yaml` -> `git`
  static String extractGroupName(String path) {
    final List<String> segs = _normalizePath(path)
        .split('/')
        .where((String s) => s.isNotEmpty)
        .toList();
    if (segs.length <= 1) return 'git';
    // Drop filename.
    final List<String> dirs = segs.sublist(0, segs.length - 1);
    // Drop leading 'flows' root container if present.
    final List<String> trimmed =
        dirs.isNotEmpty && dirs.first.toLowerCase() == 'flows'
            ? dirs.sublist(1)
            : dirs;
    if (trimmed.isEmpty) return 'git';
    if (trimmed.length >= 2) {
      return '${trimmed[trimmed.length - 2]}/${trimmed.last}';
    }
    return trimmed.last;
  }
}
