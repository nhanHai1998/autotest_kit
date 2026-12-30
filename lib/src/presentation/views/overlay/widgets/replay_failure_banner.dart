part of 'replay_hud_cards.dart';

/// Red banner shown while a failed step froze the run.
class _ReplayFailureBanner extends StatefulWidget {
  const _ReplayFailureBanner({
    required this.message,
    required this.onChoice,
    this.healSuggestionLabel = '',
  });

  final String message;
  final ValueChanged<ReplayFailureChoice> onChoice;
  final String healSuggestionLabel;

  @override
  State<_ReplayFailureBanner> createState() => _ReplayFailureBannerState();
}

class _ReplayFailureBannerState extends State<_ReplayFailureBanner> {
  bool _expanded = false;

  /// Splits `Bước 4: lỗi chính (nghi bị popup... chi tiết)` into the short
  /// headline testers need and the long diagnosis that is behind "Xem thêm".
  ({String headline, String details}) _split(String message) {
    const String marker = ' (nghi bị';
    final int i = message.indexOf(marker);
    if (i < 0) return (headline: message, details: '');
    final String details = message.substring(i + 2, message.length - 1);
    return (headline: message.substring(0, i), details: details);
  }

  @override
  Widget build(BuildContext context) {
    final ValueChanged<ReplayFailureChoice> onChoice = widget.onChoice;
    final ({String headline, String details}) parts = _split(widget.message);
    Widget btn(String label, Color color, ReplayFailureChoice choice) {
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        minimumSize: const Size(0, 30),
        color: color,
        borderRadius: BorderRadius.circular(99),
        onPressed: () => onChoice(choice),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AutoTestColors.danger.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AutoTestColors.danger),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '⚠️ Đã dừng vì bước bị lỗi',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            parts.headline,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.95),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (parts.details.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Text(
                _expanded ? '▲ Ẩn chi tiết' : '▼ Xem thêm',
                style: const TextStyle(
                  color: Color(0xFF64D2FF),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (_expanded)
              Text(
                parts.details,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 11,
                ),
              ),
          ],
          const SizedBox(height: 8),
          if (widget.healSuggestionLabel.isNotEmpty) ...<Widget>[
            SizedBox(
              width: double.infinity,
              child: CupertinoButton(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                minimumSize: const Size(0, 32),
                color: AutoTestColors.success,
                borderRadius: BorderRadius.circular(99),
                onPressed: () => onChoice(ReplayFailureChoice.healToIndex),
                child: Text(
                  widget.healSuggestionLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              btn(
                '↻ Thử lại bước',
                AutoTestColors.primary,
                ReplayFailureChoice.retry,
              ),
              btn(
                '⏭ Bỏ qua, chạy tiếp',
                AutoTestColors.warning,
                ReplayFailureChoice.skip,
              ),
              btn(
                '⏹ Dừng case',
                AutoTestColors.danger,
                ReplayFailureChoice.stop,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
