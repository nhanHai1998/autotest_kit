import 'dart:convert';

import 'package:autotest_kit/src/data/datasources/maestro_yaml_case_parser.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Parses a build-time bundled JSON test suite asset (e.g.
/// `assets/autotest_bundle.json`) so QA receives ready-to-run feature test
/// cases pre-packaged inside the APK/IPA with ZERO GitLab login or setup.
///
/// Supported JSON schema:
/// ```json
/// {
///   "schemaVersion": 1,
///   "features": ["product_management", "voucher"],
///   "files": [
///     { "path": "flows/voucher/01_apply.yaml", "format": "yaml", "content": "..." },
///     { "path": "flows/voucher/02_cancel.json", "format": "json", "content": "{...}" }
///   ],
///   "cases": [ /* optional direct SavedTestCaseModel objects */ ]
/// }
/// ```
class AutoTestBundledSuiteLoader {
  const AutoTestBundledSuiteLoader._();

  static const String bundleSourcePrefix = 'bundle:';

  /// Parses [rawJson] into replayable [SavedTestCaseModel] instances tagged
  /// with `sourcePath: 'bundle:<path>'` so `SavedCasesStore.syncBundledCases`
  /// can cleanly swap feature bundles between builds without touching QA's
  /// locally recorded cases.
  static List<SavedTestCaseModel> parseBundleJson(String rawJson) {
    final String trimmed = rawJson.trim();
    if (trimmed.isEmpty) return const <SavedTestCaseModel>[];

    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on Object {
      return const <SavedTestCaseModel>[];
    }

    if (decoded is List<Object?>) {
      return _parseDirectCaseList(decoded);
    }
    if (decoded is! Map<Object?, Object?>) {
      return const <SavedTestCaseModel>[];
    }

    final String sourceBranch =
        decoded['sourceBranch']?.toString().trim() ?? '';

    final List<SavedTestCaseModel> results = <SavedTestCaseModel>[];
    final Set<String> seenIds = <String>{};

    void addCase(SavedTestCaseModel item) {
      if (item.actionableStepCount == 0) return;
      final String taggedGroup =
          sourceBranch.isNotEmpty && !item.groupName.contains(sourceBranch)
              ? (item.groupName.isNotEmpty
                  ? '${item.groupName} · $sourceBranch'
                  : sourceBranch)
              : item.groupName;
      final SavedTestCaseModel tagged =
          taggedGroup == item.groupName ? item : item.copyWith(groupName: taggedGroup);
      if (seenIds.add(tagged.id)) {
        results.add(tagged);
      }
    }

    // Collect referenced subflows + peer flows so recursive `runFlow:` calls
    // (e.g. `../../subflows/dismiss_android_dialogs.yaml`) inline completely.
    final Map<String, String> referencedFiles = <String, String>{};
    final Object? rawSubflows = decoded['subflows'];
    if (rawSubflows is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> e in rawSubflows.entries) {
        final String k = e.key?.toString().trim() ?? '';
        final String v = e.value?.toString() ?? '';
        if (k.isNotEmpty && v.isNotEmpty) {
          referencedFiles[k] = v;
        }
      }
    }

    // 1. Parse raw embedded `.yaml`/`.yml`/`.json` files from the build script.
    final Object? rawFiles = decoded['files'];
    if (rawFiles is List<Object?>) {
      for (final Object? entry in rawFiles) {
        if (entry is! Map<Object?, Object?>) continue;
        final String path = entry['path']?.toString().trim() ?? '';
        final String content = entry['content']?.toString() ?? '';
        if (path.isNotEmpty && content.isNotEmpty) {
          referencedFiles.putIfAbsent(path, () => content);
        }
      }
      for (final Object? entry in rawFiles) {
        if (entry is! Map<Object?, Object?>) continue;
        final String path = entry['path']?.toString().trim() ?? '';
        final String content = entry['content']?.toString() ?? '';
        final String explicitGroup = entry['group']?.toString().trim() ?? '';
        final String explicitSquad = entry['squad']?.toString().trim() ?? '';
        final String explicitFeature =
            entry['feature']?.toString().trim() ?? '';
        final String explicitBiz =
            entry['businessType']?.toString().trim() ?? '';
        final String explicitTester = AutoTestTaxonomy.normalizeTesterCode(
          entry['testerCode']?.toString() ?? '',
        );
        final String format =
            (entry['format']?.toString().trim().toLowerCase() ?? '');
        if (path.isEmpty || content.trim().isEmpty) continue;

        final String lowerPath = path.toLowerCase();
        final String group = explicitGroup.isNotEmpty
            ? explicitGroup
            : MaestroYamlCaseParser.extractGroupName(path);
        final String taggedSource = '$bundleSourcePrefix$path';

        if (format == 'yaml' ||
            format == 'yml' ||
            lowerPath.endsWith('.yaml') ||
            lowerPath.endsWith('.yml')) {
          final SavedTestCaseModel? parsed = MaestroYamlCaseParser.parse(
            yamlText: content,
            filePath: path,
            referencedFiles: referencedFiles,
          );
          if (parsed != null) {
            addCase(
              SavedTestCaseModel(
                id: 'bundle_${_slug(path)}',
                caseCode: parsed.caseCode,
                title: parsed.title,
                expectedResult: parsed.expectedResult,
                createdAtIso: parsed.createdAtIso,
                steps: parsed.steps,
                route: parsed.route,
                sourcePath: taggedSource,
                groupName: group,
                businessType: explicitBiz.isNotEmpty
                    ? explicitBiz
                    : parsed.businessType,
                squad: explicitSquad.isNotEmpty ? explicitSquad : parsed.squad,
                feature: explicitFeature.isNotEmpty
                    ? explicitFeature
                    : parsed.feature,
                testerCode: explicitTester.isNotEmpty
                    ? explicitTester
                    : parsed.testerCode,
                envVariables: parsed.envVariables,
                requiredRole: parsed.requiredRole,
              ),
            );
          }
        } else if (format == 'json' || lowerPath.endsWith('.json')) {
          final List<SavedTestCaseModel> parsedList =
              SavedTestCaseModel.tryImportMany(content);
          for (var i = 0; i < parsedList.length; i++) {
            final SavedTestCaseModel item = parsedList[i];
            final String suffix = parsedList.length > 1 ? '_$i' : '';
            addCase(
              SavedTestCaseModel(
                id: 'bundle_${_slug(path)}$suffix',
                caseCode: item.caseCode,
                title: item.title,
                expectedResult: item.expectedResult,
                createdAtIso: item.createdAtIso,
                steps: item.steps,
                route: item.route,
                sourcePath: taggedSource,
                groupName: item.groupName.isNotEmpty ? item.groupName : group,
                businessType: item.businessType.isNotEmpty
                    ? item.businessType
                    : explicitBiz,
                squad: item.squad.isNotEmpty ? item.squad : explicitSquad,
                feature:
                    item.feature.isNotEmpty ? item.feature : explicitFeature,
                testerCode: item.testerCode.isNotEmpty
                    ? item.testerCode
                    : explicitTester,
                envVariables: item.envVariables,
                requiredRole: item.requiredRole,
              ),
            );
          }
        }
      }
    }

