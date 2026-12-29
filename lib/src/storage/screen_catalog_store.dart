import 'dart:convert';

/// A single static UI key entry parsed from repo `screen_maps/**/*.md` and
/// bundled into `autotest_bundle.json` under `screenCatalog`.
class ScreenCatalogEntry {
  const ScreenCatalogEntry({
    required this.id,
    this.label = '',
    this.scope = '',
  });

  final String id;
  final String label;
  final String scope;

  String get displayLabel => label.isNotEmpty ? label : id;
}

/// In-memory index of static per-route Semantics Keys from repo `screen_maps/`.
///
/// Lets QA see elements that exist in code for the current screen but are
/// **currently hidden** (e.g. setup banners, conditional buttons, dialogs),
/// so they can assert `notVisible` or add optional steps in 1 tap without
/// resetting account data.
class ScreenCatalogStore {
  final Map<String, List<ScreenCatalogEntry>> _byRoute =
      <String, List<ScreenCatalogEntry>>{};

  bool get isEmpty => _byRoute.isEmpty;
  int get routeCount => _byRoute.length;

  static String _normRoute(String route) {
    final String trimmed = route.trim().toLowerCase();
    if (trimmed.isEmpty) return '';
    final String noQuery = trimmed.split('?').first;
    if (noQuery.length > 1 && noQuery.endsWith('/')) {
      return noQuery.substring(0, noQuery.length - 1);
    }
    return noQuery;
  }

  /// Parses the optional `"screenCatalog"` map from a bundled JSON asset.
  void loadFromBundleJson(String rawJson) {
    final String trimmed = rawJson.trim();
    if (trimmed.isEmpty) return;
    try {
      final Object? decoded = jsonDecode(trimmed);
      if (decoded is! Map<Object?, Object?>) return;
      final Object? rawCatalog = decoded['screenCatalog'];
      if (rawCatalog is! Map<Object?, Object?>) return;
      _byRoute.clear();
      for (final MapEntry<Object?, Object?> e in rawCatalog.entries) {
        final String routeKey = _normRoute(e.key?.toString() ?? '');
        if (routeKey.isEmpty || e.value is! List<Object?>) continue;
        final List<ScreenCatalogEntry> items = <ScreenCatalogEntry>[];
        for (final Object? rawItem in e.value! as List<Object?>) {
          if (rawItem is! Map<Object?, Object?>) continue;
          final String id = rawItem['id']?.toString().trim() ?? '';
          if (id.isEmpty) continue;
          items.add(
            ScreenCatalogEntry(
              id: id,
              label: rawItem['label']?.toString().trim() ?? '',
              scope: rawItem['scope']?.toString().trim() ?? '',
            ),
          );
        }
        if (items.isNotEmpty) {
          _byRoute[routeKey] = List<ScreenCatalogEntry>.unmodifiable(items);
        }
      }
    } on Object {
      // Ignore malformed catalog silently.
    }
  }

  /// Registers entries programmatically (useful for tests or host-app hooks).
  void setEntriesForRoute({
    required String route,
    required List<ScreenCatalogEntry> entries,
  }) {
    final String key = _normRoute(route);
    if (key.isEmpty) return;
    _byRoute[key] = List<ScreenCatalogEntry>.unmodifiable(entries);
  }

  void clear() => _byRoute.clear();

  /// Returns all known catalog entries for [route].
  List<ScreenCatalogEntry> entriesForRoute(String route) {
    final String key = _normRoute(route);
    if (key.isEmpty) return const <ScreenCatalogEntry>[];
    final List<ScreenCatalogEntry>? exact = _byRoute[key];
    if (exact != null) return exact;
    // Fallback suffix match (e.g. `/~AREA/RESERVATIONMAIN` vs `reservationmain`)
    for (final MapEntry<String, List<ScreenCatalogEntry>> e
        in _byRoute.entries) {
      if (e.key.endsWith(key) || key.endsWith(e.key)) {
        return e.value;
      }
    }
    return const <ScreenCatalogEntry>[];
  }

  /// Returns entries defined in code for [route] that are NOT currently
  /// present in [visibleIds] (the diff: hidden / conditional elements).
  List<ScreenCatalogEntry> hiddenEntriesForRoute({
    required String route,
    required Iterable<String> visibleIds,
  }) {
    final List<ScreenCatalogEntry> all = entriesForRoute(route);
    if (all.isEmpty) return const <ScreenCatalogEntry>[];
    final Set<String> visible = visibleIds
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toSet();
    return all
        .where((ScreenCatalogEntry e) => !visible.contains(e.id))
        .toList();
  }
}
