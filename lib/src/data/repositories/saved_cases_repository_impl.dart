import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/domain/domain_src.dart';
import 'package:autotest_kit/src/storage/storage_src.dart';
import 'package:autotest_kit/src/data/datasources/remote_case_fetcher.dart';

/// Data-layer implementation of [SavedCasesRepository] backed by local
/// [SavedCasesStore] and [RemoteCaseFetcher].
class SavedCasesRepositoryImpl implements SavedCasesRepository {
  SavedCasesRepositoryImpl({
    required this.store,
    this.remoteFetcher = const RemoteCaseFetcher(),
  });

  final SavedCasesStore store;
  final RemoteCaseFetcher remoteFetcher;

  @override
  ValueListenable<List<SavedTestCaseModel>> watchCases() => store.cases;

  @override
  List<SavedTestCaseModel> getAll() => store.cases.value;

  @override
  Future<SavedTestCaseModel> upsert(SavedTestCaseModel item) =>
      store.upsert(item);

  @override
  Future<void> updateVerdict({
    required String id,
    required SavedCaseStatus status,
    String note = '',
  }) =>
      store.updateVerdict(id: id, status: status, note: note);

  @override
  Future<void> delete(String id) => store.delete(id);

  @override
  Future<void> clearAll() => store.clearAll();

  @override
  Future<String> fetchRemotePayload(String url) => remoteFetcher.fetchText(url);
}