    // 2. Also support direct pre-serialized `cases` array.
    final Object? rawCases = decoded['cases'];
    if (rawCases is List<Object?>) {
      for (final SavedTestCaseModel c in _parseDirectCaseList(rawCases)) {
        addCase(c);
      }
    }

    return List<SavedTestCaseModel>.unmodifiable(results);
  }

  /// Parses an optional `"screenMaps"` object inside a build-time bundle JSON
  /// (route -> [ScreenSnapshotModel] JSON) so every QA device receives the
  /// team's shared golden Baseline maps automatically on startup.
  static Map<String, ScreenSnapshotModel> parseScreenMapsJson(String rawJson) {
    final String trimmed = rawJson.trim();
    if (trimmed.isEmpty) return const <String, ScreenSnapshotModel>{};
    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on Object {
      return const <String, ScreenSnapshotModel>{};
    }
    if (decoded is! Map<Object?, Object?>) {
      return const <String, ScreenSnapshotModel>{};
    }
    final Object? rawMaps = decoded['screenMaps'] ?? decoded['screens'];
    if (rawMaps is! Map<Object?, Object?>) {
      return const <String, ScreenSnapshotModel>{};
    }
    final Map<String, ScreenSnapshotModel> out =
        <String, ScreenSnapshotModel>{};
    for (final MapEntry<Object?, Object?> e in rawMaps.entries) {
      final String route = e.key?.toString().trim() ?? '';
      final Object? val = e.value;
      if (route.isEmpty || val is! Map<Object?, Object?>) continue;
      out[route] = ScreenSnapshotModel.fromJson(
        val.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        ),
      );
    }
    return Map<String, ScreenSnapshotModel>.unmodifiable(out);
  }

  static List<SavedTestCaseModel> _parseDirectCaseList(List<Object?> list) {
    final List<SavedTestCaseModel> out = <SavedTestCaseModel>[];
    for (final Object? item in list) {
      if (item is! Map<Object?, Object?>) continue;
      final SavedTestCaseModel parsed = SavedTestCaseModel.fromJson(
        item.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        ),
      );
      final String src = parsed.sourcePath.startsWith(bundleSourcePrefix)
          ? parsed.sourcePath
          : '$bundleSourcePrefix${parsed.sourcePath.isNotEmpty ? parsed.sourcePath : parsed.id}';
      final String group = parsed.groupName.isNotEmpty
          ? parsed.groupName
          : _extractGroup(parsed.sourcePath);
      out.add(
        SavedTestCaseModel(
          id: parsed.id.startsWith('bundle_')
              ? parsed.id
              : 'bundle_${_slug(parsed.id)}',
          caseCode: parsed.caseCode,
          title: parsed.title,
          expectedResult: parsed.expectedResult,
          createdAtIso: parsed.createdAtIso,
          steps: parsed.steps,
          route: parsed.route,
          sourcePath: src,
          groupName: group,
          envVariables: parsed.envVariables,
          requiredRole: parsed.requiredRole,
        ),
      );
    }
    return out;
  }

  static String _extractGroup(String path) =>
      MaestroYamlCaseParser.extractGroupName(path);

  static String _slug(String raw) => raw
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}
