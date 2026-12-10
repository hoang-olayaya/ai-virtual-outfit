import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_error.dart';
import '../../../core/network/huggingface_gradio_client.dart';
import '../../../core/storage/local_job_store.dart';
import 'models/health_status_model.dart';
import 'models/job_model.dart';
import 'try_on_repository.dart';

/// Standalone on-device implementation of [TryOnRepository].
///
/// Instead of talking to a FastAPI Backend, this repository:
/// 1. Validates and persists input images into [LocalJobStore].
/// 2. Returns a `queued` [JobModel] immediately (preserving the exact async polling UX).
/// 3. Runs [HuggingFaceGradioClient] in the background and saves the resulting image
///    directly to on-device storage.
class LocalTryOnRepository extends TryOnRepository {
  LocalTryOnRepository({
    required super.dioClient,
    required this.store,
    required this.gradioClient,
    super.uuid,
  }) : _localUuid = uuid ?? const Uuid();

  static const int maxUploadBytes = 10 * 1024 * 1024; // 10 MB

  final LocalJobStore store;
  final HuggingFaceGradioClient gradioClient;
  final Uuid _localUuid;

  @override
  Future<HealthStatusModel> checkHealth({CancelToken? cancelToken}) async {
    return const HealthStatusModel(
      status: 'ok',
      app: 'standalone-local',
    );
  }

  @override
  Future<HealthStatusModel> checkReadiness({CancelToken? cancelToken}) async {
    return const HealthStatusModel(
      status: 'ready',
      app: 'standalone-local',
      checks: <String, String>{
        'storage': 'ok',
        'ai_provider': 'huggingface-direct',
      },
    );
  }

