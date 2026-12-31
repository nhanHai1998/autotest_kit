import 'package:flutter/foundation.dart';

/// Fault type injected by [NetworkChaosController] when a request matches
/// an [ApiFaultRule].
enum ApiFaultType {
  http500(label: 'HTTP 500 (Lỗi server)', statusCode: 500),
  http401(label: 'HTTP 401 (Hết phiên)', statusCode: 401),
  http400(label: 'HTTP 400 (Dữ liệu sai)', statusCode: 400),
  timeout(label: 'Timeout (Quá thời gian)', statusCode: 408),
  connectionError(label: 'Mất kết nối mạng', statusCode: 0);

  const ApiFaultType({required this.label, required this.statusCode});

  final String label;
  final int statusCode;
}

/// One-shot or persistent fault injection rule for a specific API endpoint.
class ApiFaultRule {
  const ApiFaultRule({
    required this.id,
    required this.pathPattern,
    required this.faultType,
    this.method,
    this.remainingHits = 1,
  });

  final String id;
  final String pathPattern;
  final String? method;
  final ApiFaultType faultType;

  /// Number of matching requests to fail (`-1` = unlimited until removed).
  final int remainingHits;

  bool matches({required String method, required String path}) {
    if (this.method != null &&
        this.method!.isNotEmpty &&
        this.method!.toUpperCase() != method.toUpperCase()) {
      return false;
    }
    return path.toLowerCase().contains(pathPattern.toLowerCase());
  }

  ApiFaultRule decrement() => ApiFaultRule(
        id: id,
        pathPattern: pathPattern,
        method: method,
        faultType: faultType,
        remainingHits: remainingHits > 0 ? remainingHits - 1 : remainingHits,
      );
}

/// In-memory Network Chaos & API Fault Injection controller for QA testing.
///
/// Allows testers to simulate offline mode, slow 3G latency, or one-shot HTTP
/// errors on specific endpoints without toggling device Wi-Fi (keeping Discord
/// reporting and debug sessions alive).
class NetworkChaosController extends ChangeNotifier {
  bool _offlineMode = false;
  int _artificialDelayMs = 0;
  final List<ApiFaultRule> _faultRules = <ApiFaultRule>[];
  int _ruleSeq = 0;

  bool get offlineMode => _offlineMode;
  int get artificialDelayMs => _artificialDelayMs;
  List<ApiFaultRule> get faultRules =>
      List<ApiFaultRule>.unmodifiable(_faultRules);

  bool get isActive =>
      _offlineMode || _artificialDelayMs > 0 || _faultRules.isNotEmpty;

  String get summaryLabel {
    final List<String> parts = <String>[];
    if (_offlineMode) parts.add('Offline');
    if (_artificialDelayMs > 0) {
      final double sec = _artificialDelayMs / 1000.0;
      final String secStr =
          sec == sec.roundToDouble() ? '${sec.toInt()}s' : '${sec}s';
      parts.add('Chậm $secStr');
    }
    if (_faultRules.isNotEmpty) parts.add('Ép lỗi ${_faultRules.length} API');
    return parts.join(' · ');
  }

  void setOfflineMode(bool enabled) {
    if (_offlineMode == enabled) return;
    _offlineMode = enabled;
    notifyListeners();
  }

  void setArtificialDelayMs(int delayMs) {
    final int clamped = delayMs.clamp(0, 30000);
    if (_artificialDelayMs == clamped) return;
    _artificialDelayMs = clamped;
    notifyListeners();
  }

  ApiFaultRule addFaultRule({
    required String pathPattern,
    required ApiFaultType faultType,
    String? method,
    int remainingHits = 1,
  }) {
    final String trimmed = pathPattern.trim();
    _ruleSeq++;
    final ApiFaultRule rule = ApiFaultRule(
      id: 'chaos_$_ruleSeq',
      pathPattern: trimmed,
      method: method?.trim().toUpperCase(),
      faultType: faultType,
      remainingHits: remainingHits,
    );
    _faultRules.add(rule);
    notifyListeners();
    return rule;
  }

  void removeFaultRule(String id) {
    final int before = _faultRules.length;
    _faultRules.removeWhere((ApiFaultRule r) => r.id == id);
    if (_faultRules.length != before) {
      notifyListeners();
    }
  }

  /// Finds the first matching [ApiFaultRule], decrements its hit counter, and
  /// removes it if exhausted. Returns `null` if no rule matches.
  ApiFaultRule? consumeMatchingFault({
    required String method,
    required String path,
  }) {
    for (int i = 0; i < _faultRules.length; i++) {
      final ApiFaultRule rule = _faultRules[i];
      if (!rule.matches(method: method, path: path)) continue;
      if (rule.remainingHits > 0) {
        final ApiFaultRule next = rule.decrement();
        if (next.remainingHits <= 0) {
          _faultRules.removeAt(i);
        } else {
          _faultRules[i] = next;
        }
        notifyListeners();
      }
      return rule;
    }
    return null;
  }

  /// Resets all chaos modes back to normal network behavior.
  void reset() {
    if (!isActive) return;
    _offlineMode = false;
    _artificialDelayMs = 0;
    _faultRules.clear();
    notifyListeners();
  }
}
