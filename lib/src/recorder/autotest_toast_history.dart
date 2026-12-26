import 'package:flutter/foundation.dart';

/// A transient toast / notification captured from the host app so QA can pin
/// or verify toast assertions even after the toast disappears in 2 seconds.
class RecordedToastEntryModel {
  const RecordedToastEntryModel({
    required this.seq,
    required this.message,
    required this.type,
    required this.route,
    required this.timestamp,
  });

  final int seq;
  final String message;

  /// Normalized toast kind: `success`, `error`, `warning`, or `info`.
  final String type;
  final String route;
  final DateTime timestamp;

  bool get isErrorOrWarning => type == 'error' || type == 'warning';
}

/// In-memory ring buffer storing the most recent app toasts (newest-first).
class AutoTestToastHistory {
  static const int _maxEntries = 30;

  final List<RecordedToastEntryModel> _entries = <RecordedToastEntryModel>[];
  final ValueNotifier<int> count = ValueNotifier<int>(0);
  int _seq = 0;

  int get latestSeq => _seq;

  List<RecordedToastEntryModel> get entries =>
      List<RecordedToastEntryModel>.unmodifiable(_entries);

  /// Records a toast emitted by the host app.
  void record({
    required String message,
    String type = 'info',
    String route = '',
  }) {
    final String cleaned = message.trim();
    if (cleaned.isEmpty) return;
    _seq++;
    _entries.insert(
      0,
      RecordedToastEntryModel(
        seq: _seq,
        message: cleaned,
        type: type.trim().toLowerCase().isEmpty
            ? 'info'
            : type.trim().toLowerCase(),
        route: route,
        timestamp: DateTime.now(),
      ),
    );
    if (_entries.length > _maxEntries) {
      _entries.removeRange(_maxEntries, _entries.length);
    }
    count.value = _entries.length;
  }

  /// Returns all toasts recorded strictly after [afterSeq] (newest-first).
  List<RecordedToastEntryModel> entriesAfter(int afterSeq) {
    return _entries
        .where((RecordedToastEntryModel e) => e.seq > afterSeq)
        .toList();
  }

  void clear() {
    _entries.clear();
    count.value = 0;
  }
}
