import 'package:dio/dio.dart';

import '../../../core/storage/local_job_store.dart';
import '../../try_on/data/models/job_model.dart';
import 'history_repository.dart';
import 'models/history_item_model.dart';

/// Standalone on-device implementation of [HistoryRepository].
///
/// Persists saved try-on outfits and their input/result images directly
/// in the device's application documents directory via [LocalJobStore].
class LocalHistoryRepository extends HistoryRepository {
  const LocalHistoryRepository({
    required super.dioClient,
    required this.store,
  });

  final LocalJobStore store;

  @override
  Future<JobModel> saveJob(
    String jobId, {
    CancelToken? cancelToken,
  }) async {
    final record = await store.saveJob(jobId.trim());
    return record.toJobModel();
  }

  @override
  Future<HistoryListModel> getHistoryList({
    int limit = 20,
    int offset = 0,
    CancelToken? cancelToken,
  }) {
    return store.listSavedJobs(limit: limit, offset: offset);
  }

  @override
  Future<HistoryItemModel> getHistoryDetail(
    String jobId, {
    CancelToken? cancelToken,
  }) {
    return store.getSavedJobDetail(jobId.trim());
  }

  @override
  Future<void> deleteHistoryItem(
    String jobId, {
    CancelToken? cancelToken,
  }) {
    return store.deleteJob(jobId.trim());
  }
}
