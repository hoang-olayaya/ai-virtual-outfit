import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../config/app_config.dart';
import 'api_error.dart';

/// Metadata describing temporary 3:4 aspect-ratio padding applied before calling IDM-VTON
/// so the returned 768x1024 output can be cropped back to the original photo's proportions.
class _AspectPadMeta {
  const _AspectPadMeta({
    required this.origW,
    required this.origH,
    required this.canvasW,
    required this.canvasH,
    required this.padLeft,
    required this.padTop,
  });

  final int origW;
  final int origH;
  final int canvasW;
  final int canvasH;
  final int padLeft;
  final int padTop;

  bool get isPadded => canvasW != origW || canvasH != origH;
}

class _PreparedPersonResult {
  const _PreparedPersonResult({
    required this.bytes,
    required this.meta,
  });

  final Uint8List bytes;
  final _AspectPadMeta meta;
}

class _RestoreOutputRequest {
  const _RestoreOutputRequest({
    required this.rawOutputBytes,
    required this.meta,
  });

  final Uint8List rawOutputBytes;
  final _AspectPadMeta meta;
}

const double _kTargetAspectRatio = 3.0 / 4.0;
const int _kMaxWorkingDimension = 1280;

/// Top-level Isolate entry point: normalizes EXIF, downscales very large camera photos
/// for fast mobile uploads, and pads the person image to 3:4 using edge replication.
_PreparedPersonResult _preparePersonIsolate(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    return _PreparedPersonResult(
      bytes: rawBytes,
      meta: const _AspectPadMeta(
        origW: 768,
        origH: 1024,
        canvasW: 768,
        canvasH: 1024,
        padLeft: 0,
        padTop: 0,
      ),
    );
  }

  var working = img.bakeOrientation(decoded);
  if (working.width > _kMaxWorkingDimension ||
      working.height > _kMaxWorkingDimension) {
    if (working.width >= working.height) {
      working = img.copyResize(
        working,
        width: _kMaxWorkingDimension,
        interpolation: img.Interpolation.linear,
      );
    } else {
      working = img.copyResize(
        working,
        height: _kMaxWorkingDimension,
        interpolation: img.Interpolation.linear,
      );
    }
  }

  final origW = working.width;
  final origH = working.height;
  final currentRatio = origW / origH;

  if ((currentRatio - _kTargetAspectRatio).abs() < 0.005) {
    final encoded = Uint8List.fromList(img.encodeJpg(working, quality: 92));
    return _PreparedPersonResult(
      bytes: encoded,
      meta: _AspectPadMeta(
        origW: origW,
        origH: origH,
        canvasW: origW,
        canvasH: origH,
        padLeft: 0,
        padTop: 0,
      ),
    );
  }

  int canvasW;
  int canvasH;
  int padLeft;
  int padTop;

  if (currentRatio > _kTargetAspectRatio) {
    canvasW = origW;
    canvasH = (origW / _kTargetAspectRatio).round().clamp(origH, 4096);
    padLeft = 0;
    padTop = canvasH - origH;
  } else {
    canvasW = (origH * _kTargetAspectRatio).round().clamp(origW, 4096);
    canvasH = origH;
    padLeft = (canvasW - origW) ~/ 2;
    padTop = 0;
  }

  final padded = _padWithEdgeReplication(
    source: working,
    canvasW: canvasW,
    canvasH: canvasH,
    padLeft: padLeft,
    padTop: padTop,
  );

  final encoded = Uint8List.fromList(img.encodeJpg(padded, quality: 92));
  return _PreparedPersonResult(
    bytes: encoded,
    meta: _AspectPadMeta(
      origW: origW,
      origH: origH,
      canvasW: canvasW,
      canvasH: canvasH,
      padLeft: padLeft,
      padTop: padTop,
    ),
  );
}

