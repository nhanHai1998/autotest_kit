import 'package:flutter/cupertino.dart';

/// User choice from [showMissingChannelDialog].
enum MissingChannelAction { connect, pick, localOnly, cancel }

/// Shared iOS alert dialog shown when QA attempts to send a bug report or
/// recorded session without any connected or selected Webhook channel.
Future<MissingChannelAction> showMissingChannelDialog({
  required BuildContext context,
  required int savedChannelCount,
  required String subjectLabel,
}) async {
  if (savedChannelCount == 0) {
    final MissingChannelAction? res = await showCupertinoDialog<MissingChannelAction>(
      context: context,
      builder: (BuildContext ctx) => CupertinoAlertDialog(
        title: Text('Chưa gắn kênh nhận $subjectLabel'),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Bạn chưa kết nối Webhook Discord / Jira / Slack nào nên chưa thể gửi $subjectLabel cho Dev.\n\nBạn muốn gắn kênh ngay bây giờ không?',
          ),
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(MissingChannelAction.connect),
            child: const Text('Gắn Webhook ngay'),
          ),
          CupertinoDialogAction(
            onPressed: () =>
                Navigator.of(ctx).pop(MissingChannelAction.localOnly),
            child: const Text('Chỉ lưu trên máy'),
          ),
          CupertinoDialogAction(
            onPressed: () => Navigator.of(ctx).pop(MissingChannelAction.cancel),
            child: const Text('Huỷ'),
          ),
        ],
      ),
    );
    return res ?? MissingChannelAction.cancel;
  }

  final MissingChannelAction? res = await showCupertinoDialog<MissingChannelAction>(
    context: context,
    builder: (BuildContext ctx) => CupertinoAlertDialog(
      title: const Text('Chưa chọn Dev / Kênh nhận'),
      content: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          'Bạn đã lưu $savedChannelCount kênh nhưng chưa tick chọn người nhận nào. Hãy chọn ít nhất 1 Dev để gửi đi.',
        ),
      ),
      actions: <Widget>[
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(MissingChannelAction.pick),
          child: const Text('Chọn kênh nhận'),
        ),
        CupertinoDialogAction(
          onPressed: () => Navigator.of(ctx).pop(MissingChannelAction.localOnly),
          child: const Text('Chỉ lưu trên máy'),
        ),
      ],
    ),
  );
  return res ?? MissingChannelAction.cancel;
}
