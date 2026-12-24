import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'package:autotest_kit/src/models/models_src.dart';
import 'saved_test_case_model.dart';

export 'saved_test_case_model.dart';

/// Persists QA's saved test cases locally on the device (`saved_cases.json`).
class SavedCasesStore {
  SavedCasesStore(this._config);

  AutoTestKitConfig _config;

  final ValueNotifier<List<SavedTestCaseModel>> cases =
      ValueNotifier<List<SavedTestCaseModel>>(const <SavedTestCaseModel>[]);

  Future<void> init(AutoTestKitConfig config) async {
    _config = config;
    await load();
  }

  /// Releases in-memory cached cases without deleting persisted files on disk.
  void releaseMemory() {
    cases.value = const <SavedTestCaseModel>[];
  }

  Future<File?> _resolveFile() async {
    if (kIsWeb) return null;
    final Directory dir = await _config.resolveStorageDirectory();
    return File('${dir.path}${Platform.pathSeparator}saved_cases.json');
  }

  Future<void> load() async {
    try {
      final File? file = await _resolveFile();
      if (file == null || !file.existsSync()) return;
      final Object? decoded = jsonDecode(file.readAsStringSync());
      if (decoded is List<Object?>) {
        final List<SavedTestCaseModel> loaded = <SavedTestCaseModel>[];
        for (final Object? item in decoded) {
          if (item is Map<Object?, Object?>) {
            loaded.add(
              SavedTestCaseModel.fromJson(
                item.map(
                  (Object? k, Object? v) =>
                      MapEntry<String, Object?>(k.toString(), v),
                ),
              ),
            );
          }
        }
        cases.value = List<SavedTestCaseModel>.unmodifiable(loaded);
      }
    } on Object {
      // Ignore corrupt cache gracefully.
    }
  }

  Future<void> _persist(List<SavedTestCaseModel> list) async {
    cases.value = List<SavedTestCaseModel>.unmodifiable(list);
    try {
      final File? file = await _resolveFile();
      if (file == null) return;
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(
          list.map((SavedTestCaseModel c) => c.toJson()).toList(),
        ),
      );
    } on Object {
      // Keep in-memory state even if disk write fails in restricted sandbox.
    }
  }

  Future<SavedTestCaseModel> upsert(SavedTestCaseModel item) async {
    final List<SavedTestCaseModel> next = List<SavedTestCaseModel>.from(
      cases.value,
    );
    final int idx = next.indexWhere((SavedTestCaseModel c) => c.id == item.id);
    if (idx >= 0) {
      next[idx] = item;
    } else {
      next.insert(0, item);
    }
    await _persist(next);
    return item;
  }

  Future<void> updateVerdict({
    required String id,
    required SavedCaseStatus status,
    String note = '',
    String appVersion = '',
    List<ApiFingerprintModel>? baselineFingerprints,
  }) async {
    final String cleanVer = appVersion.trim();
    final List<SavedTestCaseModel> next =
        cases.value.map((SavedTestCaseModel c) {
      if (c.id != id) return c;
      final SavedCaseStatus? prev =
          c.status != SavedCaseStatus.untested && c.status != status
              ? c.status
              : c.previousStatus;
      return c.copyWith(
        status: status,
        previousStatus: prev,
        lastTestedVersion: cleanVer.isNotEmpty ? cleanVer : c.lastTestedVersion,
        lastRunAtIso: DateTime.now().toIso8601String(),
        lastNote: note.trim().isNotEmpty ? note.trim() : c.lastNote,
        apiFingerprints: baselineFingerprints ?? c.apiFingerprints,
      );
    }).toList();
    await _persist(next);
  }

  Future<void> delete(String id) async {
    final List<SavedTestCaseModel> next =
        cases.value.where((SavedTestCaseModel c) => c.id != id).toList();
    await _persist(next);
  }

  Future<void> clearAll() async {
    await _persist(const <SavedTestCaseModel>[]);
  }

  /// Synchronizes build-time bundled test cases into local storage:
  /// - Preserves any prior `passed` / `failed` / `lastNote` verdict on matching IDs.
  /// - Removes stale `bundle:*` cases from earlier builds that are no longer
  ///   included in the current build's selected features.
  /// - Never deletes QA's locally recorded or Git-synced cases.
  Future<int> syncBundledCases(List<SavedTestCaseModel> bundledCases) async {
    final Map<String, SavedTestCaseModel> existingById =
        <String, SavedTestCaseModel>{
      for (final SavedTestCaseModel c in cases.value) c.id: c,
    };

    // Keep all non-bundled cases (QA local recordings + GitLab synced cases).
    final List<SavedTestCaseModel> kept =
        cases.value.where((SavedTestCaseModel c) => !c.isBundled).toList();

    final List<SavedTestCaseModel> mergedBundled = <SavedTestCaseModel>[];
    for (final SavedTestCaseModel incoming in bundledCases) {
      final SavedTestCaseModel? prev = existingById[incoming.id];
      if (prev != null) {
        mergedBundled.add(
          incoming.copyWith(
            status: prev.status,
            lastRunAtIso: prev.lastRunAtIso,
            lastNote: prev.lastNote,
          ),
        );
      } else {
        mergedBundled.add(incoming);
      }
    }

    final List<SavedTestCaseModel> next = <SavedTestCaseModel>[
      ...mergedBundled,
      ...kept,
    ];
    await _persist(next);
    return mergedBundled.length;
  }

  /// Downloads a Discord attachment link (`https://cdn.discordapp.com/...`)
  /// or any HTTPS JSON / bundle / share-code URL and imports all cases cleanly.
  Future<({List<SavedTestCaseModel> imported, String? error})> importFromInput(
    String input,
  ) async {
    final String trimmed = input.trim();
    if (trimmed.isEmpty) {
      return (
        imported: const <SavedTestCaseModel>[],
        error: 'Chưa có dữ liệu để nhập.'
      );
    }
    String payload = trimmed;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      try {
        final Response<String> res = await Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 15),
            responseType: ResponseType.plain,
          ),
        ).get<String>(trimmed);
        payload = res.data ?? '';
      } on Object catch (err) {
        return (
          imported: const <SavedTestCaseModel>[],
          error: 'Không tải được file từ link: $err',
        );
      }
    }

    final List<SavedTestCaseModel> parsed =
        SavedTestCaseModel.tryImportMany(payload);
    if (parsed.isEmpty) {
      return (
        imported: const <SavedTestCaseModel>[],
        error:
            'Không nhận diện được định dạng Case. Hãy dán Link file _session.json / _backup.json từ Discord hoặc mã autotestkit://casez/...',
      );
    }
    for (final SavedTestCaseModel c in parsed) {
      await upsert(c);
    }
    return (imported: parsed, error: null);
  }
}
