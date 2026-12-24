import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:autotest_kit/src/presentation/theme/theme_src.dart';
import 'package:autotest_kit/src/presentation/widgets/widgets_src.dart';
import 'api_json_helpers.dart';

export 'api_json_helpers.dart';

/// Interactive tile representing one flattened JSON field that QA can pin.
class ApiJsonFieldTile extends StatelessWidget {
  const ApiJsonFieldTile({
    super.key,
    required this.row,
    required this.pinned,
    required this.onTap,
  });

  final ApiJsonRow row;
  final bool pinned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: pinned ? AutoTestColors.warningSoft : AutoTestColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: pinned
              ? AutoTestColors.warning.withValues(alpha: 0.6)
              : AutoTestColors.border,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      row.path,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AutoTestColors.primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      row.value,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12.5,
                        color: AutoTestColors.ink,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: pinned
                      ? AutoTestColors.warning.withValues(alpha: 0.16)
                      : AutoTestColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                  size: 16,
                  color:
                      pinned ? AutoTestColors.warning : AutoTestColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dark monospace code card showing raw JSON with a 1-tap Copy button.
class ApiRawJsonCard extends StatelessWidget {
  const ApiRawJsonCard({
    super.key,
    required this.title,
    required this.rawJson,
  });

  final String title;
  final String rawJson;

  @override
  Widget build(BuildContext context) {
    final String text = rawJson.trim().isEmpty ? '(Trống)' : rawJson.trim();
    return AutoTestCard(
      title: title,
      icon: Icons.data_object_rounded,
      trailing: TextButton.icon(
        onPressed: () => Clipboard.setData(ClipboardData(text: text)),
        icon: const Icon(Icons.copy_rounded, size: 15),
        label: const Text('Copy', style: TextStyle(fontSize: 12)),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AutoTestColors.darkGlass,
          borderRadius: BorderRadius.circular(12),
        ),
        child: SelectableText(
          text,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11.5,
            color: Color(0xFFE2E8F0),
            height: 1.45,
          ),
        ),
      ),
    );
  }
}

/// Section header used between Request Body / Query Params / Headers lists.
class ApiJsonSectionHeader extends StatelessWidget {
  const ApiJsonSectionHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AutoTestColors.inkSecondary,
          ),
        ),
        if (subtitle != null) ...<Widget>[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: AutoTestColors.inkMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