/// Top-level Isolate entry point: normalizes EXIF, downscales, composites onto white,
/// and pads garment image to a centered 3:4 canvas.
Uint8List _prepareGarmentIsolate(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    return rawBytes;
  }

  var working = img.bakeOrientation(decoded);
  if (working.width > _kMaxWorkingDimension ||
      working.height > _kMaxWorkingDimension) {
    if (working.width >= working.height) {
      working = img.copyResize(
        working,
        width: _kMaxWorkingDimension,
        interpolation: img.Interpolation.linear,
      );
    } else {
      working = img.copyResize(
        working,
        height: _kMaxWorkingDimension,
        interpolation: img.Interpolation.linear,
      );
    }
  }

  final origW = working.width;
  final origH = working.height;
  final currentRatio = origW / origH;

  if ((currentRatio - _kTargetAspectRatio).abs() < 0.005) {
    return Uint8List.fromList(img.encodeJpg(working, quality: 92));
  }

  int canvasW;
  int canvasH;
  if (currentRatio > _kTargetAspectRatio) {
    canvasW = origW;
    canvasH = (origW / _kTargetAspectRatio).round().clamp(origH, 4096);
  } else {
    canvasW = (origH * _kTargetAspectRatio).round().clamp(origW, 4096);
    canvasH = origH;
  }

  final padLeft = (canvasW - origW) ~/ 2;
  final padTop = (canvasH - origH) ~/ 2;

  final padded = _padWithEdgeReplication(
    source: working,
    canvasW: canvasW,
    canvasH: canvasH,
    padLeft: padLeft,
    padTop: padTop,
  );
  return Uint8List.fromList(img.encodeJpg(padded, quality: 92));
}

/// Top-level Isolate entry point: crops temporary 3:4 padding from IDM-VTON's output
/// so the final result matches the user's original photo proportions.
Uint8List _restoreOutputIsolate(_RestoreOutputRequest req) {
  if (!req.meta.isPadded) {
    return req.rawOutputBytes;
  }

  final decoded = img.decodeImage(req.rawOutputBytes);
  if (decoded == null) {
    return req.rawOutputBytes;
  }

  final scaleX = decoded.width / req.meta.canvasW;
  final scaleY = decoded.height / req.meta.canvasH;
  final cropX = (req.meta.padLeft * scaleX).round().clamp(0, decoded.width - 1);
  final cropY = (req.meta.padTop * scaleY).round().clamp(0, decoded.height - 1);
  final cropW = (req.meta.origW * scaleX).round().clamp(1, decoded.width - cropX);
  final cropH = (req.meta.origH * scaleY).round().clamp(1, decoded.height - cropY);

  final cropped = img.copyCrop(
    decoded,
    x: cropX,
    y: cropY,
    width: cropW,
    height: cropH,
  );
  return Uint8List.fromList(img.encodeJpg(cropped, quality: 93));
}

img.Image _padWithEdgeReplication({
  required img.Image source,
  required int canvasW,
  required int canvasH,
  required int padLeft,
  required int padTop,
}) {
  final canvas = img.Image(width: canvasW, height: canvasH, numChannels: 3);
  img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
  img.compositeImage(canvas, source, dstX: padLeft, dstY: padTop);

  final origW = source.width;
  final origH = source.height;
  final padRight = canvasW - (padLeft + origW);
  final padBottom = canvasH - (padTop + origH);

  // Fill top band
  if (padTop > 0) {
    for (int y = 0; y < padTop; y++) {
      for (int x = 0; x < origW; x++) {
        final px = canvas.getPixel(padLeft + x, padTop);
        canvas.setPixelRgb(padLeft + x, y, px.r, px.g, px.b);
      }
    }
  }

  // Fill bottom band
  if (padBottom > 0) {
    final bottomRowY = padTop + origH - 1;
    for (int y = padTop + origH; y < canvasH; y++) {
      for (int x = 0; x < origW; x++) {
        final px = canvas.getPixel(padLeft + x, bottomRowY);
        canvas.setPixelRgb(padLeft + x, y, px.r, px.g, px.b);
      }
    }
  }

  // Fill left band
  if (padLeft > 0) {
    for (int y = 0; y < canvasH; y++) {
      final px = canvas.getPixel(padLeft, y);
      for (int x = 0; x < padLeft; x++) {
        canvas.setPixelRgb(x, y, px.r, px.g, px.b);
      }
    }
  }

  // Fill right band
  if (padRight > 0) {
    final rightColX = padLeft + origW - 1;
    for (int y = 0; y < canvasH; y++) {
      final px = canvas.getPixel(rightColX, y);
      for (int x = padLeft + origW; x < canvasW; x++) {
        canvas.setPixelRgb(x, y, px.r, px.g, px.b);
      }
    }
  }

  return canvas;
}

