import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/domain/repositories/saved_cases_repository.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// One YAML flow parsed from pasted text, ready to be previewed by QA.
class YamlImportEntry {
  const YamlImportEntry({
    required this.path,
    required this.caseModel,
    required this.report,
  });

  /// Virtual repo path (from the `# ===== file: ... =====` separator or
  /// derived from the case code) used for grouping & stable ids.
  final String path;
  final SavedTestCaseModel caseModel;
  final MaestroParseReport report;

  bool get hasWarnings => report.hasWarnings;
}

/// Result of [ImportYamlCasesUseCase.preview].
class YamlImportPreview {
  const YamlImportPreview({
    this.entries = const <YamlImportEntry>[],
    this.unparsedBlocks = 0,
  });

  final List<YamlImportEntry> entries;

  /// Number of pasted blocks that contained no replayable step at all.
  final int unparsedBlocks;

  bool get isEmpty => entries.isEmpty;
  int get warningCount =>
      entries.where((YamlImportEntry e) => e.hasWarnings).length;
}

/// Single-responsibility UseCase: turns YAML text pasted by QA (usually
/// produced by an external AI from `_ai_prompt.md`) into on-device cases.
///
/// Two phases so nothing is saved before QA has seen what was ignored:
/// [preview] (pure, no side effects) then [commit].
class ImportYamlCasesUseCase {
  const ImportYamlCasesUseCase(this._repository);

  final SavedCasesRepository _repository;

  /// Group assigned to cases imported from pasted YAML.
  static const String importGroup = 'ai_import';

  /// Id prefix of cases created by this use case (never touched by Git sync).
  static const String idPrefix = 'yaml_';

  static final RegExp _fileSeparator = RegExp(
    r'^#\s*={3,}\s*file\s*:\s*(.+?)\s*(?:={3,})?\s*$',
    caseSensitive: false,
    multiLine: true,
  );
  static final RegExp _yamlHint = RegExp(
    r'^\s*(?:appId\s*:|---\s*$|-\s+(?:tapOn|inputText|clearAndInputText|'
    r'assertVisible|assertNotVisible|extendedWaitUntil|runFlow|captureVar|'
    r'assertFormula|scrollUntilVisible|back|hideKeyboard)\b)',
    multiLine: true,
  );

  /// Whether [raw] looks like Maestro YAML rather than a URL, share code or JSON.
  static bool looksLikeYaml(String raw) {
    final String t = raw.trim();
    if (t.isEmpty) return false;
    if (t.startsWith('{') ||
        t.startsWith('[') ||
        t.startsWith('http://') ||
        t.startsWith('https://') ||
        t.startsWith('autotestkit://')) {
      return false;
    }
    return _yamlHint.hasMatch(t);
  }

  /// Parses [raw] (one flow, or several split by
  /// `# ===== file: flows/<module>/cases/X.yaml =====`) without saving.
  YamlImportPreview preview(String raw) {
    final List<MapEntry<String, String>> chunks = _split(raw);
    final List<YamlImportEntry> entries = <YamlImportEntry>[];
    int unparsed = 0;
    for (final MapEntry<String, String> chunk in chunks) {
      final MaestroParseResult result = MaestroYamlCaseParser.parseWithReport(
        yamlText: chunk.value,
        filePath: chunk.key,
      );
      final SavedTestCaseModel? parsed = result.caseModel;
      if (parsed == null) {
        unparsed++;
        continue;
      }
      entries.add(
        YamlImportEntry(
          path: chunk.key,
          caseModel: _asLocalCase(parsed, chunk.key),
          report: result.report,
        ),
      );
    }
    return YamlImportPreview(entries: entries, unparsedBlocks: unparsed);
  }

  /// Persists [entries] (upsert by stable id, so re-pasting an edited YAML of
  /// the same case code replaces the previous import).
  Future<List<SavedTestCaseModel>> commit(List<YamlImportEntry> entries) async {
    final List<SavedTestCaseModel> saved = <SavedTestCaseModel>[];
    for (final YamlImportEntry e in entries) {
      saved.add(await _repository.upsert(e.caseModel));
    }
    return saved;
  }

  List<MapEntry<String, String>> _split(String raw) {
    final String text = raw.trim();
    final List<RegExpMatch> seps = _fileSeparator.allMatches(text).toList();
    if (seps.isEmpty) {
      return <MapEntry<String, String>>[
        MapEntry<String, String>(_derivePath(text, 1), text),
      ];
    }
    final List<MapEntry<String, String>> out = <MapEntry<String, String>>[];
    for (int i = 0; i < seps.length; i++) {
      final int start = seps[i].end;
      final int end = i + 1 < seps.length ? seps[i + 1].start : text.length;
      final String body = text.substring(start, end).trim();
      if (body.isEmpty) continue;
      String path = seps[i].group(1)!.trim().replaceAll('\\', '/');
      if (!path.toLowerCase().endsWith('.yaml') &&
          !path.toLowerCase().endsWith('.yml')) {
        path = '$path.yaml';
      }
      out.add(MapEntry<String, String>(path, body));
    }
    return out;
  }

  String _derivePath(String yaml, int index) {
    final RegExpMatch? code = RegExp(
      r'^#\s*case(?:_code)?\s*:\s*(\S+)',
      caseSensitive: false,
      multiLine: true,
    ).firstMatch(yaml);
    final String stem = code != null
        ? code.group(1)!
        : 'case_${DateTime.now().millisecondsSinceEpoch}_$index';
    return 'flows/$importGroup/$stem.yaml';
  }

  SavedTestCaseModel _asLocalCase(SavedTestCaseModel parsed, String path) {
    final String slug =
        path.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    return SavedTestCaseModel(
      id: '$idPrefix$slug',
      caseCode: parsed.caseCode,
      title: parsed.title,
      expectedResult: parsed.expectedResult,
      createdAtIso: parsed.createdAtIso,
      steps: parsed.steps,
      route: parsed.route,
      // Empty on purpose: `isFromGit` is `sourcePath.isNotEmpty`, and these
      // cases are local (never overwritten by Git sync / bundle swap).
      sourcePath: '',
      groupName: parsed.groupName.isNotEmpty && parsed.groupName != 'git'
          ? parsed.groupName
          : importGroup,
      envVariables: parsed.envVariables,
      requiredRole: parsed.requiredRole,
    );
  }
}
