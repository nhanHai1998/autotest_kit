/// Standardized taxonomy & code normalizer for `autotest_kit` test cases:
///
/// 4 filter axes:
/// 1. `businessType` (Loại hình): F&B, Bán lẻ, Tạp hoá, Dịch vụ...
/// 2. `squad` (Squad / Team): sales, product, inventory, pos_core...
/// 3. `feature` (Tính năng phát triển): product_management, payment, voucher...
/// 4. `testerCode` (Mã Tester): uppercase alphanumeric `^[A-Z0-9]{2,12}$`
///    (e.g. `HAINN`, `LANNT`, `QA01`), safe for filenames, CI/CD & build filters.
class AutoTestTaxonomy {
  const AutoTestTaxonomy._();

  static const List<String> defaultBusinessTypes = <String>[
    'F&B',
    'Bán lẻ',
    'Tạp hoá',
    'Siêu thị',
    'Dịch vụ',
    'Chung',
  ];

  static final RegExp _testerCodeRe = RegExp(r'^[A-Z0-9]{2,12}$');
  static final RegExp _nonAsciiA = RegExp(r'[àáạảãâầấậẩẫăằắặẳẵ]');
  static final RegExp _nonAsciiE = RegExp(r'[èéẹẻẽêềếệểễ]');
  static final RegExp _nonAsciiI = RegExp(r'[ìíịỉĩ]');
  static final RegExp _nonAsciiO = RegExp(r'[òóọỏõôồốộổỗơờớợởỡ]');
  static final RegExp _nonAsciiU = RegExp(r'[ùúụủũưừứựửữ]');
  static final RegExp _nonAsciiY = RegExp(r'[ỳýỵỷỹ]');
  static final RegExp _nonAsciiD = RegExp(r'[đ]');

  /// Strips Vietnamese diacritics and converts [raw] into an uppercase
  /// alphanumeric tester code (`2..12` chars), e.g. `"Nguyễn Hải"` -> `"NGUYENHAI"`
  /// or `"lan_nt"` -> `"LANNT"`.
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
    // Match pattern like EPM-5475_HAINN_01_slug -> segment right before 2-digit index.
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
