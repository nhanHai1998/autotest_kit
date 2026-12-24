part of 'saved_test_case_model.dart';

String _suggestCaseCode({
  required String title,
  List<SavedTestCaseModel> existing = const <SavedTestCaseModel>[],
  String taskKey = '',
}) {
  final String prefix = taskKey.trim().isNotEmpty
      ? taskKey.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9-]+'), '-')
      : 'TC';
  var maxSeq = 0;
  final RegExp seqRe = RegExp('^${RegExp.escape(prefix)}_(\\d+)');
  for (final SavedTestCaseModel c in existing) {
    final RegExpMatch? m = seqRe.firstMatch(c.caseCode.toUpperCase());
    if (m != null) {
      final int n = int.tryParse(m.group(1)!) ?? 0;
      if (n > maxSeq) maxSeq = n;
    }
  }
  final String seq = (maxSeq + 1).toString().padLeft(2, '0');
  final String slug = _slugifyCaseTitle(title);
  return slug.isNotEmpty ? '${prefix}_${seq}_$slug' : '${prefix}_$seq';
}

String _slugifyCaseTitle(String raw) {
  const Map<String, String> vn = <String, String>{
    'à': 'a',
    'á': 'a',
    'ả': 'a',
    'ã': 'a',
    'ạ': 'a',
    'ă': 'a',
    'ằ': 'a',
    'ắ': 'a',
    'ẳ': 'a',
    'ẵ': 'a',
    'ặ': 'a',
    'â': 'a',
    'ầ': 'a',
    'ấ': 'a',
    'ẩ': 'a',
    'ẫ': 'a',
    'ậ': 'a',
    'đ': 'd',
    'è': 'e',
    'é': 'e',
    'ẻ': 'e',
    'ẽ': 'e',
    'ẹ': 'e',
    'ê': 'e',
    'ề': 'e',
    'ế': 'e',
    'ể': 'e',
    'ễ': 'e',
    'ệ': 'e',
    'ì': 'i',
    'í': 'i',
    'ỉ': 'i',
    'ĩ': 'i',
    'ị': 'i',
    'ò': 'o',
    'ó': 'o',
    'ỏ': 'o',
    'õ': 'o',
    'ọ': 'o',
    'ô': 'o',
    'ồ': 'o',
    'ố': 'o',
    'ổ': 'o',
    'ỗ': 'o',
    'ộ': 'o',
    'ơ': 'o',
    'ờ': 'o',
    'ớ': 'o',
    'ở': 'o',
    'ỡ': 'o',
    'ợ': 'o',
    'ù': 'u',
    'ú': 'u',
    'ủ': 'u',
    'ũ': 'u',
    'ụ': 'u',
    'ư': 'u',
    'ừ': 'u',
    'ứ': 'u',
    'ử': 'u',
    'ữ': 'u',
    'ự': 'u',
    'ỳ': 'y',
    'ý': 'y',
    'ỷ': 'y',
    'ỹ': 'y',
    'ỵ': 'y',
  };
  final StringBuffer buf = StringBuffer();
  for (final String ch in raw.toLowerCase().split('')) {
    buf.write(vn[ch] ?? ch);
  }
  var slug = buf
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  if (slug.length > 28) {
    slug = slug.substring(0, 28).replaceAll(RegExp(r'_+$'), '');
  }
  return slug;
}
