part of 'replay_hud_cards.dart';

class ReplayRunningCard extends StatelessWidget {
  const ReplayRunningCard({
    super.key,
    required this.state,
    required this.onStop,
    this.onCollapse,
    this.pace,
    this.paused,
    this.pauseOnFailure,
    this.strictMatch,
    this.failureNotice,
    this.healSuggestionLabel,
    this.onFailureChoice,
    this.pendingInputPrompt,
    this.onInputPromptChoice,
  });

  final ReplayState state;
  final VoidCallback onStop;
  final VoidCallback? onCollapse;
  final ValueNotifier<ReplayPace>? pace;
  final ValueNotifier<bool>? paused;
  final ValueNotifier<bool>? pauseOnFailure;
  final ValueNotifier<bool>? strictMatch;
  final ValueNotifier<String>? failureNotice;
  final ValueNotifier<String>? healSuggestionLabel;
  final ValueChanged<ReplayFailureChoice>? onFailureChoice;
  final ValueNotifier<ReplayInputPrompt?>? pendingInputPrompt;
  final ValueChanged<ReplayInputChoice>? onInputPromptChoice;

  @override
  Widget build(BuildContext context) {
    final SavedTestCaseModel? c = state.currentCase;
    final Widget header = Row(
      children: <Widget>[
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: Color(0xFF64D2FF),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Đang chạy ${state.currentCaseIndex + 1}/${state.queue.length}: ${c?.title ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Bước ${state.currentStepIndex}/${state.totalStepsInCase}: ${state.currentStepLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.74),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (onCollapse != null) ...<Widget>[
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(34, 34),
            onPressed: onCollapse,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                CupertinoIcons.chevron_up,
                size: 16,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          minimumSize: const Size(0, 34),
          color: AutoTestColors.darkDanger,
          borderRadius: BorderRadius.circular(999),
          onPressed: onStop,
          child: const Text(
            'Dừng',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
    if (pace == null || paused == null) return header;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        header,
        const SizedBox(height: 10),
        if (pendingInputPrompt != null && onInputPromptChoice != null)
          ValueListenableBuilder<ReplayInputPrompt?>(
            valueListenable: pendingInputPrompt!,
            builder: (BuildContext context, ReplayInputPrompt? prompt, _) {
              if (prompt == null) return const SizedBox.shrink();
              return _ReplayInputPromptBanner(
                prompt: prompt,
                onChoice: onInputPromptChoice!,
              );
            },
          ),
        if (failureNotice != null && onFailureChoice != null)
          ValueListenableBuilder<String>(
            valueListenable: failureNotice!,
            builder: (BuildContext context, String msg, _) {
              if (msg.isEmpty) return const SizedBox.shrink();
              final String healLabel = healSuggestionLabel?.value ?? '';
              return _ReplayFailureBanner(
                message: msg,
                healSuggestionLabel: healLabel,
                onChoice: onFailureChoice!,
              );
            },
          ),
        _ReplayPaceBar(
          pace: pace!,
          paused: paused!,
          pauseOnFailure: pauseOnFailure,
          strictMatch: strictMatch,
        ),
      ],
    );
  }
}

/// Clean phone-first iOS 18 control row for active replay:
/// `[Tạm dừng / Tiếp tục]` · `[Tốc độ: Nhanh ▾]` · `[Tùy chọn ⋯]`.
class _ReplayPaceBar extends StatefulWidget {
  const _ReplayPaceBar({
    required this.pace,
    required this.paused,
    this.pauseOnFailure,
    this.strictMatch,
  });

  final ValueNotifier<ReplayPace> pace;
  final ValueNotifier<bool> paused;
  final ValueNotifier<bool>? pauseOnFailure;
  final ValueNotifier<bool>? strictMatch;

  @override
  State<_ReplayPaceBar> createState() => _ReplayPaceBarState();
}

class _ReplayPaceBarState extends State<_ReplayPaceBar> {
  bool _showOptions = false;

  void _cyclePace() {
    final List<ReplayPace> all = ReplayPace.values;
    final int nextIdx = (all.indexOf(widget.pace.value) + 1) % all.length;
    widget.pace.value = all[nextIdx];
  }

  @override
  Widget build(BuildContext context) {
    final bool hasOptions =
        widget.pauseOnFailure != null || widget.strictMatch != null;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.pace,
        widget.paused,
        if (widget.pauseOnFailure != null) widget.pauseOnFailure!,
        if (widget.strictMatch != null) widget.strictMatch!,
      ]),
      builder: (BuildContext context, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: _pill(
                    icon: widget.paused.value
                        ? CupertinoIcons.play_fill
                        : CupertinoIcons.pause_fill,
                    label: widget.paused.value ? 'Tiếp tục' : 'Tạm dừng',
                    selected: widget.paused.value,
                    onTap: () => widget.paused.value = !widget.paused.value,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _pill(
                    icon: CupertinoIcons.speedometer,
                    label: widget.pace.value.labelVi,
                    selected: false,
                    onTap: _cyclePace,
                  ),
                ),
                if (hasOptions) ...<Widget>[
                  const SizedBox(width: 6),
                  _pill(
                    icon: CupertinoIcons.slider_horizontal_3,
                    label: 'Thêm',
                    selected: _showOptions,
                    onTap: () => setState(() => _showOptions = !_showOptions),
                  ),
                ],
              ],
            ),
            if (_showOptions && hasOptions) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    if (widget.pauseOnFailure != null)
                      _pill(
                        icon: CupertinoIcons.hand_raised_fill,
                        label: widget.pauseOnFailure!.value
                            ? 'Dừng khi lỗi: Bật'
                            : 'Dừng khi lỗi: Tắt',
                        selected: widget.pauseOnFailure!.value,
                        onTap: () => widget.pauseOnFailure!.value =
                            !widget.pauseOnFailure!.value,
                      ),
                    if (widget.strictMatch != null)
                      _pill(
                        icon: CupertinoIcons.scope,
                        label: widget.strictMatch!.value
                            ? 'Khớp chặt: Bật'
                            : 'Khớp chặt: Tắt',
                        selected: widget.strictMatch!.value,
                        onTap: () => widget.strictMatch!.value =
                            !widget.strictMatch!.value,
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _pill({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      minimumSize: const Size(0, 34),
      color: selected
          ? AutoTestColors.darkPrimary
          : Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(999),
      onPressed: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
