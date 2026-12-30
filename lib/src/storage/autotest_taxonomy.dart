import 'dart:convert';

/// Project-supplied display order for Squads and Business Types, loaded
/// dynamically from `autotest_bundle.json` (`"taxonomy"`) or host config so
/// `autotest_kit` stays 100% project-agnostic.
class AutoTestTaxonomyConfig {
  const AutoTestTaxonomyConfig({
    this.squadOrder = const <String>[],
    this.businessTypes = const <String>[],
  });

  final List<String> squadOrder;
  final List<String> businessTypes;

  int compareSquads(String a, String b) {
    final int ia = squadOrder.indexOf(a);
    final int ib = squadOrder.indexOf(b);
    if (ia != -1 && ib != -1) return ia.compareTo(ib);
    if (ia != -1) return -1;
    if (ib != -1) return 1;
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  static AutoTestTaxonomyConfig fromBundleJson(String rawJson) {
    final String trimmed = rawJson.trim();
    if (trimmed.isEmpty) return const AutoTestTaxonomyConfig();
    try {
      final Object? decoded = jsonDecode(trimmed);
      if (decoded is! Map<Object?, Object?>) {
        return const AutoTestTaxonomyConfig();
      }
      final Object? rawTax = decoded['taxonomy'];
      if (rawTax is! Map<Object?, Object?>) {
        return const AutoTestTaxonomyConfig();
      }
      List<String> strList(Object? raw) {
        if (raw is! List<Object?>) return const <String>[];
        return raw
            .map((Object? e) => e?.toString().trim() ?? '')
            .where((String s) => s.isNotEmpty)
            .toList(growable: false);
      }

      return AutoTestTaxonomyConfig(
        squadOrder: strList(rawTax['squads']),
        businessTypes: strList(rawTax['businessTypes']),
      );
    } on Object {
      return const AutoTestTaxonomyConfig();
    }
  }
}

/// Standardized taxonomy & code normalizer for `autotest_kit` test cases.
///
/// Contains zero project-specific labels: squads & business types come from the
/// host project's bundle (`taxonomy`) or YAML/JSON metadata.
class AutoTestTaxonomy {
  const AutoTestTaxonomy._();

  static final RegExp _testerCodeRe = RegExp(r'^[A-Z0-9]{2,12}$');
  static final RegExp _nonAsciiA = RegExp(r'[àáạảãâầấậẩẫăằắặẳẵ]');
  static final RegExp _nonAsciiE = RegExp(r'[èéẹẻẽêềếệểễ]');
  static final RegExp _nonAsciiI = RegExp(r'[ìíịỉĩ]');
  static final RegExp _nonAsciiO = RegExp(r'[òóọỏõôồốộổỗơờớợởỡ]');
  static final RegExp _nonAsciiU = RegExp(r'[ùúụủũưừứựửữ]');
  static final RegExp _nonAsciiY = RegExp(r'[ỳýỵỷỹ]');
  static final RegExp _nonAsciiD = RegExp(r'[đ]');

  /// Strips Vietnamese diacritics and converts [raw] into an uppercase
  /// alphanumeric tester code (`2..12` chars), e.g. `"Nguyễn Hải"` -> `"NGUYENHAI"`.
  static String normalizeTesterCode(String raw) {
    final String lower = raw.trim().toLowerCase();
    if (lower.isEmpty) return '';
    final String ascii = lower
        .replaceAll(_nonAsciiA, 'a')
        .replaceAll(_nonAsciiE, 'e')
        .replaceAll(_nonAsciiI, 'i')
        .replaceAll(_nonAsciiO, 'o')
        .replaceAll(_nonAsciiU, 'u')
        .replaceAll(_nonAsciiY, 'y')
        .replaceAll(_nonAsciiD, 'd')
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (ascii.length > 12) return ascii.substring(0, 12);
    return ascii;
  }

  /// Returns `true` when [code] satisfies the strict tester code format
  /// (`2..12` uppercase letters/digits, no spaces or diacritics).
  static bool isValidTesterCode(String code) =>
      _testerCodeRe.hasMatch(code.trim());

  /// Attempts to extract an embedded tester code from a [caseCode] formatted as
  /// `<TASK>_<TESTER>_<NN>_...` or containing `@<TESTER>`.
  static String extractTesterCodeFromCaseCode(String caseCode) {
    final String trimmed = caseCode.trim();
    if (trimmed.isEmpty) return '';
    final RegExpMatch? atMatch =
        RegExp(r'@([A-Za-z0-9]{2,12})\b').firstMatch(trimmed);
    if (atMatch != null) {
      return normalizeTesterCode(atMatch.group(1) ?? '');
    }
    final List<String> parts = trimmed.split('_');
    for (var i = 1; i < parts.length - 1; i++) {
      final String next = parts[i + 1];
      if (RegExp(r'^\d{2,3}$').hasMatch(next)) {
        final String candidate = parts[i].trim();
        if (RegExp(r'^[A-Z]{2,10}[0-9]{0,2}$').hasMatch(candidate) &&
            candidate != 'TC' &&
            candidate != 'TPL') {
          return candidate;
        }
      }
    }
    return '';
  }

  /// Extracts a human-friendly feature name from [feature] or falls back to
  /// [groupName] (e.g. `product/product_management` -> `product_management`).
  static String resolveFeature({
    required String feature,
    required String groupName,
  }) {
    final String f = feature.trim();
    if (f.isNotEmpty) return f;
    final String g = groupName.trim();
    if (g.isEmpty) return '';
    final List<String> parts = g.split('/');
    return parts.last.trim();
  }

  /// Extracts a squad/module key from [squad] or falls back to the first path
  /// segment of [groupName] (e.g. `sales/checkout` -> `sales`).
  static String resolveSquad({
    required String squad,
    required String groupName,
  }) {
    final String s = squad.trim();
    if (s.isNotEmpty) return s;
    final String g = groupName.trim();
    if (g.isEmpty || !g.contains('/')) return '';
    return g.split('/').first.trim();
  }
}
