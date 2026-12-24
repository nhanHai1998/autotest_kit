part of 'autotest_action_recorder.dart';

extension _ActionRecorderGeometry on AutoTestActionRecorder {
  String _toLocalPercent({
    required Offset? position,
    required RecordedBoundsModel bounds,
  }) {
    if (position == null || bounds.width <= 0 || bounds.height <= 0) return '';
    final double x =
        ((position.dx - bounds.left) / bounds.width * 100).clamp(0.0, 100.0);
    final double y =
        ((position.dy - bounds.top) / bounds.height * 100).clamp(0.0, 100.0);
    return '${x.toStringAsFixed(1)}%,${y.toStringAsFixed(1)}%';
  }

  String _resolveSwipePane(Offset logicalPos) {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return '';
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final double w = view.physicalSize.width / dpr;
    if (w < 600) return '';
    return logicalPos.dx < w * 0.5 ? 'left' : 'right';
  }

  String _toPercentPoint(Offset logicalPos) {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return '';
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final double w = view.physicalSize.width / dpr;
    final double h = view.physicalSize.height / dpr;
    if (w <= 0 || h <= 0) return '';
    final int xPct = ((logicalPos.dx / w) * 100).round().clamp(0, 100);
    final int yPct = ((logicalPos.dy / h) * 100).round().clamp(0, 100);
    return '$xPct%,$yPct%';
  }

  bool _isKeyboardOpen() {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return false;
    return WidgetsBinding
            .instance.platformDispatcher.views.first.viewInsets.bottom >
        0;
  }

  String _resolveSwipeDirection(Offset delta) {
    if (delta.dx.abs() > delta.dy.abs()) {
      return delta.dx > 0 ? 'RIGHT' : 'LEFT';
    }
    return delta.dy > 0 ? 'DOWN' : 'UP';
  }

  String _buildSwipePath({
    required Offset from,
    required Offset to,
    required int durationMs,
  }) {
    if (WidgetsBinding.instance.platformDispatcher.views.isEmpty) return '';
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final double dpr = view.devicePixelRatio > 0 ? view.devicePixelRatio : 1.0;
    final double w = view.physicalSize.width / dpr;
    final double h = view.physicalSize.height / dpr;
    if (w <= 0 || h <= 0) return '';
    String pt(Offset o) =>
        '${(o.dx / w * 100).clamp(0.0, 100.0).toStringAsFixed(1)}%,'
        '${(o.dy / h * 100).clamp(0.0, 100.0).toStringAsFixed(1)}%';
    final int ms = durationMs.clamp(80, 1200);
    return '${pt(from)}>${pt(to)}@$ms';
  }
}
