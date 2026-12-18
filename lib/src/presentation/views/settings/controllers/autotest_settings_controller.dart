import 'package:flutter/foundation.dart';

import '../../../../config/autotest_kit_config.dart';
import '../../../../models/report_channel_model.dart';
import '../../../../reporters/autotest_reporter.dart';
import '../../../../reporters/custom_webhook_reporter.dart';
import '../../../../reporters/discord_webhook_reporter.dart';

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
  }

  final AutoTestKitConfig Function() _readConfig;
  final AutoTestRuntimeSettings Function() _readSettings;
  final Future<void> Function(AutoTestRuntimeSettings) _saveSettings;

  String _testerName = '';
  List<ReportChannelModel> _channels = <ReportChannelModel>[];
  bool _saving = false;
  String? _pingingChannelId;
  String _statusMessage = '';
  bool _statusOk = true;

  String get appName => _readConfig().appName;
  String get environment => _readConfig().environment;
  String get testerName => _testerName;
  List<ReportChannelModel> get channels =>
      List<ReportChannelModel>.unmodifiable(_channels);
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
        );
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

  String exportConfigCode(String currentTesterName) {
    _testerName = currentTesterName.trim();
    final AutoTestRuntimeSettings current = AutoTestRuntimeSettings(
      testerName: _testerName,
      channels: List<ReportChannelModel>.unmodifiable(_channels),
    );
    _statusOk = true;
    _statusMessage =
        'Đã copy mã sao lưu 1 dòng! Dán lại trong 1 giây nếu đổi máy hoặc cài lại app.';
    notifyListeners();
    return current.exportConfigCode();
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
    _testerName = parsed.testerName;
    _channels = List<ReportChannelModel>.from(parsed.effectiveChannels);
    notifyListeners();
    await _persist(
      customSuccessMessage:
          'Đã khôi phục ${parsed.effectiveChannels.length} kênh thành công!',
    );
    return parsed.testerName;
  }

  Future<void> _persist({String? customSuccessMessage}) async {
    _saving = true;
    notifyListeners();
    try {
      final AutoTestRuntimeSettings next = AutoTestRuntimeSettings(
        testerName: _testerName,
        channels: List<ReportChannelModel>.unmodifiable(_channels),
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
