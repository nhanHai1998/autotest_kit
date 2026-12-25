part of 'replay_hud_cards.dart';

/// Inline prompt rendered inside the Replay HUD when a step requires QA input
/// (e.g. OTP, change-password, or dynamic value). QA can type a fresh value
/// (or tweak the previous value) and let replay fill it, OR type directly on
/// the underlying app (e.g. 6-box OTP) and tap "Đã tự nhập → Tiếp".
class _ReplayInputPromptBanner extends StatefulWidget {
  const _ReplayInputPromptBanner({
    required this.prompt,
    required this.onChoice,
  });

  final ReplayInputPrompt prompt;
  final ValueChanged<ReplayInputChoice> onChoice;

  @override
  State<_ReplayInputPromptBanner> createState() =>
      _ReplayInputPromptBannerState();
}

class _ReplayInputPromptBannerState extends State<_ReplayInputPromptBanner> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.prompt.suggestedValue);
  }

  @override
  void didUpdateWidget(covariant _ReplayInputPromptBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prompt.stepNumber != widget.prompt.stepNumber ||
        oldWidget.prompt.semanticsId != widget.prompt.semanticsId) {
      _ctrl.text = widget.prompt.suggestedValue;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ReplayInputPrompt p = widget.prompt;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AutoTestColors.violet.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AutoTestColors.violet.withValues(alpha: 0.75),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '⌨️ Bước #${p.stepNumber} cần nhập tay: ${p.label}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (p.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              p.note,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 7),
          CupertinoTextField(
            controller: _ctrl,
            autofocus: false,
            placeholder: 'Nhập OTP / mật khẩu mới / giá trị cần điền...',
            placeholderStyle: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 12,
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                minimumSize: const Size(0, 28),
                color: AutoTestColors.primary,
                borderRadius: BorderRadius.circular(8),
                onPressed: () => widget.onChoice(
                  ReplayInputChoice(
                    fillAutomatically: true,
                    value: _ctrl.text,
                  ),
                ),
                child: const Text(
                  'Điền & Chạy tiếp',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                minimumSize: const Size(0, 28),
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
                onPressed: () => widget.onChoice(
                  const ReplayInputChoice(fillAutomatically: false),
                ),
                child: const Text(
                  'Đã tự nhập → Tiếp',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
