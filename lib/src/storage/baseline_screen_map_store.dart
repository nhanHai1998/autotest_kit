import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';

/// Persistent on-device store for golden Baseline [ScreenSnapshotModel] maps
/// keyed by route (`screenKey`), enabling automatic UI Key & label regression
/// detection during `Soi Key` and `InAppReplayEngine` runs.
class BaselineScreenMapStore {
  BaselineScreenMapStore(this._config);

  AutoTestKitConfig _config;

  final ValueNotifier<Map<String, ScreenSnapshotModel>> baselines =
      ValueNotifier<Map<String, ScreenSnapshotModel>>(
    const <String, ScreenSnapshotModel>{},
  );

  Future<File?> _resolveFile() async {
    try {
      final Directory dir = await _config.resolveStorageDirectory();
      return File(
        '${dir.path}${Platform.pathSeparator}baseline_screen_maps.json',
      );
    } on Object {
      return null;
    }
  }

  Future<void> init(AutoTestKitConfig config) async {
    _config = config;
    try {
      final File? file = await _resolveFile();
      if (file == null || !file.existsSync()) return;
      final Object? decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map<Object?, Object?>) return;
      final Map<String, ScreenSnapshotModel> loaded =
          <String, ScreenSnapshotModel>{};
      for (final MapEntry<Object?, Object?> e in decoded.entries) {
        final String key = e.key?.toString().trim() ?? '';
        final Object? val = e.value;
        if (key.isEmpty || val is! Map<Object?, Object?>) continue;
        loaded[key] = ScreenSnapshotModel.fromJson(
          val.map(
            (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
          ),
        );
      }
      baselines.value = Map<String, ScreenSnapshotModel>.unmodifiable(loaded);
    } on Object {
      // Ignore corrupt cache cleanly.
    }
  }

  /// Releases in-memory baseline screen maps without deleting disk files.
  void releaseMemory() {
    baselines.value = const <String, ScreenSnapshotModel>{};
  }

  Future<void> _persist(Map<String, ScreenSnapshotModel> map) async {
    baselines.value = Map<String, ScreenSnapshotModel>.unmodifiable(map);
    try {
      final File? file = await _resolveFile();
      if (file == null) return;
      final Map<String, Object?> serialized = <String, Object?>{
        for (final MapEntry<String, ScreenSnapshotModel> e in map.entries)
          e.key: e.value.toJson(),
      };
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(serialized),
      );
    } on Object {
      // Keep in-memory state even if disk write fails in sandboxed tests.
    }
  }

  ScreenSnapshotModel? getForRoute(String route) {
    final String key = route.trim();
    if (key.isEmpty) return null;
    return baselines.value[key];
  }

  /// Compares [current] live snapshot against the saved baseline for its route.
  ScreenMapDiffModel compare(ScreenSnapshotModel current) {
    final ScreenSnapshotModel? base = getForRoute(current.screenKey);
    return ScreenMapDiffModel.compare(current: current, baseline: base);
  }

  /// Saves or updates a single screen's Baseline snapshot.
  Future<void> saveBaseline(ScreenSnapshotModel snapshot) async {
    final String key = snapshot.screenKey.trim();
    if (key.isEmpty) return;
    final Map<String, ScreenSnapshotModel> next =
        Map<String, ScreenSnapshotModel>.from(baselines.value);
    next[key] = snapshot;
    await _persist(next);
  }

  /// Saves multiple Baseline snapshots (e.g. from a recorded Baseline session
  /// or build-time bundled `screenMaps`).
  Future<void> saveMany(
    Map<String, ScreenSnapshotModel> incoming, {
    bool overwriteExisting = true,
  }) async {
    if (incoming.isEmpty) return;
    final Map<String, ScreenSnapshotModel> next =
        Map<String, ScreenSnapshotModel>.from(baselines.value);
    for (final MapEntry<String, ScreenSnapshotModel> e in incoming.entries) {
      final String key = e.key.trim();
      if (key.isEmpty) continue;
      if (overwriteExisting || !next.containsKey(key)) {
        next[key] = e.value;
      }
    }
    await _persist(next);
  }

  Future<void> deleteBaseline(String route) async {
    final String key = route.trim();
    if (!baselines.value.containsKey(key)) return;
    final Map<String, ScreenSnapshotModel> next =
        Map<String, ScreenSnapshotModel>.from(baselines.value)
          ..remove(key);
    await _persist(next);
  }

  Future<void> clearAll() async {
    await _persist(const <String, ScreenSnapshotModel>{});
  }
}
