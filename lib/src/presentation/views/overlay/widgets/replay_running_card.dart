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
                'Đang tự chạy Case ${state.currentCaseIndex + 1}/${state.queue.length}: ${c?.title ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Bước ${state.currentStepIndex}/${state.totalStepsInCase}: ${state.currentStepLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        if (onCollapse != null) ...<Widget>[
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            minimumSize: const Size(0, 26),
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(99),
            onPressed: onCollapse,
            child: const Icon(
              CupertinoIcons.chevron_up,
              size: 13,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 5),
        ],
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          minimumSize: const Size(0, 26),
          color: AutoTestColors.danger,
          borderRadius: BorderRadius.circular(99),
          onPressed: onStop,
          child: const Text(
            'Dừng',
            style: TextStyle(
              color: Colors.white,
              fontSize: 11,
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
        const SizedBox(height: 8),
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

/// `Nhanh / Vừa / Chậm` speed chips + pause toggle shown while replay runs.
class _ReplayPaceBar extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        pace,
        paused,
        if (pauseOnFailure != null) pauseOnFailure!,
        if (strictMatch != null) strictMatch!,
      ]),
      builder: (BuildContext context, _) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final ReplayPace p in ReplayPace.values) ...<Widget>[
                _chip(
                  label: p.labelVi,
                  selected: pace.value == p,
                  onTap: () => pace.value = p,
                ),
                const SizedBox(width: 5),
              ],
              _chip(
                label: paused.value ? '▶ Tiếp tục' : '⏸ Tạm dừng',
                selected: paused.value,
                onTap: () => paused.value = !paused.value,
              ),
              if (pauseOnFailure != null) ...<Widget>[
                const SizedBox(width: 5),
                _chip(
                  label: pauseOnFailure!.value
                      ? '🛑 Dừng khi lỗi: Bật'
                      : '🛑 Dừng khi lỗi: Tắt',
                  selected: pauseOnFailure!.value,
                  onTap: () => pauseOnFailure!.value = !pauseOnFailure!.value,
                ),
              ],
              if (strictMatch != null) ...<Widget>[
                const SizedBox(width: 5),
                _chip(
                  label: strictMatch!.value
                      ? '🎯 Khớp chặt: Bật'
                      : '🎯 Khớp chặt: Tắt',
                  selected: strictMatch!.value,
                  onTap: () => strictMatch!.value = !strictMatch!.value,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      minimumSize: const Size(0, 26),
      color: selected
          ? AutoTestColors.primary
          : Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(99),
      onPressed: onTap,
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
}
