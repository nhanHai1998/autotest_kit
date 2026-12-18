import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:autotest_kit/src/recorder/recorder_src.dart';
import 'package:autotest_kit/src/presentation/theme/theme_src.dart';

/// Searchable list view inside `KeyXrayOverlay` showing every keyed/missing
/// element on the current screen.
class KeyXrayListCard extends StatelessWidget {
  const KeyXrayListCard({
    super.key,
    required this.items,
    required this.route,
    required this.searchQuery,
    required this.copiedNotice,
    required this.onSearchChanged,
    required this.onCopy,
    required this.onSelectOnScreen,
    required this.onCloseList,
  });

  final List<VisualKeyItem> items;
  final String route;
  final String searchQuery;
  final String copiedNotice;
  final ValueChanged<String> onSearchChanged;
  final Future<void> Function(String text, String label) onCopy;
  final ValueChanged<VisualKeyItem> onSelectOnScreen;
  final VoidCallback onCloseList;

  @override
  Widget build(BuildContext context) {
    final String q = searchQuery.trim().toLowerCase();
    final List<VisualKeyItem> filtered = q.isEmpty
        ? items
        : items.where((VisualKeyItem e) {
            return e.identifier.toLowerCase().contains(q) ||
                e.label.toLowerCase().contains(q) ||
                e.value.toLowerCase().contains(q) ||
                e.suggestKey(route).toLowerCase().contains(q);
          }).toList();

    return Container(
      decoration: BoxDecoration(
        color: AutoTestColors.canvas,
        borderRadius: BorderRadius.circular(18),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Danh sách phần tử (${filtered.length})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AutoTestColors.ink,
                    ),
                  ),
                ),
                if (copiedNotice.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      copiedNotice,
                      style: const TextStyle(
                        color: AutoTestColors.success,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 28),
                  onPressed: onCloseList,
                  child: const Text(
                    'Xem trên UI',
                    style: TextStyle(
                      color: AutoTestColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: CupertinoSearchTextField(
              placeholder: 'Tìm theo tên Key hoặc chữ trên màn...',
              onChanged: onSearchChanged,
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text(
                      'Không tìm thấy phần tử phù hợp.',
                      style: TextStyle(
                        color: AutoTestColors.inkMuted,
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, int i) {
                      final VisualKeyItem item = filtered[i];
                      final bool hasKey = item.hasKey;
                      final String copyPayload =
                          hasKey ? item.identifier : item.suggestKey(route);
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => onSelectOnScreen(item),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AutoTestColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: hasKey
                                  ? AutoTestColors.success.withValues(alpha: 0.35)
                                  : AutoTestColors.danger.withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                hasKey
                                    ? CupertinoIcons.checkmark_circle_fill
                                    : CupertinoIcons.exclamationmark_circle_fill,
                                size: 18,
                                color: hasKey
                                    ? AutoTestColors.success
                                    : AutoTestColors.danger,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      hasKey
                                          ? item.identifier
                                          : 'Thiếu Key · ${item.displayText}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: hasKey ? 'monospace' : null,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: hasKey
                                            ? AutoTestColors.ink
                                            : AutoTestColors.danger,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      hasKey
                                          ? item.displayText
                                          : 'Gợi ý: $copyPayload',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AutoTestColors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(99),
                                onTap: () => onCopy(
                                  copyPayload,
                                  hasKey ? 'Key ID' : 'gợi ý Key',
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(
                                    CupertinoIcons.doc_on_doc,
                                    size: 16,
                                    color: AutoTestColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
