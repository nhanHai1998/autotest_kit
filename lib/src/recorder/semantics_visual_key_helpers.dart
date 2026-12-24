part of 'semantics_screen_scanner.dart';

/// Returns `true` when [node] wraps at least one visible descendant that has
/// its own Semantics Key or interactive control (e.g. a Tab / Dialog / List
/// container wrapping multiple voucher cards, checkboxes, or buttons). Such
/// composite wrappers must NEVER be collapsed into one giant red "Thiếu Key"
/// box — the scanner must descend and inspect each child element individually.
bool _hasInteractiveOrKeyedDescendant(SemanticsNode node) {
  var found = false;
  void visit(SemanticsNode cur) {
    if (found) return;
    cur.visitChildren((SemanticsNode child) {
      if (found || child.isInvisible) return false;
      final SemanticsData d = child.getSemanticsData();
      if (d.flagsCollection.isHidden) return true;
      if (d.identifier.trim() == SemanticsScreenScanner.internalOverlayId) {
        return true;
      }
      final bool hasKey = d.identifier.trim().isNotEmpty;
      final bool interactive =
          d.flagsCollection.isTextField ||
          d.hasAction(SemanticsAction.setText) ||
          d.hasAction(SemanticsAction.tap) ||
          d.hasAction(SemanticsAction.longPress) ||
          d.flagsCollection.isButton ||
          d.flagsCollection.isLink;
      if (hasKey || interactive) {
        found = true;
        return false;
      }
      visit(child);
      return !found;
    });
  }

  visit(node);
  return found;
}

List<VisualKeyItem> _dedupeAndSortVisualKeyItems(List<VisualKeyItem> rawItems) {
  final List<VisualKeyItem> deduped = <VisualKeyItem>[];
  for (final VisualKeyItem item in rawItems) {
    final int idx = deduped.indexWhere(
      (VisualKeyItem other) =>
          (other.rect.left - item.rect.left).abs() <= 4 &&
          (other.rect.top - item.rect.top).abs() <= 4 &&
          (other.rect.width - item.rect.width).abs() <= 6 &&
          (other.rect.height - item.rect.height).abs() <= 6,
    );
    if (idx < 0) {
      deduped.add(item);
    } else {
      final VisualKeyItem existing = deduped[idx];
      final bool itemWins =
          (item.hasKey && !existing.hasKey) ||
          (item.hasKey == existing.hasKey &&
              item.isInteractive &&
              !existing.isInteractive) ||
          (item.hasKey == existing.hasKey &&
              item.isInteractive == existing.isInteractive &&
              existing.label.isEmpty &&
              item.label.isNotEmpty);
      if (itemWins) {
        deduped[idx] = item;
      }
    }
  }

  deduped.sort((VisualKeyItem a, VisualKeyItem b) {
    final int dy = (a.rect.top - b.rect.top).round();
    if (dy.abs() > 10) return dy;
    return a.rect.left.compareTo(b.rect.left);
  });
  return List<VisualKeyItem>.unmodifiable(deduped);
}
