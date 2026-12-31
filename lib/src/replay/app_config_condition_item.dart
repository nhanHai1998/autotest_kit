/// Represents a live host-app configuration or permission entry exposed to
/// `AutoTestKit` from in-memory session state (zero extra API calls).
///
/// QA can pick any item directly from any screen (e.g. Sales or Warehouse)
/// without first visiting Settings or Roles, and Replay re-reads live values
/// automatically even across Logout → Login.
class AppConfigConditionItem {
  const AppConfigConditionItem({
    required this.key,
    required this.label,
    required this.value,
    this.category = 'Cấu hình',
    this.isBoolean = true,
    this.options = const <String>[],
  });

  /// Stable condition key (e.g. `cfg.overStock`, `perm.ORDER_EDIT_PRICE`).
  final String key;

  /// Human-readable Vietnamese label shown in the No-Code picker.
  final String label;

  /// Current live value (e.g. `ON`, `OFF`, `1`, `0`).
  final String value;

  /// Group tab label (`Cấu hình` or `Phân quyền`).
  final String category;

  /// True when [value] represents an `ON`/`OFF` toggle.
  final bool isBoolean;

  /// Optional list of valid choices for non-boolean (enum/dropdown) configs
  /// so QA can pick the expected option in 1 tap instead of typing text.
  final List<String> options;
}
