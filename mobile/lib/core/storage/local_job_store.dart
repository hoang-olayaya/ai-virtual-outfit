import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/history/data/models/history_item_model.dart';
import '../../features/try_on/data/models/job_model.dart';
import '../network/api_error.dart';

/// Internal persisted record for a local try-on job stored in `jobs_index.json`.
class LocalJobRecord {
  const LocalJobRecord({
    required this.jobId,
    required this.status,
    required this.personFileName,
    required this.garmentFileName,
    required this.createdAt,
    required this.updatedAt,
    this.idempotencyKey,
    this.resultFileName,
    this.error,
    this.isSaved = false,
    this.savedAt,
    this.completedAt,
  });

  final String jobId;
  final String? idempotencyKey;
  final JobStatus status;
  final String personFileName;
  final String garmentFileName;
  final String? resultFileName;
  final JobErrorDetailModel? error;
  final bool isSaved;
  final DateTime? savedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? completedAt;

  JobModel toJobModel() {
    return JobModel(
      jobId: jobId,
      status: status,
      personImageUrl: 'local://jobs/$jobId/inputs/person',
      garmentImageUrl: 'local://jobs/$jobId/inputs/garment',
      resultImageUrl: resultFileName != null
          ? 'local://jobs/$jobId/image'
          : null,
      error: error,
      isSaved: isSaved,
      savedAt: savedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      completedAt: completedAt,
    );
  }

  HistoryItemModel toHistoryItemModel() {
    return HistoryItemModel(
      jobId: jobId,
      status: status,
      personImageUrl: 'local://jobs/$jobId/inputs/person',
      garmentImageUrl: 'local://jobs/$jobId/inputs/garment',
      resultImageUrl: 'local://jobs/$jobId/image',
      isSaved: isSaved,
      savedAt: savedAt,
      createdAt: createdAt,
      completedAt: completedAt,
    );
  }

  LocalJobRecord copyWith({
    JobStatus? status,
    String? resultFileName,
    JobErrorDetailModel? error,
    bool clearError = false,
    bool? isSaved,
    DateTime? savedAt,
    DateTime? updatedAt,
    DateTime? completedAt,
  }) {
    return LocalJobRecord(
      jobId: jobId,
      idempotencyKey: idempotencyKey,
      status: status ?? this.status,
      personFileName: personFileName,
      garmentFileName: garmentFileName,
      resultFileName: resultFileName ?? this.resultFileName,
      error: clearError ? null : (error ?? this.error),
      isSaved: isSaved ?? this.isSaved,
      savedAt: savedAt ?? this.savedAt,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'job_id': jobId,
      'idempotency_key': idempotencyKey,
      'status': status.rawValue,
      'person_file_name': personFileName,
      'garment_file_name': garmentFileName,
      'result_file_name': resultFileName,
      'error': error?.toJson(),
      'is_saved': isSaved,
      'saved_at': savedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
    };
  }

  factory LocalJobRecord.fromJson(Map<String, dynamic> json) {
    final rawError = json['error'];
    JobErrorDetailModel? parsedError;
    if (rawError is Map<String, dynamic>) {
      parsedError = JobErrorDetailModel.fromJson(rawError);
    } else if (rawError is Map) {
      parsedError = JobErrorDetailModel.fromJson(
        rawError.map((k, v) => MapEntry(k.toString(), v)),
      );
    }

    DateTime? parseNullable(dynamic raw) {
      final str = raw?.toString();
      if (str == null || str.isEmpty) return null;
      return DateTime.tryParse(str);
    }

    return LocalJobRecord(
      jobId: json['job_id']?.toString() ?? '',
      idempotencyKey: json['idempotency_key']?.toString(),
      status: JobStatus.fromRaw(json['status']?.toString()),
      personFileName: json['person_file_name']?.toString() ?? 'person.jpg',
      garmentFileName: json['garment_file_name']?.toString() ?? 'garment.png',
      resultFileName: json['result_file_name']?.toString(),
      error: parsedError,
      isSaved: json['is_saved'] == true,
      savedAt: parseNullable(json['saved_at']),
      createdAt: DateTime.parse(json['created_at'].toString()),
      updatedAt: DateTime.parse(json['updated_at'].toString()),
      completedAt: parseNullable(json['completed_at']),
    );
  }
}

/// On-device persistent store for Try-On jobs, input images, result images,
/// and saved history when running in Standalone mode.
///
/// Layout inside `<appDocumentsDir>/virtual_outfit_local/`:
/// - `jobs_index.json` (atomically updated metadata index)
/// - `jobs/<job_id>/person.<ext>`
/// - `jobs/<job_id>/garment.<ext>`
/// - `jobs/<job_id>/result.<ext>`
class LocalJobStore {
  LocalJobStore({
    Future<Directory> Function()? rootDirectoryProvider,
    DateTime Function()? clock,
  }) : _rootDirectoryProvider =
           rootDirectoryProvider ?? _defaultRootDirectoryProvider,
       _clock = clock ?? DateTime.now;

