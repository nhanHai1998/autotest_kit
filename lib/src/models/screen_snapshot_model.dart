/// Immutable contract snapshot of all visible Semantics keys & static labels
/// captured on a screen (or dialog) during a QA session.
///
/// Used as a golden baseline to detect missing buttons, renamed keys, broken
/// translations, or disappearing UI rows across builds.
class ScreenSnapshotModel {
  const ScreenSnapshotModel({
    required this.screenKey,
    required this.route,
    required this.capturedAtIso,
    required this.trigger,
    this.keys = const <String, String>{},
    this.unkeyedTexts = const <String>[],
    this.rawNodeCount = 0,
  });

  factory ScreenSnapshotModel.fromJson(Map<String, Object?> json) {
    String str(String key) {
      final Object? v = json[key];
      return v is String ? v : '';
    }

    int intVal(String key) {
      final Object? v = json[key];
      return v is int ? v : (v is num ? v.toInt() : 0);
    }

    final Map<String, String> parsedKeys = <String, String>{};
    final Object? rawKeys = json['keys'];
    if (rawKeys is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> e in rawKeys.entries) {
        parsedKeys[e.key.toString()] = e.value?.toString() ?? '';
      }
    }

    final List<String> parsedUnkeyed = <String>[];
    final Object? rawUnkeyed = json['unkeyedTexts'];
    if (rawUnkeyed is List<Object?>) {
      for (final Object? item in rawUnkeyed) {
        if (item is String && item.isNotEmpty) {
          parsedUnkeyed.add(item);
        }
      }
    }

    return ScreenSnapshotModel(
      screenKey: str('screenKey'),
      route: str('route'),
      capturedAtIso: str('capturedAtIso'),
      trigger: str('trigger'),
      keys: Map<String, String>.unmodifiable(parsedKeys),
      unkeyedTexts: List<String>.unmodifiable(parsedUnkeyed),
      rawNodeCount: intVal('rawNodeCount'),
    );
  }

  final String screenKey;
  final String route;
  final String capturedAtIso;
  final String trigger;

  /// Map of normalized Semantics ID -> normalized visible label/value.
  final Map<String, String> keys;

  /// Deduplicated visible static texts that have no Semantics ID yet.
  final List<String> unkeyedTexts;

  final int rawNodeCount;

  /// Merges another snapshot of the same screen (e.g. after scrolling) so keys
  /// seen across the full screen union cleanly.
  ScreenSnapshotModel merge(ScreenSnapshotModel other) {
    final Map<String, String> mergedKeys = <String, String>{...keys};
    for (final MapEntry<String, String> e in other.keys.entries) {
      final String existing = mergedKeys[e.key] ?? '';
      if (existing.isEmpty || (e.value.isNotEmpty && existing == '<EMPTY>')) {
        mergedKeys[e.key] = e.value;
      } else if (!mergedKeys.containsKey(e.key)) {
        mergedKeys[e.key] = e.value;
      }
    }
    final Set<String> mergedUnkeyed = <String>{
      ...unkeyedTexts,
      ...other.unkeyedTexts,
    };
    final List<String> sortedUnkeyed = mergedUnkeyed.toList()..sort();

    return ScreenSnapshotModel(
      screenKey: screenKey,
      route: route,
      capturedAtIso: other.capturedAtIso,
      trigger: other.trigger,
      keys: Map<String, String>.unmodifiable(mergedKeys),
      unkeyedTexts: List<String>.unmodifiable(sortedUnkeyed),
      rawNodeCount:
          other.rawNodeCount > rawNodeCount ? other.rawNodeCount : rawNodeCount,
    );
  }

  Map<String, Object?> toJson() {
    final List<String> sortedKeyNames = keys.keys.toList()..sort();
    final Map<String, String> orderedKeys = <String, String>{
      for (final String k in sortedKeyNames) k: keys[k] ?? '',
    };
    return <String, Object?>{
      'screenKey': screenKey,
      'route': route,
      'capturedAtIso': capturedAtIso,
      'trigger': trigger,
      'keyCount': orderedKeys.length,
      'unkeyedCount': unkeyedTexts.length,
      'rawNodeCount': rawNodeCount,
      'keys': orderedKeys,
      'unkeyedTexts': unkeyedTexts,
    };
  }
}
