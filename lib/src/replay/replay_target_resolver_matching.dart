part of 'replay_target_resolver.dart';

bool _matchesId(String candidateId, String pattern) {
  if (candidateId == pattern) return true;
  if (candidateId.isEmpty || pattern.isEmpty) return false;
  final bool looksRegex = _looksLikeRegex(pattern);
  if (!looksRegex) return false;
  try {
    return RegExp('^(?:$pattern)\$', dotAll: true).hasMatch(candidateId);
  } on Object {
    return false;
  }
}

bool _looksLikeRegex(String pattern) =>
    pattern.contains('(') ||
    pattern.contains('|') ||
    pattern.contains('?') ||
    pattern.contains('*') ||
    pattern.contains('+') ||
    pattern.contains('[') ||
    pattern.contains('^') ||
    pattern.contains(r'$');

String _extractWithPattern({
  required String raw,
  required String pattern,
}) {
  if (raw.isEmpty || pattern.isEmpty) return raw;
  try {
    final String cleaned =
        pattern.replaceFirst(RegExp(r'^\(\?[imsx]+\)'), '');
    RegExpMatch? m =
        RegExp(cleaned, dotAll: true, caseSensitive: false).firstMatch(raw);
    if (m == null && (cleaned.contains(r'\n') || cleaned.contains('\n'))) {
      // Flutter Semantics often joins multi-line card texts with spaces
      // rather than newlines (unlike Android UIAutomator content-desc),
      // and YAML double-quoted `\\n` may arrive as either literal `\n` or `0x0A`.
      final String flex =
          cleaned.replaceAll(r'\n', r'\s+').replaceAll('\n', r'\s+');
      m = RegExp(flex, dotAll: true, caseSensitive: false).firstMatch(raw);
    }
    if (m != null && m.groupCount >= 1) {
      final String? g1 = m.group(1);
      if (g1 != null && g1.trim().isNotEmpty) return g1.trim();
    }
  } on Object {
    // Fallback to raw text when pattern is not a valid regex.
  }
  return raw;
}

bool _matchesText(String candidate, String pattern) {
  if (candidate.isEmpty || pattern.isEmpty) return false;
  if (candidate == pattern || candidate.contains(pattern)) return true;
  if (!_looksLikeRegex(pattern)) return false;
  try {
    final String cleaned =
        pattern.replaceFirst(RegExp(r'^\(\?[imsx]+\)'), '');
    return RegExp(cleaned, dotAll: true, caseSensitive: false)
        .hasMatch(candidate);
  } on Object {
    return false;
  }
}

final RegExp _actionSuffixRegex =
    RegExp(r'_(?:inp|tap|btn|act|res|txt|qty|nav|sw)_[a-z0-9_]+$');

String? _extractActionSuffix(String id) {
  final String trimmed = id.trim();
  if (trimmed.isEmpty || _looksLikeRegex(trimmed)) return null;
  final RegExpMatch? m = _actionSuffixRegex.firstMatch(trimmed);
  return m?.group(0);
}

String _extractModulePrefix(String id) {
  final String trimmed = id.trim();
  final int idx = trimmed.indexOf('_');
  return idx > 0 ? trimmed.substring(0, idx) : '';
}

bool _matchesCrossDeviceSuffix({
  required String candidateId,
  required String recordedId,
}) {
  final String? recSuffix = _extractActionSuffix(recordedId);
  if (recSuffix == null || recSuffix.length < 8) return false;
  if (!candidateId.endsWith(recSuffix)) return false;
  final String recMod = _extractModulePrefix(recordedId);
  final String candMod = _extractModulePrefix(candidateId);
  if (recMod.isEmpty || candMod.isEmpty) return false;
  return recMod == candMod || recMod == 'sheet' || candMod == 'sheet';
}

extension _ReplayTargetResolverMatching on ReplayTargetResolver {
  /// Counts how many live widgets on screen match [pattern] (exact or regex).
  /// Used for 1-tap self-healing when an older hardcoded item ID was deleted.
  int _countMatchingPattern(String pattern) {
    final String trimmed = pattern.trim();
    if (trimmed.isEmpty) return 0;
    final List<VisualKeyItem> items =
        SemanticsHitTester.captureVisualKeyItems(includeChildTexts: true);
    return items
        .where((VisualKeyItem it) => _matchesId(it.identifier, trimmed))
        .length;
  }

