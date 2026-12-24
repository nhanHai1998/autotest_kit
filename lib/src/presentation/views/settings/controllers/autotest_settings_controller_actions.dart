part of 'autotest_settings_controller.dart';

extension AutoTestSettingsControllerActions on AutoTestSettingsController {
  Future<void> pingChannel(ReportChannelModel channel) async {
    _pingingChannelId = channel.id;
    _statusMessage = '';
    _notify();

    AutoTestReportResult res;
    try {
      if (channel.kind == ReportChannelKind.discord) {
        res = await const DiscordWebhookReporter().sendPing(
          webhookUrl: channel.url,
          testerName: _testerName,
          appName: appName,
          threadId: channel.threadId,
          threadName: channel.resolvedThreadName(_testerName),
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
    _notify();
  }

  Future<void> saveGitConfig(GitSuiteConfigModel next) async {
    _gitConfig = next;
    _notify();
    await _persist(
      customSuccessMessage: 'Đã lưu kết nối ${next.shortSummary}.',
    );
  }

  Future<void> clearGitConfig() async {
    _gitConfig = const GitSuiteConfigModel();
    _notify();
    await _persist(customSuccessMessage: 'Đã gỡ cấu hình kho Git.');
  }

  Future<void> testGitConnection() async {
    if (!_gitConfig.isConfigured) {
      _statusOk = false;
      _statusMessage = 'Chưa cấu hình kho Git.';
      _notify();
      return;
    }
    _testingGit = true;
    _statusMessage = '';
    _notify();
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
      _notify();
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
    _notify();
    await _persist(
      customSuccessMessage: 'Đã lưu tài khoản kiểm thử "${account.label}".',
    );
  }

  Future<void> selectTestAccount(TestAccountProfileModel account) async {
    _activeAccountId = account.id;
    _notify();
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
    _notify();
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
    _notify();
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
    _notify();
    return shared.exportConfigCode();
  }

  Future<String?> importConfigCode(String rawCode) async {
    final AutoTestRuntimeSettings? parsed =
        AutoTestRuntimeSettings.tryParseConfigCode(rawCode.trim());
    if (parsed == null) {
      _statusOk = false;
      _statusMessage =
          'Mã cấu hình chưa đúng định dạng (bắt đầu bằng autotestkit://cfg/).';
      _notify();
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
    _notify();
    await _persist(
      customSuccessMessage:
          'Đã khôi phục ${parsed.effectiveChannels.length} kênh${parsed.gitConfig.isConfigured ? ' + kho Git' : ''}${parsed.testAccounts.isNotEmpty ? ' + ${parsed.testAccounts.length} tài khoản test' : ''} thành công!',
    );
    return parsed.testerName.isNotEmpty ? parsed.testerName : _testerName;
  }
}
