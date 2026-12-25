/// Payload emitted by [InAppReplayEngine] when replay pauses at an input step
/// marked as requiring QA input (e.g. OTP, new password, or dynamic value).
class ReplayInputPrompt {
  const ReplayInputPrompt({
    required this.stepNumber,
    required this.label,
    required this.semanticsId,
    required this.suggestedValue,
    required this.note,
    required this.isMasked,
  });

  final int stepNumber;
  final String label;
  final String semanticsId;
  final String suggestedValue;
  final String note;
  final bool isMasked;
}

/// Tester's decision when [ReplayInputPrompt] is shown during replay.
class ReplayInputChoice {
  const ReplayInputChoice({
    required this.fillAutomatically,
    this.value = '',
    this.cancelled = false,
  });

  const ReplayInputChoice.cancel()
      : fillAutomatically = false,
        value = '',
        cancelled = true;

  /// When `true`, replay types [value] into the target input field.
  /// When `false` (and not [cancelled]), QA already typed directly on the app
  /// (e.g. 6-box OTP) and replay simply moves on to the next step.
  final bool fillAutomatically;
  final String value;
  final bool cancelled;
}