/// Direct HTTP + SSE client for Hugging Face Gradio Spaces (`yisol/IDM-VTON`).
///
/// Used in Standalone mode so the Flutter app can run completely on-device
/// without requiring a hosted FastAPI Backend.
class HuggingFaceGradioClient {
  HuggingFaceGradioClient({
    required this.config,
    Dio? dio,
    this.preserveAspectRatio = true,
  }) : _dio = dio ?? _createDefaultDio(config);

  final AppConfig config;
  final Dio _dio;
  final bool preserveAspectRatio;

  String? _cachedApiPrefix;

  static Dio _createDefaultDio(AppConfig config) {
    return Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: config.hfTimeout,
      ),
    );
  }

  Map<String, dynamic> _authHeaders({String? accept}) {
    final headers = <String, dynamic>{};
    if (config.hfToken.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${config.hfToken.trim()}';
    }
    if (accept != null) {
      headers['Accept'] = accept;
    }
    return headers;
  }

  String get _spaceBaseUrl => AppConfig.normalizeBaseUrl(config.hfSpaceUrl);

  /// Queries `<spaceUrl>/config` once to discover Gradio's `api_prefix`
  /// (`""` on Gradio 4.x like `yisol/IDM-VTON`, `"/gradio_api"` on Gradio 5.x).
  Future<String> _resolveApiPrefix() async {
    if (_cachedApiPrefix != null) {
      return _cachedApiPrefix!;
    }
    try {
      final response = await _dio.get<dynamic>(
        '$_spaceBaseUrl/config',
        options: Options(
          headers: _authHeaders(),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      if (response.data is Map) {
        final rawPrefix = (response.data as Map)['api_prefix']?.toString() ?? '';
        final cleaned = rawPrefix.trim();
        if (cleaned.isEmpty || cleaned == '/') {
          _cachedApiPrefix = '';
        } else {
          final withLeading = cleaned.startsWith('/') ? cleaned : '/$cleaned';
          _cachedApiPrefix = withLeading.endsWith('/')
              ? withLeading.substring(0, withLeading.length - 1)
              : withLeading;
        }
        return _cachedApiPrefix!;
      }
    } catch (_) {
      // Fallback to Gradio 4 default empty prefix.
    }
    _cachedApiPrefix = '';
    return _cachedApiPrefix!;
  }

  /// Runs the full IDM-VTON virtual try-on pipeline directly against the Space:
  /// 1. Prepare 3:4 aspect-ratio images on a background Isolate.
  /// 2. Upload both images to `<spaceUrl><prefix>/upload`.
  /// 3. Trigger `<spaceUrl><prefix>/call/tryon` and listen to SSE `event: complete`.
  /// 4. Download the generated image and restore original aspect ratio.
  Future<Uint8List> generateTryOn({
    required Uint8List personBytes,
    required Uint8List garmentBytes,
  }) async {
    try {
      Uint8List uploadPersonBytes = personBytes;
      Uint8List uploadGarmentBytes = garmentBytes;
      _AspectPadMeta? padMeta;

      if (preserveAspectRatio) {
        final preparedPerson = await compute(_preparePersonIsolate, personBytes);
        uploadPersonBytes = preparedPerson.bytes;
        padMeta = preparedPerson.meta;
        uploadGarmentBytes = await compute(_prepareGarmentIsolate, garmentBytes);
      }

      final prefix = await _resolveApiPrefix();

      // Step 1: Upload person & garment images to Gradio temporary file store.
      final uploadedPaths = await _uploadFiles(
        prefix: prefix,
        personBytes: uploadPersonBytes,
        garmentBytes: uploadGarmentBytes,
      );

      // Step 2: Submit prediction request to `/call/tryon`.
      final eventId = await _submitTryOnCall(
        prefix: prefix,
        personRemotePath: uploadedPaths.$1,
        garmentRemotePath: uploadedPaths.$2,
      );

      // Step 3: Stream SSE events until `complete` or `error`.
      final resultUrl = await _awaitSseResultUrl(
        prefix: prefix,
        eventId: eventId,
      );

      // Step 4: Download generated image bytes.
      final rawOutputBytes = await _downloadResultImage(resultUrl);

      if (padMeta != null && padMeta.isPadded) {
        return await compute(
          _restoreOutputIsolate,
          _RestoreOutputRequest(rawOutputBytes: rawOutputBytes, meta: padMeta),
        );
      }
      return rawOutputBytes;
    } on ApiException {
      rethrow;
    } on DioException catch (exc) {
      throw _mapDioException(exc);
    } catch (exc) {
      throw ApiException(
        errorCode: ApiErrorCode.aiProviderError,
        rawCode: 'AI_PROVIDER_ERROR',
        message: 'Lỗi gọi Hugging Face AI: $exc',
      );
    }
  }

  Future<(String, String)> _uploadFiles({
    required String prefix,
    required Uint8List personBytes,
    required Uint8List garmentBytes,
  }) async {
    final formData = FormData.fromMap(<String, dynamic>{
      'files': <MultipartFile>[
        MultipartFile.fromBytes(personBytes, filename: 'person.jpg'),
        MultipartFile.fromBytes(garmentBytes, filename: 'garment.jpg'),
      ],
    });

    final response = await _dio.post<dynamic>(
      '$_spaceBaseUrl$prefix/upload',
      data: formData,
      options: Options(headers: _authHeaders()),
    );

    final data = response.data;
    if (data is List && data.length >= 2) {
      final personPath = data[0]?.toString() ?? '';
      final garmentPath = data[1]?.toString() ?? '';
      if (personPath.isNotEmpty && garmentPath.isNotEmpty) {
        return (personPath, garmentPath);
      }
    }

    throw const ApiException(
      errorCode: ApiErrorCode.aiProviderError,
      rawCode: 'AI_PROVIDER_ERROR',
      message: 'Hugging Face không trả về đường dẫn tệp sau khi tải ảnh lên.',
    );
  }

  Future<String> _submitTryOnCall({
    required String prefix,
    required String personRemotePath,
    required String garmentRemotePath,
  }) async {
    final payload = <String, dynamic>{
      'data': <dynamic>[
        <String, dynamic>{
          'background': <String, dynamic>{
            'path': personRemotePath,
            'meta': const <String, dynamic>{'_type': 'gradio.FileData'},
          },
          'layers': const <dynamic>[],
          'composite': null,
        },
        <String, dynamic>{
          'path': garmentRemotePath,
          'meta': const <String, dynamic>{'_type': 'gradio.FileData'},
        },
        config.hfGarmentDescription,
        config.hfAutoMask,
        config.hfAutoCrop,
        config.hfDenoiseSteps,
        config.hfSeed,
      ],
    };

    final response = await _dio.post<dynamic>(
      '$_spaceBaseUrl$prefix/call/tryon',
      data: payload,
      options: Options(
        headers: _authHeaders(accept: 'application/json'),
        contentType: Headers.jsonContentType,
      ),
    );

    final data = response.data;
    final eventId = data is Map ? data['event_id']?.toString() : null;
    if (eventId == null || eventId.trim().isEmpty) {
      throw const ApiException(
        errorCode: ApiErrorCode.aiProviderError,
        rawCode: 'AI_PROVIDER_ERROR',
        message: 'Hugging Face không trả về mã tác vụ (event_id).',
      );
    }
    return eventId.trim();
  }

  Future<String> _awaitSseResultUrl({
    required String prefix,
    required String eventId,
  }) async {
    final response = await _dio.get<ResponseBody>(
      '$_spaceBaseUrl$prefix/call/tryon/$eventId',
      options: Options(
        headers: _authHeaders(accept: 'text/event-stream'),
        responseType: ResponseType.stream,
        receiveTimeout: config.hfTimeout,
      ),
    );

    final body = response.data;
    if (body == null) {
      throw const ApiException(
        errorCode: ApiErrorCode.aiProviderError,
        rawCode: 'AI_PROVIDER_ERROR',
        message: 'Không nhận được luồng phản hồi từ Hugging Face Space.',
      );
    }

    String currentEvent = '';
    final dataBuffer = StringBuffer();

    Future<String?> processEventBlock() async {
      final eventName = currentEvent.trim().toLowerCase();
      final payloadText = dataBuffer.toString().trim();
      currentEvent = '';
      dataBuffer.clear();

      if (eventName.isEmpty && payloadText.isEmpty) {
        return null;
      }

      if (eventName == 'complete') {
        return _extractImageUrlFromCompletePayload(payloadText, prefix: prefix);
      }

      if (eventName == 'error') {
        final detail = payloadText.isNotEmpty
            ? payloadText
            : 'Hugging Face Space trả về lỗi xử lý.';
        final lowered = detail.toLowerCase();
        if (lowered.contains('quota') || lowered.contains('zerogpu')) {
          throw const ApiException(
            errorCode: ApiErrorCode.aiProviderError,
            rawCode: 'HF_QUOTA_EXCEEDED',
            message:
                'Hết hạn mức GPU miễn phí hôm nay trên Hugging Face. Vui lòng thử lại sau hoặc dùng HF_TOKEN khác.',
          );
        }
        throw ApiException(
          errorCode: ApiErrorCode.aiProviderError,
          rawCode: 'AI_PROVIDER_ERROR',
          message: 'Hugging Face AI gặp lỗi: $detail',
        );
      }

      return null;
    }

    final lines = body.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in lines.timeout(config.hfTimeout)) {
      if (line.isEmpty) {
        final resolved = await processEventBlock();
        if (resolved != null) {
          return resolved;
        }
        continue;
      }

      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        if (dataBuffer.isNotEmpty) {
          dataBuffer.writeln();
        }
        dataBuffer.write(line.substring(5).trim());
      }
    }

    // Flush trailing event if stream closed without trailing blank line.
    final trailing = await processEventBlock();
    if (trailing != null) {
      return trailing;
    }

    throw const ApiException(
      errorCode: ApiErrorCode.aiProviderError,
      rawCode: 'AI_PROVIDER_ERROR',
      message: 'Luồng xử lý Hugging Face kết thúc trước khi trả về ảnh kết quả.',
    );
  }

  String _extractImageUrlFromCompletePayload(
    String payloadText, {
    required String prefix,
  }) {
    dynamic decoded;
    try {
      decoded = jsonDecode(payloadText);
    } catch (_) {
      throw const ApiException(
        errorCode: ApiErrorCode.aiProviderError,
        rawCode: 'AI_PROVIDER_ERROR',
        message: 'Không thể giải mã kết quả JSON từ Hugging Face Space.',
      );
    }

    dynamic firstItem = decoded;
    if (firstItem is List && firstItem.isNotEmpty) {
      firstItem = firstItem.first;
    }

    if (firstItem is Map) {
      final url = firstItem['url']?.toString().trim();
      if (url != null && url.isNotEmpty) {
        if (url.startsWith('http://') || url.startsWith('https://')) {
          return url;
        }
        final normalized = url.startsWith('/') ? url : '/$url';
        return '$_spaceBaseUrl$normalized';
      }
      final path = firstItem['path']?.toString().trim();
      if (path != null && path.isNotEmpty) {
        return '$_spaceBaseUrl$prefix/file=$path';
      }
    } else if (firstItem is String && firstItem.trim().isNotEmpty) {
      final str = firstItem.trim();
      if (str.startsWith('http://') || str.startsWith('https://')) {
        return str;
      }
      return '$_spaceBaseUrl$prefix/file=$str';
    }

    throw const ApiException(
      errorCode: ApiErrorCode.aiProviderError,
      rawCode: 'AI_PROVIDER_ERROR',
      message: 'Hugging Face không trả về đường dẫn ảnh kết quả hợp lệ.',
    );
  }

  Future<Uint8List> _downloadResultImage(String resultUrl) async {
    final sameOrigin = resultUrl.startsWith(_spaceBaseUrl);
    final response = await _dio.get<List<int>>(
      resultUrl,
      options: Options(
        headers: sameOrigin ? _authHeaders() : null,
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 60),
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const ApiException(
        errorCode: ApiErrorCode.aiProviderError,
        rawCode: 'AI_PROVIDER_ERROR',
        message: 'Ảnh kết quả tải về từ Hugging Face bị rỗng.',
      );
    }
    return Uint8List.fromList(bytes);
  }

  ApiException _mapDioException(DioException exc) {
    if (exc.type == DioExceptionType.connectionTimeout ||
        exc.type == DioExceptionType.receiveTimeout ||
        exc.type == DioExceptionType.sendTimeout) {
      return const ApiException(
        errorCode: ApiErrorCode.aiProviderTimeout,
        rawCode: 'AI_PROVIDER_TIMEOUT',
        message:
            'Hugging Face xử lý quá thời gian chờ (hàng đợi đang đông). Vui lòng thử lại.',
        isNetworkError: true,
      );
    }

    if (exc.type == DioExceptionType.connectionError) {
      return const ApiException(
        errorCode: ApiErrorCode.networkError,
        rawCode: 'NETWORK_ERROR',
        message:
            'Không thể kết nối tới Hugging Face. Vui lòng kiểm tra kết nối mạng.',
        isNetworkError: true,
      );
    }

    final statusCode = exc.response?.statusCode;
    if (statusCode == 429) {
      return const ApiException(
        errorCode: ApiErrorCode.aiProviderError,
        rawCode: 'HF_QUOTA_EXCEEDED',
        message:
            'Hugging Face đang giới hạn lượt yêu cầu (429). Vui lòng thử lại sau ít phút.',
        statusCode: 429,
      );
    }

    if (statusCode == 503 || statusCode == 502 || statusCode == 504) {
      return ApiException(
        errorCode: ApiErrorCode.aiProviderError,
        rawCode: 'AI_PROVIDER_ERROR',
        message:
            'Hugging Face Space đang khởi động lại hoặc quá tải ($statusCode). Vui lòng thử lại sau.',
        statusCode: statusCode,
      );
    }

    return ApiException(
      errorCode: ApiErrorCode.aiProviderError,
      rawCode: 'AI_PROVIDER_ERROR',
      message:
          'Lỗi kết nối Hugging Face (${statusCode ?? exc.type.name}). Vui lòng thử lại.',
      statusCode: statusCode,
    );
  }
}

/// Riverpod provider for [HuggingFaceGradioClient].
final huggingFaceGradioClientProvider = Provider<HuggingFaceGradioClient>((
  ref,
) {
  final config = ref.watch(appConfigProvider);
  return HuggingFaceGradioClient(config: config);
});