  @override
  Future<JobModel> createTryOnJobFromPaths({
    required String personImagePath,
    required String garmentImagePath,
    String? personFileName,
    String? garmentFileName,
    String? idempotencyKey,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) async {
    final personFile = File(personImagePath);
    final garmentFile = File(garmentImagePath);

    if (!await personFile.exists() || !await garmentFile.exists()) {
      throw const ApiException(
        errorCode: ApiErrorCode.missingInputImage,
        rawCode: 'MISSING_INPUT_IMAGE',
        message: 'Không tìm thấy tệp ảnh đã chọn trên thiết bị.',
        statusCode: 400,
      );
    }

    final personBytes = await personFile.readAsBytes();
    final garmentBytes = await garmentFile.readAsBytes();

    return createTryOnJobFromBytes(
      personBytes: personBytes,
      garmentBytes: garmentBytes,
      personFileName: personFileName ?? 'person.jpg',
      garmentFileName: garmentFileName ?? 'garment.png',
      idempotencyKey: idempotencyKey,
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
    );
  }

  @override
  Future<JobModel> createTryOnJobFromBytes({
    required Uint8List personBytes,
    required Uint8List garmentBytes,
    String personFileName = 'person.jpg',
    String garmentFileName = 'garment.png',
    String? idempotencyKey,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) async {
    final effectiveKey =
        (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
        ? idempotencyKey.trim()
        : _localUuid.v4();

    if (effectiveKey.length > 255) {
      throw const ApiException(
        errorCode: ApiErrorCode.invalidIdempotencyKey,
        rawCode: 'INVALID_IDEMPOTENCY_KEY',
        message: 'Idempotency-Key header must not exceed 255 characters.',
        statusCode: 400,
      );
    }

    final existing = await store.findByIdempotencyKey(effectiveKey);
    if (existing != null) {
      return existing.toJobModel();
    }

    final personExt = _validateAndDetectExt(personBytes, fieldName: 'person');
    final garmentExt = _validateAndDetectExt(
      garmentBytes,
      fieldName: 'garment',
    );

    final jobId = _localUuid.v4();
    final created = await store.createJob(
      jobId: jobId,
      idempotencyKey: effectiveKey,
      personBytes: personBytes,
      personExt: personExt,
      garmentBytes: garmentBytes,
      garmentExt: garmentExt,
    );

    onSendProgress?.call(
      personBytes.length + garmentBytes.length,
      personBytes.length + garmentBytes.length,
    );

    // Kick off asynchronous Hugging Face inference in the background while
    // returning the queued job immediately to the caller.
    unawaited(
      _executeInferenceInBackground(
        jobId: jobId,
        personBytes: personBytes,
        garmentBytes: garmentBytes,
      ),
    );

    return created.toJobModel();
  }

  Future<void> _executeInferenceInBackground({
    required String jobId,
    required Uint8List personBytes,
    required Uint8List garmentBytes,
  }) async {
    try {
      await store.markProcessing(jobId);

      final resultBytes = await gradioClient.generateTryOn(
        personBytes: personBytes,
        garmentBytes: garmentBytes,
      );

      final resultExt = _detectExtensionFromMagic(resultBytes) ?? '.jpg';
      await store.markSucceeded(
        jobId,
        resultBytes: resultBytes,
        resultExt: resultExt,
      );
    } on ApiException catch (exc) {
      final code = exc.rawCode.isNotEmpty
          ? exc.rawCode
          : exc.errorCode.rawValue;
      await _safeMarkFailed(
        jobId,
        JobErrorDetailModel(errorCode: code, message: exc.message),
      );
    } catch (exc) {
      await _safeMarkFailed(
        jobId,
        JobErrorDetailModel(
          errorCode: 'AI_PROVIDER_ERROR',
          message: 'Quá trình tạo ảnh AI gặp sự cố: $exc',
        ),
      );
    }
  }

  Future<void> _safeMarkFailed(String jobId, JobErrorDetailModel error) async {
    try {
      await store.markFailed(jobId, error: error);
    } catch (_) {
      // Job may have been deleted while running; ignore safely.
    }
  }

  @override
  Future<JobModel> getJobStatus(
    String jobId, {
    CancelToken? cancelToken,
  }) async {
    final record = await store.getJob(jobId.trim());
    return record.toJobModel();
  }

  @override
  Future<Uint8List> downloadResultImageBytes(
    String jobId, {
    CancelToken? cancelToken,
    ProgressCallback? onReceiveProgress,
  }) async {
    final bytes = await store.readImageBytes(jobId.trim(), kind: 'result');
    onReceiveProgress?.call(bytes.length, bytes.length);
    return bytes;
  }

  @override
  Future<Uint8List> downloadInputImageBytes(
    String jobId, {
    required String kind,
    CancelToken? cancelToken,
    ProgressCallback? onReceiveProgress,
  }) async {
    final normalizedKind = kind.trim().toLowerCase();
    if (normalizedKind != 'person' && normalizedKind != 'garment') {
      throw const ApiException(
        errorCode: ApiErrorCode.invalidRequest,
        rawCode: 'INVALID_REQUEST',
        message: 'Input image kind must be "person" or "garment".',
        statusCode: 400,
      );
    }
    final bytes = await store.readImageBytes(
      jobId.trim(),
      kind: normalizedKind,
    );
    onReceiveProgress?.call(bytes.length, bytes.length);
    return bytes;
  }

  static String _validateAndDetectExt(
    Uint8List bytes, {
    required String fieldName,
  }) {
    if (bytes.isEmpty) {
      throw ApiException(
        errorCode: ApiErrorCode.corruptedImage,
        rawCode: 'CORRUPTED_IMAGE',
        message: 'Tệp ảnh $fieldName bị rỗng hoặc lỗi.',
        statusCode: 400,
      );
    }
    if (bytes.length > maxUploadBytes) {
      throw const ApiException(
        errorCode: ApiErrorCode.fileTooLarge,
        rawCode: 'FILE_TOO_LARGE',
        message: 'Kích thước ảnh vượt quá giới hạn 10 MB.',
        statusCode: 413,
      );
    }
    final ext = _detectExtensionFromMagic(bytes);
    if (ext == null) {
      throw const ApiException(
        errorCode: ApiErrorCode.unsupportedMediaType,
        rawCode: 'UNSUPPORTED_MEDIA_TYPE',
        message: 'Định dạng ảnh không được hỗ trợ. Vui lòng chọn JPEG, PNG hoặc WEBP.',
        statusCode: 415,
      );
    }
    return ext;
  }

  static String? _detectExtensionFromMagic(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return '.jpg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return '.png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return '.webp';
    }
    return null;
  }
}
