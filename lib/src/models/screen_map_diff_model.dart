import 'package:autotest_kit/src/models/screen_snapshot_model.dart';

/// Represents a static label/text mismatch between a stored Baseline screen map
/// and the current live screen for the exact same Semantics Key.
class ScreenLabelChangeModel {
  const ScreenLabelChangeModel({
    required this.key,
    required this.baselineLabel,
    required this.currentLabel,
  });

  final String key;
  final String baselineLabel;
  final String currentLabel;
}

/// Pure, strongly-typed diff result comparing a live [ScreenSnapshotModel]
/// against its saved Baseline snapshot for the same route/screen.
class ScreenMapDiffModel {
  const ScreenMapDiffModel({
    required this.screenKey,
    required this.hasBaseline,
    required this.baselineKeyCount,
    required this.currentKeyCount,
    this.missingKeys = const <String>[],
    this.changedLabels = const <ScreenLabelChangeModel>[],
    this.addedKeys = const <String>[],
  });

  /// Compares [current] against [baseline] (if any).
  factory ScreenMapDiffModel.compare({
    required ScreenSnapshotModel current,
    ScreenSnapshotModel? baseline,
  }) {
    if (baseline == null) {
      return ScreenMapDiffModel(
        screenKey: current.screenKey,
        hasBaseline: false,
        baselineKeyCount: 0,
        currentKeyCount: current.keys.length,
        addedKeys: List<String>.unmodifiable(
          current.keys.keys.toList()..sort(),
        ),
      );
    }

    final List<String> missing = <String>[];
    final List<ScreenLabelChangeModel> changed = <ScreenLabelChangeModel>[];
    final List<String> added = <String>[];

    for (final MapEntry<String, String> baseEntry in baseline.keys.entries) {
      final String k = baseEntry.key;
      final String baseVal = baseEntry.value.trim();
      if (!current.keys.containsKey(k)) {
        missing.add(k);
        continue;
      }
      final String curVal = (current.keys[k] ?? '').trim();
      // Only flag label drift when baseline had a non-empty static label and
      // current screen changed/emptied it.
      if (baseVal.isNotEmpty && baseVal != curVal) {
        changed.add(
          ScreenLabelChangeModel(
            key: k,
            baselineLabel: baseVal,
            currentLabel: curVal,
          ),
        );
      }
    }

    for (final String k in current.keys.keys) {
      if (!baseline.keys.containsKey(k)) {
        added.add(k);
      }
    }

    missing.sort();
    added.sort();
    changed.sort(
      (ScreenLabelChangeModel a, ScreenLabelChangeModel b) =>
          a.key.compareTo(b.key),
    );

    return ScreenMapDiffModel(
      screenKey: current.screenKey,
      hasBaseline: true,
      baselineKeyCount: baseline.keys.length,
      currentKeyCount: current.keys.length,
      missingKeys: List<String>.unmodifiable(missing),
      changedLabels: List<ScreenLabelChangeModel>.unmodifiable(changed),
      addedKeys: List<String>.unmodifiable(added),
    );
  }

  final String screenKey;
  final bool hasBaseline;
  final int baselineKeyCount;
  final int currentKeyCount;
  final List<String> missingKeys;
  final List<ScreenLabelChangeModel> changedLabels;
  final List<String> addedKeys;

  bool get hasRegression =>
      hasBaseline && (missingKeys.isNotEmpty || changedLabels.isNotEmpty);

  int get regressionCount => missingKeys.length + changedLabels.length;

  /// Compact Vietnamese summary shown on HUD badges & replay reports.
  String get summaryLine {
    if (!hasBaseline) {
      return 'Chưa có Bản chuẩn ($currentKeyCount Key)';
    }
    if (!hasRegression) {
      final String extra =
          addedKeys.isNotEmpty ? ' · +${addedKeys.length} mới' : '';
      return 'Khớp Bản chuẩn ($currentKeyCount/$baselineKeyCount Key$extra)';
    }
    final List<String> parts = <String>[];
    if (missingKeys.isNotEmpty) parts.add('mất ${missingKeys.length} Key');
    if (changedLabels.isNotEmpty) {
      parts.add('lệch ${changedLabels.length} chữ');
    }
    if (addedKeys.isNotEmpty) parts.add('+${addedKeys.length} mới');
    return 'Lệch Bản chuẩn: ${parts.join(', ')}';
  }
}
