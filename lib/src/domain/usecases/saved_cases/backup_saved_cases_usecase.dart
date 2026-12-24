import 'package:autotest_kit/src/models/models_src.dart';
import 'package:autotest_kit/src/reporters/reporters_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';

/// Single-responsibility UseCase: uploads the entire on-device Saved Cases
/// library as `autotest_cases_backup.json` to a Discord channel.
class BackupSavedCasesUseCase {
  const BackupSavedCasesUseCase({
    this.discordReporter = const DiscordWebhookReporter(),
  });

  final DiscordWebhookReporter discordReporter;

  Future<AutoTestReportResult> call({
    required ReportChannelModel targetChannel,
    required List<SavedTestCaseModel> cases,
    required String testerName,
    required String appName,
  }) async {
    if (cases.isEmpty) {
      return const AutoTestReportResult(
        reporterId: 'discord',
        success: false,
        message: 'Chưa có case nào để sao lưu.',
      );
    }
    return discordReporter.sendSavedCasesBackup(
      webhookUrl: targetChannel.url,
      testerName: testerName,
      appName: appName,
      bundleJson: SavedTestCaseModel.exportBundleJson(cases),
      caseCount: cases.length,
      threadId: targetChannel.threadId,
      threadName: targetChannel.threadName,
    );
  }
}
