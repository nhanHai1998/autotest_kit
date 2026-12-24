import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/data/data_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';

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

  Future<void> pingChannel(ReportChannelModel channel) async {
    _pingingChannelId = channel.id;
    _statusMessage = '';
    notifyListeners();

    AutoTestReportResult res;
    try {
      if (channel.kind == ReportChannelKind.discord) {
        res = await const DiscordWebhookReporter().sendPing(
          webhookUrl: channel.url,
          testerName: _testerName,
          appName: appName,
          threadId: channel.threadId,
          threadName: channel.threadName,
        );
        // Auto-save newly created Forum thread ID so subsequent sends stay in the same topic.
        if (res.success &&
            channel.threadId.trim().isEmpty &&
            res.referenceKey.trim().isNotEmpty) {
          final int idx = _channels.indexWhere(
            (ReportChannelModel c) => c.id == channel.id,
          );
          if (idx >= 0) {
            _channels[idx] = _channels[idx].copyWith(
              threadId: res.referenceKey.trim(),
            );
            await _persist(customSuccessMessage: res.message);
          }
        }
      } else if (channel.kind == ReportChannelKind.customWebhook) {
        res = await const CustomWebhookReporter().sendPing(
          target: channel,
          testerName: _testerName,
          appName: appName,
        );
      } else {
        res = AutoTestReportResult(
          reporterId: channel.id,
          success: channel.isValid,
          message: channel.isValid
              ? 'Cấu hình "${channel.name}" hợp lệ và sẵn sàng gửi.'
              : 'Thiếu thông tin bắt buộc cho "${channel.name}".',
        );
      }
    } on Object catch (err) {
      res = AutoTestReportResult(
        reporterId: channel.id,
        success: false,
        message: 'Lỗi kết nối "${channel.name}": $err',
      );
    }

    _pingingChannelId = null;
    _statusOk = res.success;
    _statusMessage = res.message;
    notifyListeners();
  }

  Future<void> saveGitConfig(GitSuiteConfigModel next) async {
    _gitConfig = next;
    notifyListeners();
    await _persist(
      customSuccessMessage: 'Đã lưu kết nối ${next.shortSummary}.',
    );
  }

  Future<void> clearGitConfig() async {
    _gitConfig = const GitSuiteConfigModel();
    notifyListeners();
    await _persist(customSuccessMessage: 'Đã gỡ cấu hình kho Git.');
  }

  Future<void> testGitConnection() async {
    if (!_gitConfig.isConfigured) {
      _statusOk = false;
      _statusMessage = 'Chưa cấu hình kho Git.';
      notifyListeners();
      return;
    }
    _testingGit = true;
    _statusMessage = '';
    notifyListeners();
    try {
      final List<GitRemoteFileEntry> files =
          await _gitDatasource.listCaseFiles(config: _gitConfig);
      _statusOk = true;
      _statusMessage =
          'Kết nối ${_gitConfig.provider.label} thành công! Tìm thấy ${files.length} file test case (.json/.yaml).';
    } on Object catch (err) {
      _statusOk = false;
      _statusMessage =
          'Không kết nối được ${_gitConfig.provider.label}: $err';
    } finally {
      _testingGit = false;
      notifyListeners();
    }
  }

  Future<void> upsertTestAccount(TestAccountProfileModel account) async {
    final int idx = _testAccounts.indexWhere(
      (TestAccountProfileModel a) => a.id == account.id,
    );
    if (idx >= 0) {
      _testAccounts[idx] = account;
    } else {
      _testAccounts.add(account);
    }
    if (_activeAccountId.isEmpty || _testAccounts.length == 1) {
      _activeAccountId = account.id;
    }
    notifyListeners();
    await _persist(
      customSuccessMessage: 'Đã lưu tài khoản kiểm thử "${account.label}".',
    );
  }

  Future<void> selectTestAccount(TestAccountProfileModel account) async {
    _activeAccountId = account.id;
    notifyListeners();
    await _persist(
      customSuccessMessage:
          'Đang dùng tài khoản "${account.label}" cho chạy loạt test.',
    );
  }

  Future<void> removeTestAccount(TestAccountProfileModel account) async {
    _testAccounts.removeWhere((TestAccountProfileModel a) => a.id == account.id);
    if (_activeAccountId == account.id) {
      _activeAccountId = _testAccounts.isNotEmpty ? _testAccounts.first.id : '';
    }
    notifyListeners();
    await _persist(
      customSuccessMessage: 'Đã xoá tài khoản "${account.label}".',
    );
  }

  String exportConfigCode(String currentTesterName) {
    _testerName = currentTesterName.trim();
    final AutoTestRuntimeSettings current = AutoTestRuntimeSettings(
      testerName: _testerName,
      channels: List<ReportChannelModel>.unmodifiable(_channels),
      gitConfig: _gitConfig,
      testAccounts: List<TestAccountProfileModel>.unmodifiable(_testAccounts),
      activeAccountId: _activeAccountId,
      loginCaseId: _loginCaseId,
    );
    _statusOk = true;
    _statusMessage =
        'Đã copy mã sao lưu 1 dòng! Dán lại trong 1 giây nếu đổi máy hoặc cài lại app.';
    notifyListeners();
    return current.exportConfigCode();
  }

  /// Exports ONLY shared team configuration (Discord/webhook channels with
  /// `moduleTags` and Git repo config) without personal `testerName` or saved
  /// `testAccounts` credentials so QA leads can safely share one line in chat.
  String exportTeamConfigCode() {
    final AutoTestRuntimeSettings shared = AutoTestRuntimeSettings(
      channels: List<ReportChannelModel>.unmodifiable(_channels),
      gitConfig: _gitConfig,
    );
    _statusOk = true;
    _statusMessage =
        'Đã copy mã chia sẻ Team (không kèm tên & mật khẩu tài khoản test)!';
    notifyListeners();
    return shared.exportConfigCode();
  }

  Future<String?> importConfigCode(String rawCode) async {
    final AutoTestRuntimeSettings? parsed =
        AutoTestRuntimeSettings.tryParseConfigCode(rawCode.trim());
    if (parsed == null) {
      _statusOk = false;
      _statusMessage =
          'Mã cấu hình chưa đúng định dạng (bắt đầu bằng autotestkit://cfg/).';
      notifyListeners();
      return null;
    }
    if (parsed.testerName.isNotEmpty) {
      _testerName = parsed.testerName;
    }
    _channels = List<ReportChannelModel>.from(parsed.effectiveChannels);
    if (parsed.gitConfig.isConfigured) {
      _gitConfig = parsed.gitConfig;
    }
    if (parsed.testAccounts.isNotEmpty) {
      _testAccounts = List<TestAccountProfileModel>.from(parsed.testAccounts);
      _activeAccountId = parsed.activeAccountId;
    }
    if (parsed.loginCaseId.isNotEmpty) {
      _loginCaseId = parsed.loginCaseId;
    }
    notifyListeners();
    await _persist(
      customSuccessMessage:
          'Đã khôi phục ${parsed.effectiveChannels.length} kênh${parsed.gitConfig.isConfigured ? ' + kho Git' : ''}${parsed.testAccounts.isNotEmpty ? ' + ${parsed.testAccounts.length} tài khoản test' : ''} thành công!',
    );
    return parsed.testerName.isNotEmpty ? parsed.testerName : _testerName;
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
