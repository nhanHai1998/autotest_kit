import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:autotest_kit/src/models/models_src.dart';

/// Persisted snapshot of an in-progress recording session so QA never loses
/// recorded steps if the host app crashes or gets killed by the OS mid-test.
class RecordingDraftModel {
  const RecordingDraftModel({
    required this.startedAtIso,
    required this.savedAtIso,
    required this.steps,
    this.route = '/',
    this.draftTitle = '',
    this.draftExpected = '',
    this.draftGroupName = '',
    this.draftParentCaseCode = '',
  });

  factory RecordingDraftModel.fromJson(Map<String, Object?> json) {
    String str(String key) => json[key] is String ? json[key]! as String : '';
    final List<RecordedStepModel> parsedSteps = <RecordedStepModel>[];
    final Object? rawSteps = json['steps'];
    if (rawSteps is List<Object?>) {
      for (final Object? item in rawSteps) {
        if (item is Map<Object?, Object?>) {
          parsedSteps.add(
            RecordedStepModel.fromJson(
              item.map(
                (Object? k, Object? v) =>
                    MapEntry<String, Object?>(k.toString(), v),
              ),
            ),
          );
        }
      }
    }
    return RecordingDraftModel(
      startedAtIso: str('startedAtIso'),
      savedAtIso: str('savedAtIso'),
      route: str('route').isNotEmpty ? str('route') : '/',
      draftTitle: str('draftTitle'),
      draftExpected: str('draftExpected'),
      draftGroupName: str('draftGroupName'),
      draftParentCaseCode: str('draftParentCaseCode'),
      steps: List<RecordedStepModel>.unmodifiable(parsedSteps),
    );
  }

  final String startedAtIso;
  final String savedAtIso;
  final String route;
  final String draftTitle;
  final String draftExpected;
  final String draftGroupName;
  final String draftParentCaseCode;
  final List<RecordedStepModel> steps;

  bool get hasSteps => steps.isNotEmpty;

  Map<String, Object?> toJson() => <String, Object?>{
        'startedAtIso': startedAtIso,
        'savedAtIso': savedAtIso,
        'route': route,
        'draftTitle': draftTitle,
        'draftExpected': draftExpected,
        'draftGroupName': draftGroupName,
        'draftParentCaseCode': draftParentCaseCode,
        'steps': steps.map((RecordedStepModel s) => s.toJson()).toList(),
      };
}

/// Disk-backed crash-recovery store for in-progress QA recording drafts.
class RecordingDraftStore {
  RecordingDraftStore({Future<Directory> Function()? directoryProvider})
      : _directoryProvider =
            directoryProvider ?? (() async => Directory.systemTemp);

  static const String _fileName = 'autotest_recording_draft.json';
  final Future<Directory> Function() _directoryProvider;
  RecordingDraftModel? _queuedDraft;
  bool _writing = false;

  Future<File> _resolveFile() async {
    final Directory dir = await _directoryProvider();
    return File('${dir.path}${Platform.pathSeparator}$_fileName');
  }

  /// Coalesced async auto-save called after each recorded/undone step without
  /// spawning pending timers or stalling frame rendering.
  void scheduleSave(RecordingDraftModel draft) {
    _queuedDraft = draft;
    if (_writing) return;
    _writing = true;
    unawaited(_drainQueue());
  }

  Future<void> _drainQueue() async {
    try {
      while (_queuedDraft != null) {
        final RecordingDraftModel next = _queuedDraft!;
        _queuedDraft = null;
        await saveNow(next);
      }
    } finally {
      _writing = false;
    }
  }

  /// Immediately persists [draft] to disk (e.g. on app lifecycle pause).
  Future<void> saveNow(RecordingDraftModel draft) async {
    try {
      final File file = await _resolveFile();
      if (!draft.hasSteps) {
        if (file.existsSync()) await file.delete();
        return;
      }
      await file.writeAsString(jsonEncode(draft.toJson()), flush: true);
    } on Object {
      // Never crash host app on draft persistence failure.
    }
  }

  /// Loads any unfinished recording draft left over from an earlier session.
  Future<RecordingDraftModel?> loadDraft() async {
    try {
      final File file = await _resolveFile();
      if (!file.existsSync()) return null;
      final String raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) return null;
      final RecordingDraftModel draft = RecordingDraftModel.fromJson(
        decoded.map(
          (Object? k, Object? v) => MapEntry<String, Object?>(k.toString(), v),
        ),
      );
      return draft.hasSteps ? draft : null;
    } on Object {
      return null;
    }
  }

  /// Deletes the saved draft once QA finishes saving or explicitly discards it.
  Future<void> clearDraft() async {
    _queuedDraft = null;
    try {
      final File file = await _resolveFile();
      if (file.existsSync()) await file.delete();
    } on Object {
      // Ignore file removal errors.
    }
  }
}
