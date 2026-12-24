part of 'autotest_floating_overlay.dart';

extension _OverlayXrayActions on _AutoTestFloatingOverlayState {
  Future<void> _openKeyXray() async {
    _setState(() {
      _isExpanded = false;
      _isDocked = true;
      _isOverlaySheetOpen = true;
    });
    AutoTestKit.recorder.setPaused(true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;
      final String route = AutoTestKit.recorder.currentRoute;
      final List<VisualKeyItem> items =
          await AutoTestKit.recorder.captureVisualKeyItemsAsync();
      final ScreenSnapshotModel snap = SemanticsHitTester.captureScreenSnapshot(
        route: route,
        screenKey: route,
        trigger: 'xray_compare',
      );
      final ScreenMapDiffModel diff = AutoTestKit.baselineMaps.compare(snap);
      if (!mounted) return;
      _setState(() {
        _xrayRoute = route;
        _xrayItems = items;
        _xrayBaselineDiff = diff;
        _isKeyXrayOpen = true;
      });
    } catch (e) {
      AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        _setState(() {
          _isKeyXrayOpen = false;
          _isOverlaySheetOpen = false;
        });
        _showQuickToast('Không mở được Soi Key: $e');
      }
    }
  }

  Future<void> _rescanKeyXray() async {
    _setState(() => _isKeyXrayOpen = false);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;
      final String route = AutoTestKit.recorder.currentRoute;
      final List<VisualKeyItem> items =
          await AutoTestKit.recorder.captureVisualKeyItemsAsync();
      final ScreenSnapshotModel snap = SemanticsHitTester.captureScreenSnapshot(
        route: route,
        screenKey: route,
        trigger: 'xray_compare',
      );
      final ScreenMapDiffModel diff = AutoTestKit.baselineMaps.compare(snap);
      if (!mounted) return;
      _setState(() {
        _xrayRoute = route;
        _xrayItems = items;
        _xrayBaselineDiff = diff;
        _isKeyXrayOpen = true;
      });
    } catch (e) {
      AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        _setState(() {
          _isKeyXrayOpen = false;
          _isOverlaySheetOpen = false;
        });
        _showQuickToast('Quét lại Key thất bại: $e');
      }
    }
  }

  Future<void> _saveCurrentScreenAsBaseline() async {
    final String route = _xrayRoute;
    final ScreenSnapshotModel snap = SemanticsHitTester.captureScreenSnapshot(
      route: route,
      screenKey: route,
      trigger: 'baseline_save',
    );
    await AutoTestKit.baselineMaps.saveBaseline(snap);
    if (!mounted) return;
    final ScreenMapDiffModel refreshed = AutoTestKit.baselineMaps.compare(snap);
    _setState(() => _xrayBaselineDiff = refreshed);
    _showQuickToast(
      '✅ Đã lưu Bản chuẩn cho $route (${snap.keys.length} Key)!',
    );
  }

  void _closeKeyXray() {
    AutoTestKit.recorder.setPaused(false);
    _setState(() {
      _isKeyXrayOpen = false;
      _isOverlaySheetOpen = false;
    });
  }

  Future<void> _reportMissingKeysToDev(
    List<VisualKeyItem> missingItems,
  ) async {
    if (missingItems.isEmpty) {
      _showQuickToast('Màn hình này chưa phát hiện phần tử thiếu Key.');
      return;
    }
    final Size logicalSize = MediaQuery.sizeOf(context);
    final String device = OverlayReportHelpers.deviceSummary(context);
    final String route = _xrayRoute;
    final List<VisualKeyItem> keyedItems =
        _xrayItems.where((VisualKeyItem e) => e.hasKey).toList();

    // Hide X-Ray HUD briefly so the base app screenshot is crisp & unobstructed.
    _setState(() => _isKeyXrayOpen = false);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!mounted) return;

      final BugAnnotatorPage page =
          await OverlayReportHelpers.buildMissingKeysBugPage(
        logicalSize: logicalSize,
        device: device,
        route: route,
        missingItems: missingItems,
        keyedItems: keyedItems,
      );
      if (!mounted) return;

      if (_resolveNavigator(context) == null) {
        _showQuickToast('Không tìm thấy Navigator để mở form báo thiếu Key.');
        return;
      }
      await _pushPage<bool>(page);
    } catch (e) {
      if (mounted) {
        _showQuickToast('Không mở được form báo thiếu Key: $e');
      }
    } finally {
      AutoTestKit.recorder.setPaused(false);
      if (mounted) {
        _setState(() {
          _isKeyXrayOpen = false;
          _isOverlaySheetOpen = false;
        });
      }
    }
  }
}
