/// How long replay waits after each executed step so a human tester can
/// follow what the app is doing and react to a bug.
enum ReplayPace {
  fast('Nhanh', Duration.zero),
  normal('Vừa', Duration(milliseconds: 900)),
  slow('Chậm', Duration(milliseconds: 2200));

  const ReplayPace(this.labelVi, this.delay);

  final String labelVi;
  final Duration delay;
}
