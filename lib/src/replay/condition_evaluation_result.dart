/// Result of evaluating a step's `whenCondition` guard.
class ConditionEvaluationResult {
  const ConditionEvaluationResult({
    required this.matched,
    required this.summary,
    this.resolvedValue = '',
  });

  final bool matched;
  final String summary;
  final String resolvedValue;
}
