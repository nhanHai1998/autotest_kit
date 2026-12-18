import 'dart:convert';
import 'dart:io';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'autotest_reporter.dart';

/// Persists every recorded session / bug bundle locally under
/// `<storageDir>/autotest_recordings/<timestamp>_<slug>/` for offline backup
/// and 1-command `adb pull` into the desktop Control Panel.
class LocalFileReporter implements AutoTestReporter {
  LocalFileReporter(this.config);

  final AutoTestKitConfig config;

  @override
  String get id => 'local_file';

  @override
  String get displayName => 'Lưu máy (ADB Pull)';

  @override
  bool isConfigured(AutoTestRuntimeSettings settings) => true;

  @override
  Future<AutoTestReportResult> send(AutoTestReportBundle bundle) async {
    final Directory baseDir = await config.resolveStorageDirectory();
    final String ts = _timestampSlug(DateTime.now());
    final String rawName = bundle.bug?.title.isNotEmpty ?? false
        ? bundle.bug!.title
        : bundle.session.sessionName;
    final String slug = _slugify(rawName);
    final Directory outDir = Directory(
      '${baseDir.path}${Platform.pathSeparator}autotest_recordings${Platform.pathSeparator}${ts}_$slug',
    );
    outDir.createSync(recursive: true);

    const JsonEncoder pretty = JsonEncoder.withIndent('  ');

    final File sessionFile = File(
      '${outDir.path}${Platform.pathSeparator}session.json',
    );
    sessionFile.writeAsStringSync(pretty.convert(bundle.session.toJson()));

    final File yamlFile = File(
      '${outDir.path}${Platform.pathSeparator}draft.yaml',
    );
    yamlFile.writeAsStringSync(bundle.draftYaml);

    if (bundle.excelStepsCsv.isNotEmpty) {
      final File csvFile = File(
        '${outDir.path}${Platform.pathSeparator}${bundle.session.fileStem}_steps.csv',
      );
      csvFile.writeAsStringSync(bundle.excelStepsCsv);
    }

    if (bundle.aiPromptMarkdown.isNotEmpty) {
      final File promptFile = File(
        '${outDir.path}${Platform.pathSeparator}${bundle.session.fileStem}_ai_prompt.md',
      );
      promptFile.writeAsStringSync(bundle.aiPromptMarkdown);
    }

    if (bundle.screenMapsJson.isNotEmpty) {
      final File mapFile = File(
        '${outDir.path}${Platform.pathSeparator}${bundle.session.fileStem}_screen_maps.json',
      );
      mapFile.writeAsStringSync(bundle.screenMapsJson);
    }

    if (bundle.attachedApis.isNotEmpty || bundle.session.apiEntries.isNotEmpty) {
      final List<RecordedApiEntryModel> apis = bundle.attachedApis.isNotEmpty
          ? bundle.attachedApis
          : bundle.session.apiEntries;
      final File apiFile = File(
        '${outDir.path}${Platform.pathSeparator}api_trace.json',
      );
      apiFile.writeAsStringSync(
        pretty.convert(<String, Object?>{
          'count': apis.length,
          'entries': apis.map((RecordedApiEntryModel a) => a.toJson()).toList(),
        }),
      );
    }

    if (bundle.annotatedScreenshotPng != null &&
        bundle.annotatedScreenshotPng!.isNotEmpty) {
      final File pngFile = File(
        '${outDir.path}${Platform.pathSeparator}bug_annotated.png',
      );
      pngFile.writeAsBytesSync(bundle.annotatedScreenshotPng!);
    }

    return AutoTestReportResult(
      reporterId: id,
      success: true,
      message: 'Đã lưu tại ${outDir.path}',
      localPath: outDir.path,
    );
  }

  String _timestampSlug(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}${two(dt.month)}${two(dt.day)}_${two(dt.hour)}${two(dt.minute)}${two(dt.second)}';
  }

  String _slugify(String raw) {
    final String clean = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (clean.isEmpty) return 'session';
    return clean.length > 40 ? clean.substring(0, 40) : clean;
  }
}
