part of 'replay_hud_cards.dart';

class ReplayWaitingStartCard extends StatelessWidget {
  const ReplayWaitingStartCard({
    super.key,
    required this.state,
    required this.onRunNow,
    required this.onSkip,
    required this.onStop,
  });

  final ReplayState state;
  final VoidCallback onRunNow;
  final VoidCallback onSkip;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final SavedTestCaseModel? c = state.currentCase;
    final bool waitingLogin =
        state.expectedStartRoute == InAppReplayEngine.kLoginRequiredSentinel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(
              waitingLogin
                  ? CupertinoIcons.lock_shield_fill
                  : CupertinoIcons.location_fill,
              size: 15,
              color: const Color(0xFFFFD60A),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                waitingLogin
                    ? '🔐 Cần đăng nhập trước khi chạy (${state.currentCaseIndex + 1}/${state.queue.length})'
                    : 'Case ${state.currentCaseIndex + 1}/${state.queue.length}: Chưa ở màn bắt đầu',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: onStop,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.xmark,
                  size: 13,
                  color: Color(0xFFFF6961),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          c?.title ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFFFD60A).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            waitingLogin
                ? 'Case này không có bước đăng nhập.\nHãy đăng nhập vào chi nhánh cần test (hoặc lưu Tài khoản trong ⚙ Kết nối) → vừa vào Trang chủ, máy sẽ TỰ CHẠY NGAY!'
                : 'Mở màn "${state.expectedStartRoute}" → app sẽ tự chạy ngay!\n(Đang ở: ${state.currentRoute})',
            style: const TextStyle(
              color: Color(0xFFFFE58F),
              fontSize: 11.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 9),
        Row(
          children: <Widget>[
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 8),
                minimumSize: const Size(0, 34),
                color: AutoTestColors.primary,
                borderRadius: BorderRadius.circular(10),
                onPressed: onRunNow,
                child: const Text(
                  '▶ Chạy luôn từ màn này',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 34),
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              onPressed: onSkip,
              child: const Text(
                'Bỏ qua',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