  final Future<Directory> Function() _rootDirectoryProvider;
  final DateTime Function() _clock;

  Directory? _resolvedRoot;
  Map<String, LocalJobRecord>? _records;
  Future<void> _lock = Future<void>.value();

  static Future<Directory> _defaultRootDirectoryProvider() async {
    final docsDir = await getApplicationDocumentsDirectory();
    return Directory('${docsDir.path}${Platform.pathSeparator}virtual_outfit_local');
  }

  /// Runs [action] inside a serialized async critical section to prevent
  /// concurrent index writes from racing.
  Future<T> _synchronized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        final result = await action();
        completer.complete(result);
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<Directory> _ensureRootDir() async {
    if (_resolvedRoot != null) {
      return _resolvedRoot!;
    }
    final dir = await _rootDirectoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _resolvedRoot = dir;
    return dir;
  }

  File _indexFile(Directory root) =>
      File('${root.path}${Platform.pathSeparator}jobs_index.json');

  Directory _jobDir(Directory root, String jobId) => Directory(
    '${root.path}${Platform.pathSeparator}jobs${Platform.pathSeparator}$jobId',
  );

  /// Loads `jobs_index.json` lazily once per process lifetime.
  /// Any job left in `queued` or `processing` from a previous killed session
  /// is transitioned to `failed` (`STALE_JOB_TIMEOUT`) so the UI never hangs.
  Future<Map<String, LocalJobRecord>> _ensureLoaded() async {
    if (_records != null) {
      return _records!;
    }
    final root = await _ensureRootDir();
    final file = _indexFile(root);
    final loaded = <String, LocalJobRecord>{};
    var needsPersist = false;

    if (await file.exists()) {
      try {
        final rawText = await file.readAsString();
        if (rawText.trim().isNotEmpty) {
          final decoded = jsonDecode(rawText);
          if (decoded is List) {
            for (final item in decoded) {
              if (item is Map) {
                final map = item.map((k, v) => MapEntry(k.toString(), v));
                final record = LocalJobRecord.fromJson(map);
                if (record.jobId.isEmpty) continue;
                if (record.status.isActive) {
                  // Recover orphaned in-flight jobs from a previous app session.
                  loaded[record.jobId] = record.copyWith(
                    status: JobStatus.failed,
                    updatedAt: _clock().toUtc(),
                    completedAt: _clock().toUtc(),
                    error: const JobErrorDetailModel(
                      errorCode: 'STALE_JOB_TIMEOUT',
                      message:
                          'Quá trình xử lý bị gián đoạn khi ứng dụng đóng. Vui lòng thử lại.',
                    ),
                  );
                  needsPersist = true;
                } else {
                  loaded[record.jobId] = record;
                }
              }
            }
          }
        }
      } catch (_) {
        // Corrupt index file: start fresh rather than crashing the app.
      }
    }

    _records = loaded;
    if (needsPersist) {
      await _persistIndexLocked(root, loaded);
    }
    return loaded;
  }

  Future<void> _persistIndexLocked(
    Directory root,
    Map<String, LocalJobRecord> records,
  ) async {
    final file = _indexFile(root);
    final tmpFile = File('${file.path}.tmp');
    final encoded = jsonEncode(
      records.values.map((r) => r.toJson()).toList(growable: false),
    );
    await tmpFile.writeAsString(encoded, flush: true);
    if (await file.exists()) {
      try {
        await tmpFile.rename(file.path);
      } on FileSystemException {
        // Windows rename-over-existing fallback.
        await file.delete();
        await tmpFile.rename(file.path);
      }
    } else {
      await tmpFile.rename(file.path);
    }
  }

  Future<LocalJobRecord?> findByIdempotencyKey(String idempotencyKey) {
    return _synchronized(() async {
      final records = await _ensureLoaded();
      for (final record in records.values) {
        if (record.idempotencyKey == idempotencyKey) {
          return record;
        }
      }
      return null;
    });
  }

