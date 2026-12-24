part of 'key_xray_hud.dart';

class _BaselineStatusBar extends StatelessWidget {
  const _BaselineStatusBar({
    required this.diff,
    this.onSaveBaseline,
    this.onOpenDiff,
  });

  final ScreenMapDiffModel diff;
  final VoidCallback? onSaveBaseline;
  final VoidCallback? onOpenDiff;

  @override
  Widget build(BuildContext context) {
    final Color tint = !diff.hasBaseline
        ? const Color(0xFFFFD60A)
        : (diff.hasRegression
            ? const Color(0xFFFF453A)
            : const Color(0xFF30D158));
    final IconData icon = !diff.hasBaseline
        ? CupertinoIcons.bookmark
        : (diff.hasRegression
            ? CupertinoIcons.exclamationmark_triangle_fill
            : CupertinoIcons.checkmark_shield_fill);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tint.withValues(alpha: 0.45), width: 0.7),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              diff.summaryLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tint,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (diff.hasBaseline && onOpenDiff != null) ...<Widget>[
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: onOpenDiff,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Text(
                  'So sánh',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
          if (onSaveBaseline != null) ...<Widget>[
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: onSaveBaseline,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AutoTestColors.primary,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  diff.hasBaseline ? 'Lưu chuẩn mới' : 'Lưu Bản chuẩn',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HudCountPill extends StatelessWidget {
  const _HudCountPill({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 0.7),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _HudIconAction extends StatelessWidget {
  const _HudIconAction({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.color = Colors.white,
    this.active = false,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: active
                ? AutoTestColors.primary
                : Colors.white.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 15, color: active ? Colors.white : color),
        ),
      ),
    );
  }
}