  VisualKeyItem? _findCandidate({
    required RecordedStepModel step,
    required String id,
    required String label,
    required bool allowSubstringLabel,
    bool allowCrossDeviceSuffix = false,
  }) {
    final List<VisualKeyItem> items =
        SemanticsHitTester.captureVisualKeyItems(includeChildTexts: true);
    if (id.isNotEmpty) {
      List<VisualKeyItem> matches = items
          .where((VisualKeyItem it) => _matchesId(it.identifier, id))
          .toList();
      _ambiguity = '';
      lastMatchInfo = 'khớp đúng Key';
      if (matches.isEmpty && allowCrossDeviceSuffix) {
        final List<VisualKeyItem> siblingMatches = items
            .where(
              (VisualKeyItem it) => _matchesCrossDeviceSuffix(
                candidateId: it.identifier,
                recordedId: id,
              ),
            )
            .toList();
        if (siblingMatches.length == 1) {
          matches = siblingMatches;
          lastMatchInfo = 'DỰ PHÒNG: Key cùng đuôi của màn khác';
        } else if (siblingMatches.length > 1 && label.isNotEmpty) {
          final List<VisualKeyItem> exactLabel = siblingMatches
              .where((VisualKeyItem it) => it.label == label || it.value == label)
              .toList();
          if (exactLabel.length == 1) {
            matches = exactLabel;
          }
        }
      }
      if (matches.isEmpty) return null;
      if (step.matchIndex != null) {
        final List<VisualKeyItem> ordered = _sortByVisualOrder(matches);
        final int rawIdx = step.matchIndex!;
        final int idx = rawIdx < 0 ? ordered.length + rawIdx : rawIdx;
        if (idx >= 0 && idx < ordered.length) {
          lastMatchInfo = 'chọn theo thứ tự #${idx + 1}/${ordered.length}';
          return ordered[idx];
        }
        return null;
      }
      if (matches.length == 1) return matches.first;
      if (strictMatch) {
        _ambiguity = 'Key "$id" trùng ${matches.length} widget trên màn hình';
        return null;
      }
      lastMatchInfo =
          'TRÙNG ${matches.length} widget, chọn cái gần vị trí đã ghi';
      return _pickBestMatch(
        candidates: matches,
        step: step,
        expectedLabel: label,
      );
    }

    final List<VisualKeyItem> exactMatches = items
        .where((VisualKeyItem it) => it.label == label || it.value == label)
        .toList();
    if (exactMatches.isNotEmpty) {
      if (step.matchIndex != null) {
        final List<VisualKeyItem> ordered = _sortByVisualOrder(exactMatches);
        final int rawIdx = step.matchIndex!;
        final int idx = rawIdx < 0 ? ordered.length + rawIdx : rawIdx;
        if (idx >= 0 && idx < ordered.length) {
          lastMatchInfo = 'chọn chữ theo thứ tự #${idx + 1}/${ordered.length}';
          return ordered[idx];
        }
        return null;
      }
      return _pickBestMatch(
        candidates: exactMatches,
        step: step,
        expectedLabel: label,
      );
    }

    if (allowSubstringLabel || _looksLikeRegex(label)) {
      final List<VisualKeyItem> subMatches = items
          .where(
            (VisualKeyItem it) =>
                _matchesText(it.label, label) || _matchesText(it.value, label),
          )
          .toList();
      if (subMatches.isNotEmpty) {
        if (step.matchIndex != null) {
          final List<VisualKeyItem> ordered = _sortByVisualOrder(subMatches);
          final int rawIdx = step.matchIndex!;
          final int idx = rawIdx < 0 ? ordered.length + rawIdx : rawIdx;
          if (idx >= 0 && idx < ordered.length) {
            lastMatchInfo =
                'chọn chữ theo thứ tự #${idx + 1}/${ordered.length}';
            return ordered[idx];
          }
          return null;
        }
        return _pickBestMatch(
          candidates: subMatches,
          step: step,
          expectedLabel: label,
        );
      }
    }
    return null;
  }

  /// Sorts matched candidates in deterministic reading order (top-to-bottom
  /// with 12px row tolerance, then left-to-right) so index `0` is always the
  /// 1st visible item and `-1` is always the last visible item.
  List<VisualKeyItem> _sortByVisualOrder(List<VisualKeyItem> candidates) {
    final List<VisualKeyItem> sorted = List<VisualKeyItem>.of(candidates);
    sorted.sort((VisualKeyItem a, VisualKeyItem b) {
      final double dy = a.rect.top - b.rect.top;
      if (dy.abs() > 12.0) return dy.compareTo(0);
      return a.rect.left.compareTo(b.rect.left);
    });
    return sorted;
  }

  /// Disambiguates multiple visible candidates sharing the same key or label
  /// using (1) exact visible label match, (2) interactive flag, and (3) nearest
  /// recorded bounding box / tap coordinate.
  VisualKeyItem _pickBestMatch({
    required List<VisualKeyItem> candidates,
    required RecordedStepModel step,
    required String expectedLabel,
  }) {
    final Offset? refPoint = _referencePointForStep(step);
    final List<VisualKeyItem> sorted = List<VisualKeyItem>.from(candidates)
      ..sort((VisualKeyItem a, VisualKeyItem b) {
        if (expectedLabel.isNotEmpty) {
          final bool aExact =
              a.label == expectedLabel || a.value == expectedLabel;
          final bool bExact =
              b.label == expectedLabel || b.value == expectedLabel;
          if (aExact != bExact) return aExact ? -1 : 1;
        }
        if (a.isInteractive != b.isInteractive) {
          return a.isInteractive ? -1 : 1;
        }
        if (refPoint != null) {
          final double da = (a.rect.center - refPoint).distance;
          final double db = (b.rect.center - refPoint).distance;
          return da.compareTo(db);
        }
        return 0;
      });
    return sorted.first;
  }

  Offset? _referencePointForStep(RecordedStepModel step) {
    if (step.bounds != null) {
      return Offset(
        (step.bounds!.left + step.bounds!.right) / 2,
        (step.bounds!.top + step.bounds!.bottom) / 2,
      );
    }
    return driver.parsePercentPoint(step.tapPointPercent);
  }
}