  Future<LocalJobRecord> createJob({
    required String jobId,
    required String idempotencyKey,
    required Uint8List personBytes,
    required String personExt,
    required Uint8List garmentBytes,
    required String garmentExt,
  }) {
    return _synchronized(() async {
      final root = await _ensureRootDir();
      final records = await _ensureLoaded();

      final normalizedPersonExt = _normalizeExt(personExt, fallback: '.jpg');
      final normalizedGarmentExt = _normalizeExt(garmentExt, fallback: '.png');
      final personFileName = 'person$normalizedPersonExt';
      final garmentFileName = 'garment$normalizedGarmentExt';

      final dir = _jobDir(root, jobId);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      await File(
        '${dir.path}${Platform.pathSeparator}$personFileName',
      ).writeAsBytes(personBytes, flush: true);
      await File(
        '${dir.path}${Platform.pathSeparator}$garmentFileName',
      ).writeAsBytes(garmentBytes, flush: true);

      final now = _clock().toUtc();
      final record = LocalJobRecord(
        jobId: jobId,
        idempotencyKey: idempotencyKey,
        status: JobStatus.queued,
        personFileName: personFileName,
        garmentFileName: garmentFileName,
        createdAt: now,
        updatedAt: now,
      );
      records[jobId] = record;
      await _persistIndexLocked(root, records);
      return record;
    });
  }

  Future<LocalJobRecord> getJob(String jobId) {
    return _synchronized(() async {
      final records = await _ensureLoaded();
      final record = records[jobId];
      if (record == null) {
        throw const ApiException(
          errorCode: ApiErrorCode.jobNotFound,
          rawCode: 'JOB_NOT_FOUND',
          message: 'Không tìm thấy yêu cầu thử trang phục này trên thiết bị.',
          statusCode: 404,
        );
      }
      return record;
    });
  }

  Future<LocalJobRecord> markProcessing(String jobId) {
    return _synchronized(() async {
      final root = await _ensureRootDir();
      final records = await _ensureLoaded();
      final existing = records[jobId];
      if (existing == null) {
        throw const ApiException(
          errorCode: ApiErrorCode.jobNotFound,
          rawCode: 'JOB_NOT_FOUND',
          message: 'Không tìm thấy yêu cầu thử trang phục này.',
          statusCode: 404,
        );
      }
      final updated = existing.copyWith(
        status: JobStatus.processing,
        updatedAt: _clock().toUtc(),
      );
      records[jobId] = updated;
      await _persistIndexLocked(root, records);
      return updated;
    });
  }

  Future<LocalJobRecord> markSucceeded(
    String jobId, {
    required Uint8List resultBytes,
    required String resultExt,
  }) {
    return _synchronized(() async {
      final root = await _ensureRootDir();
      final records = await _ensureLoaded();
      final existing = records[jobId];
      if (existing == null) {
        throw const ApiException(
          errorCode: ApiErrorCode.jobNotFound,
          rawCode: 'JOB_NOT_FOUND',
          message: 'Không tìm thấy yêu cầu thử trang phục này.',
          statusCode: 404,
        );
      }

      final normalizedExt = _normalizeExt(resultExt, fallback: '.jpg');
      final resultFileName = 'result$normalizedExt';
      final dir = _jobDir(root, jobId);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      await File(
        '${dir.path}${Platform.pathSeparator}$resultFileName',
      ).writeAsBytes(resultBytes, flush: true);

      final now = _clock().toUtc();
      final updated = existing.copyWith(
        status: JobStatus.succeeded,
        resultFileName: resultFileName,
        clearError: true,
        updatedAt: now,
        completedAt: now,
      );
      records[jobId] = updated;
      await _persistIndexLocked(root, records);
      return updated;
    });
  }

  Future<LocalJobRecord> markFailed(
    String jobId, {
    required JobErrorDetailModel error,
  }) {
    return _synchronized(() async {
      final root = await _ensureRootDir();
      final records = await _ensureLoaded();
      final existing = records[jobId];
      if (existing == null) {
        throw const ApiException(
          errorCode: ApiErrorCode.jobNotFound,
          rawCode: 'JOB_NOT_FOUND',
          message: 'Không tìm thấy yêu cầu thử trang phục này.',
          statusCode: 404,
        );
      }

      final now = _clock().toUtc();
      final updated = existing.copyWith(
        status: JobStatus.failed,
        error: error,
        updatedAt: now,
        completedAt: now,
      );
      records[jobId] = updated;
      await _persistIndexLocked(root, records);
      return updated;
    });
  }

  Future<LocalJobRecord> saveJob(String jobId) {
    return _synchronized(() async {
      final root = await _ensureRootDir();
      final records = await _ensureLoaded();
      final existing = records[jobId];
      if (existing == null) {
        throw const ApiException(
          errorCode: ApiErrorCode.jobNotFound,
          rawCode: 'JOB_NOT_FOUND',
          message: 'Không tìm thấy yêu cầu thử trang phục này.',
          statusCode: 404,
        );
      }
      if (existing.status != JobStatus.succeeded ||
          existing.resultFileName == null) {
        throw const ApiException(
          errorCode: ApiErrorCode.resultNotReady,
          rawCode: 'RESULT_NOT_READY',
          message: 'Ảnh kết quả hiện chưa sẵn sàng để lưu.',
          statusCode: 409,
        );
      }
      if (existing.isSaved) {
        return existing;
      }

      final now = _clock().toUtc();
      final updated = existing.copyWith(
        isSaved: true,
        savedAt: now,
        updatedAt: now,
      );
      records[jobId] = updated;
      await _persistIndexLocked(root, records);
      return updated;
    });
  }

