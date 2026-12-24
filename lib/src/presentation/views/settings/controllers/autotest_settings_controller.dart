import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';

part 'autotest_settings_controller_actions.dart';

/// Presentation controller (Clean Architecture) for `AutoTestSettingsPage`.
///
/// Owns channel list state, persistence, ping verification, and 1-line config
/// backup/restore. Zero `BuildContext` or widget imports.
class AutoTestSettingsController extends ChangeNotifier {
  AutoTestSettingsController({
    required AutoTestKitConfig Function() readConfig,
    required AutoTestRuntimeSettings Function() readSettings,
    required Future<void> Function(AutoTestRuntimeSettings) saveSettings,
  })  : _readConfig = readConfig,
        _readSettings = readSettings,
        _saveSettings = saveSettings {
    final AutoTestRuntimeSettings current = _readSettings();
    _testerName = current.testerName;
    _channels = List<ReportChannelModel>.from(current.effectiveChannels);
    _gitConfig = current.gitConfig;
    _testAccounts = List<TestAccountProfileModel>.from(current.testAccounts);
    _activeAccountId = current.activeAccountId;
    _loginCaseId = current.loginCaseId;
  }

  final AutoTestKitConfig Function() _readConfig;
  final AutoTestRuntimeSettings Function() _readSettings;
  final Future<void> Function(AutoTestRuntimeSettings) _saveSettings;
  final GitCaseRemoteDatasource _gitDatasource = const GitCaseRemoteDatasource();

  String _testerName = '';
  List<ReportChannelModel> _channels = <ReportChannelModel>[];
  GitSuiteConfigModel _gitConfig = const GitSuiteConfigModel();
  List<TestAccountProfileModel> _testAccounts = <TestAccountProfileModel>[];
  String _activeAccountId = '';
  String _loginCaseId = '';
  bool _saving = false;
  bool _testingGit = false;
  String? _pingingChannelId;
  String _statusMessage = '';
  bool _statusOk = true;

  void _notify() => notifyListeners();

  String get appName => _readConfig().appName;
  String get environment => _readConfig().environment;
  String get testerName => _testerName;
  List<ReportChannelModel> get channels =>
      List<ReportChannelModel>.unmodifiable(_channels);
  GitSuiteConfigModel get gitConfig => _gitConfig;
  List<TestAccountProfileModel> get testAccounts =>
      List<TestAccountProfileModel>.unmodifiable(_testAccounts);
  String get activeAccountId => _activeAccountId;
  bool get testingGit => _testingGit;
  int get activeCount =>
      _channels.where((ReportChannelModel c) => c.enabledByDefault).length;
  bool get saving => _saving;
  String? get pingingChannelId => _pingingChannelId;
  String get statusMessage => _statusMessage;
  bool get statusOk => _statusOk;

  void dismissStatus() {
    _statusMessage = '';
    notifyListeners();
  }

  Future<void> saveTesterName(String name) async {
    _testerName = name.trim();
    await _persist(
      customSuccessMessage: 'Đã lưu tên người test "$_testerName".',
    );
  }

  Future<void> upsertChannel(ReportChannelModel saved) async {
    final int idx = _channels.indexWhere(
      (ReportChannelModel c) => c.id == saved.id,
    );
    if (idx >= 0) {
      _channels[idx] = saved;
    } else {
      _channels.add(saved);
    }
    notifyListeners();
    await _persist(
      customSuccessMessage: 'Đã kết nối và lưu kênh "${saved.name}".',
    );
  }

  Future<void> activateOnlyChannel(ReportChannelModel target) async {
    _channels = _channels
        .map(
          (ReportChannelModel c) =>
              c.copyWith(enabledByDefault: c.id == target.id),
        )
        .toList();
    notifyListeners();
    await _persist(
      customSuccessMessage:
          'Đã chuyển sang chỉ gửi cho "${target.name}" (các kênh khác tạm tắt).',
    );
  }

  Future<void> toggleChannelDefault({
    required ReportChannelModel channel,
    required bool enabled,
  }) async {
    final int idx = _channels.indexWhere(
      (ReportChannelModel c) => c.id == channel.id,
    );
    if (idx < 0) return;
    _channels[idx] = channel.copyWith(enabledByDefault: enabled);
    notifyListeners();
    await _persist(
      customSuccessMessage: enabled
          ? 'Đã bật mặc định cho "${channel.name}".'
          : 'Đã tắt mặc định cho "${channel.name}".',
    );
  }

  Future<void> removeChannel(ReportChannelModel channel) async {
    _channels.removeWhere((ReportChannelModel c) => c.id == channel.id);
    notifyListeners();
    await _persist(customSuccessMessage: 'Đã gỡ kênh "${channel.name}".');
  }

  Future<void> _persist({String? customSuccessMessage}) async {
    _saving = true;
    notifyListeners();
    try {
      final AutoTestRuntimeSettings next = AutoTestRuntimeSettings(
        testerName: _testerName,
        channels: List<ReportChannelModel>.unmodifiable(_channels),
        gitConfig: _gitConfig,
        testAccounts: List<TestAccountProfileModel>.unmodifiable(_testAccounts),
        activeAccountId: _activeAccountId,
        loginCaseId: _loginCaseId,
      );
      await _saveSettings(next);
      _statusOk = true;
      _statusMessage = customSuccessMessage ??
          'Đã lưu cấu hình (${_channels.length} kênh) vào máy.';
    } on Object catch (err) {
      _statusOk = false;
      _statusMessage = 'Lưu thất bại: $err';
    } finally {
      _saving = false;
      notifyListeners();
    }
  }
}
