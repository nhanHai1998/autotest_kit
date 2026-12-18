import 'package:flutter/foundation.dart';

import '../../storage/saved_cases_store.dart';

/// Domain contract for persisting and retrieving on-device QA test cases.
abstract interface class SavedCasesRepository {
  ValueListenable<List<SavedTestCaseModel>> watchCases();

  List<SavedTestCaseModel> getAll();

  Future<SavedTestCaseModel> upsert(SavedTestCaseModel item);

  Future<void> updateVerdict({
    required String id,
    required SavedCaseStatus status,
    String note = '',
  });

  Future<void> delete(String id);

  Future<void> clearAll();

  Future<String> fetchRemotePayload(String url);
}
