import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'autotest_reporter.dart';

/// Remembers Forum topics created by a send so the NEXT report from this device
/// goes into the SAME topic (one topic per tester) instead of opening a new one.
extension DiscordThreadLearner on AutoTestRuntimeSettings {
  /// Returns updated settings when at least one channel learned a topic id,
  /// otherwise `null`. Existing channels, accounts, Git and Jira config are kept.
  AutoTestRuntimeSettings? learnForumThreads({
    required List<ReportChannelModel> sentTo,
    required List<AutoTestReportResult> results,
  }) {
    final Map<String, String> learned = <String, String>{};
    for (final ReportChannelModel ch in sentTo) {
      if (ch.kind != ReportChannelKind.discord) continue;
      if (ch.threadId.trim().isNotEmpty) continue;
      if (ch.resolvedThreadName(testerName).isEmpty) continue;
      for (final AutoTestReportResult r in results) {
        if (r.reporterId == ch.name &&
            r.success &&
            r.referenceKey.trim().isNotEmpty) {
          learned[ch.id] = r.referenceKey.trim();
          break;
        }
      }
    }
    if (learned.isEmpty) return null;
    final List<ReportChannelModel> base =
        channels.isNotEmpty ? channels : effectiveChannels;
    return copyWith(
      channels: List<ReportChannelModel>.unmodifiable(<ReportChannelModel>[
        for (final ReportChannelModel c in base)
          if (learned.containsKey(c.id))
            c.copyWith(threadId: learned[c.id])
          else
            c,
      ]),
    );
  }
}