  Future<HistoryListModel> listSavedJobs({
    int limit = 20,
    int offset = 0,
  }) {
    return _synchronized(() async {
      final records = await _ensureLoaded();
      final saved =
          records.values
              .where(
                (r) =>
                    r.isSaved &&
                    r.status == JobStatus.succeeded &&
                    r.resultFileName != null,
              )
              .toList()
            ..sort((a, b) {
              final timeA = a.savedAt ?? a.completedAt ?? a.createdAt;
              final timeB = b.savedAt ?? b.completedAt ?? b.createdAt;
              return timeB.compareTo(timeA);
            });

      final safeOffset = offset < 0 ? 0 : offset;
      final safeLimit = limit <= 0 ? 20 : limit;
      final total = saved.length;
      final sliced = safeOffset >= total
          ? const <LocalJobRecord>[]
          : saved.skip(safeOffset).take(safeLimit).toList(growable: false);

      return HistoryListModel(
        items: sliced.map((r) => r.toHistoryItemModel()).toList(growable: false),
        total: total,
        limit: safeLimit,
        offset: safeOffset,
      );
    });
  }

  Future<HistoryItemModel> getSavedJobDetail(String jobId) {
    return _synchronized(() async {
      final records = await _ensureLoaded();
      final record = records[jobId];
      if (record == null || !record.isSaved) {
        throw const ApiException(
          errorCode: ApiErrorCode.jobNotFound,
          rawCode: 'JOB_NOT_FOUND',
          message: 'Mục lịch sử không tồn tại hoặc đã bị xóa.',
          statusCode: 404,
        );
      }
      return record.toHistoryItemModel();
    });
  }

  Future<void> deleteJob(String jobId) {
    return _synchronized(() async {
      final root = await _ensureRootDir();
      final records = await _ensureLoaded();
      final removed = records.remove(jobId);
      if (removed == null) {
        throw const ApiException(
          errorCode: ApiErrorCode.jobNotFound,
          rawCode: 'JOB_NOT_FOUND',
          message: 'Mục lịch sử không tồn tại hoặc đã bị xóa.',
          statusCode: 404,
        );
      }
      await _persistIndexLocked(root, records);

      final dir = _jobDir(root, jobId);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    });
  }

  Future<Uint8List> readImageBytes(
    String jobId, {
    required String kind,
  }) {
    return _synchronized(() async {
      final root = await _ensureRootDir();
      final records = await _ensureLoaded();
      final record = records[jobId];
      if (record == null) {
        throw const ApiException(
          errorCode: ApiErrorCode.jobNotFound,
          rawCode: 'JOB_NOT_FOUND',
          message: 'Không tìm thấy yêu cầu thử trang phục này.',
          statusCode: 404,
        );
      }

      String? fileName;
      if (kind == 'person') {
        fileName = record.personFileName;
      } else if (kind == 'garment') {
        fileName = record.garmentFileName;
      } else if (kind == 'result') {
        if (record.status != JobStatus.succeeded ||
            record.resultFileName == null) {
          throw const ApiException(
            errorCode: ApiErrorCode.resultNotReady,
            rawCode: 'RESULT_NOT_READY',
            message: 'Ảnh kết quả hiện chưa sẵn sàng.',
            statusCode: 409,
          );
        }
        fileName = record.resultFileName;
      } else {
        throw ApiException(
          errorCode: ApiErrorCode.invalidRequest,
          rawCode: 'INVALID_REQUEST',
          message: 'Invalid image kind: $kind',
          statusCode: 400,
        );
      }

      final file = File(
        '${_jobDir(root, jobId).path}${Platform.pathSeparator}$fileName',
      );
      if (!await file.exists()) {
        throw const ApiException(
          errorCode: ApiErrorCode.imageNotFound,
          rawCode: 'IMAGE_NOT_FOUND',
          message: 'Không tìm thấy tệp hình ảnh trên bộ nhớ thiết bị.',
          statusCode: 404,
        );
      }
      return file.readAsBytes();
    });
  }

  static String _normalizeExt(String ext, {required String fallback}) {
    final trimmed = ext.trim().toLowerCase();
    if (trimmed.isEmpty) return fallback;
    return trimmed.startsWith('.') ? trimmed : '.$trimmed';
  }
}

/// Global Riverpod provider for [LocalJobStore].
final localJobStoreProvider = Provider<LocalJobStore>((ref) {
  return LocalJobStore();
});
