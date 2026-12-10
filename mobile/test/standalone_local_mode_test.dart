import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ai_virtual_outfit/core/config/app_config.dart';
import 'package:ai_virtual_outfit/core/network/api_error.dart';
import 'package:ai_virtual_outfit/core/network/dio_client.dart';
import 'package:ai_virtual_outfit/core/network/huggingface_gradio_client.dart';
import 'package:ai_virtual_outfit/core/storage/local_job_store.dart';
import 'package:ai_virtual_outfit/features/history/data/history_repository.dart';
import 'package:ai_virtual_outfit/features/history/data/local_history_repository.dart';
import 'package:ai_virtual_outfit/features/try_on/data/local_try_on_repository.dart';
import 'package:ai_virtual_outfit/features/try_on/data/models/job_model.dart';
import 'package:ai_virtual_outfit/features/try_on/data/try_on_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Uint8List _makeJpeg({int width = 120, int height = 160, int r = 80}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(r, 120, 200));
  return Uint8List.fromList(img.encodeJpg(image, quality: 90));
}

Uint8List _makePng({int width = 100, int height = 100, int g = 180}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(40, g, 90));
  return Uint8List.fromList(img.encodePng(image));
}

class _FakeGradioHttpAdapter implements HttpClientAdapter {
  _FakeGradioHttpAdapter({
    required this.resultImageBytes,
    this.sseErrorPayload,
  });

  final Uint8List resultImageBytes;
  final String? sseErrorPayload;
  final List<String> requestedPaths = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    requestedPaths.add('${options.method} $path');

    if (path == '/config') {
      return ResponseBody.fromString(
        jsonEncode(<String, dynamic>{'version': '4.24.0', 'api_prefix': ''}),
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    }

    if (path == '/upload') {
      return ResponseBody.fromString(
        jsonEncode(<String>[
          '/tmp/gradio/abc/person.jpg',
          '/tmp/gradio/abc/garment.jpg',
        ]),
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    }

    if (path == '/call/tryon' && options.method == 'POST') {
      return ResponseBody.fromString(
        jsonEncode(<String, dynamic>{'event_id': 'evt-12345'}),
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    }

    if (path == '/call/tryon/evt-12345' && options.method == 'GET') {
      if (sseErrorPayload != null) {
        final sse = 'event: error\ndata: $sseErrorPayload\n\n';
        return ResponseBody.fromString(
          sse,
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>['text/event-stream'],
          },
        );
      }

      final payload = jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'url': 'https://yisol-idm-vton.hf.space/file=/tmp/gradio/out.jpg',
          'path': '/tmp/gradio/out.jpg',
        },
      ]);
      final sse = 'event: heartbeat\ndata: null\n\nevent: complete\ndata: $payload\n\n';
      return ResponseBody.fromString(
        sse,
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>['text/event-stream'],
        },
      );
    }

    if (path.startsWith('/file=')) {
      return ResponseBody.fromBytes(
        resultImageBytes,
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>['image/jpeg'],
        },
      );
    }

    return ResponseBody.fromString('Not Found', 404);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('AppConfig standalone mode resolution', () {
    test('parses APP_MODE=standalone and HF Space overrides', () {
      final config = AppConfig.fromEnvironment(
        overrideMode: 'standalone',
        overrideHfSpaceUrl: 'https://custom-space.hf.space///',
        overrideHfToken: 'hf_demo_token',
      );
      expect(config.mode, AppMode.standalone);
      expect(config.isStandalone, isTrue);
      expect(config.hfSpaceUrl, 'https://custom-space.hf.space');
      expect(config.hfToken, 'hf_demo_token');
    });

    test('defaults to backend mode when APP_MODE is not specified', () {
      final config = AppConfig.fromEnvironment(overrideMode: '');
      expect(config.mode, AppMode.backend);
      expect(config.isStandalone, isFalse);
    });
  });

  group('LocalJobStore persistence and recovery', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('local_job_store_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('persists jobs and images across store restarts and deletes cleanly', () async {
      final personBytes = _makeJpeg(r: 200);
      final garmentBytes = _makePng(g: 150);
      final resultBytes = _makeJpeg(r: 30);

      final store1 = LocalJobStore(rootDirectoryProvider: () async => tempDir);
      await store1.createJob(
        jobId: 'job-001',
        idempotencyKey: 'idem-001',
        personBytes: personBytes,
        personExt: '.jpg',
        garmentBytes: garmentBytes,
        garmentExt: '.png',
      );
      await store1.markProcessing('job-001');
      await store1.markSucceeded(
        'job-001',
        resultBytes: resultBytes,
        resultExt: '.jpg',
      );
      final saved = await store1.saveJob('job-001');
      expect(saved.isSaved, isTrue);

      // Simulate cold app restart with a fresh LocalJobStore instance
      final store2 = LocalJobStore(rootDirectoryProvider: () async => tempDir);
      final list = await store2.listSavedJobs();
      expect(list.total, 1);
      expect(list.items.single.jobId, 'job-001');

      expect(
        await store2.readImageBytes('job-001', kind: 'person'),
        personBytes,
      );
      expect(
        await store2.readImageBytes('job-001', kind: 'garment'),
        garmentBytes,
      );
      expect(
        await store2.readImageBytes('job-001', kind: 'result'),
        resultBytes,
      );

      // Delete removes both index entry and on-disk image directory
      await store2.deleteJob('job-001');
      final afterDelete = await store2.listSavedJobs();
      expect(afterDelete.total, 0);
      expect(
        await Directory('${tempDir.path}${Platform.pathSeparator}jobs${Platform.pathSeparator}job-001').exists(),
        isFalse,
      );
    });

    test('recovers stale in-flight jobs to failed on restart', () async {
      final store1 = LocalJobStore(rootDirectoryProvider: () async => tempDir);
      await store1.createJob(
        jobId: 'job-stuck',
        idempotencyKey: 'idem-stuck',
        personBytes: _makeJpeg(),
        personExt: '.jpg',
        garmentBytes: _makePng(),
        garmentExt: '.png',
      );
      await store1.markProcessing('job-stuck');

      final store2 = LocalJobStore(rootDirectoryProvider: () async => tempDir);
      final recovered = await store2.getJob('job-stuck');
      expect(recovered.status, JobStatus.failed);
      expect(recovered.error?.errorCode, 'STALE_JOB_TIMEOUT');
    });
  });

  group('HuggingFaceGradioClient direct Gradio HTTP + SSE flow', () {
    test('uploads, calls /call/tryon, parses SSE complete, and restores aspect ratio', () async {
      final fakeOutput = _makeJpeg(width: 150, height: 200, r: 99);
      final adapter = _FakeGradioHttpAdapter(resultImageBytes: fakeOutput);
      final dio = Dio()..httpClientAdapter = adapter;

      final client = HuggingFaceGradioClient(
        config: const AppConfig(
          baseUrl: 'http://localhost:8000',
          mode: AppMode.standalone,
        ),
        dio: dio,
      );

      final output = await client.generateTryOn(
        personBytes: _makeJpeg(width: 160, height: 120), // wider than 3:4
        garmentBytes: _makePng(width: 100, height: 100),
      );

      expect(output, isNotEmpty);
      expect(adapter.requestedPaths, contains('GET /config'));
      expect(adapter.requestedPaths, contains('POST /upload'));
      expect(adapter.requestedPaths, contains('POST /call/tryon'));
      expect(adapter.requestedPaths, contains('GET /call/tryon/evt-12345'));

      final decoded = img.decodeImage(output);
      expect(decoded, isNotNull);
      // Restored ratio should be wider than tall (matching original 160x120 = 4:3)
      expect(decoded!.width, greaterThan(decoded.height));
    });

    test('maps SSE ZeroGPU quota error to HF_QUOTA_EXCEEDED ApiException', () async {
      final adapter = _FakeGradioHttpAdapter(
        resultImageBytes: Uint8List(0),
        sseErrorPayload: 'You have exceeded your ZeroGPU quota',
      );
      final dio = Dio()..httpClientAdapter = adapter;

      final client = HuggingFaceGradioClient(
        config: const AppConfig(
          baseUrl: 'http://localhost:8000',
          mode: AppMode.standalone,
        ),
        dio: dio,
        preserveAspectRatio: false,
      );

      await expectLater(
        () => client.generateTryOn(
          personBytes: _makeJpeg(),
          garmentBytes: _makePng(),
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.rawCode,
            'rawCode',
            'HF_QUOTA_EXCEEDED',
          ),
        ),
      );
    });
  });

  group('LocalTryOnRepository + LocalHistoryRepository full lifecycle', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('local_repo_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('runs end-to-end try-on, polling, save, history list/detail, and delete', () async {
      final fakeOutput = _makeJpeg(width: 120, height: 160, r: 10);
      final adapter = _FakeGradioHttpAdapter(resultImageBytes: fakeOutput);
      final dio = Dio()..httpClientAdapter = adapter;
      const config = AppConfig(
        baseUrl: 'http://localhost:8000',
        mode: AppMode.standalone,
      );
      final store = LocalJobStore(rootDirectoryProvider: () async => tempDir);
      final gradioClient = HuggingFaceGradioClient(
        config: config,
        dio: dio,
        preserveAspectRatio: false,
      );
      final dioClient = DioClient(config: config);

      final tryOnRepo = LocalTryOnRepository(
        dioClient: dioClient,
        store: store,
        gradioClient: gradioClient,
      );
      final historyRepo = LocalHistoryRepository(
        dioClient: dioClient,
        store: store,
      );

      final personBytes = _makeJpeg();
      final garmentBytes = _makePng();

      final job1 = await tryOnRepo.createTryOnJobFromBytes(
        personBytes: personBytes,
        garmentBytes: garmentBytes,
        idempotencyKey: 'same-key-001',
      );
      // Idempotency check returns same jobId
      final job1Dup = await tryOnRepo.createTryOnJobFromBytes(
        personBytes: personBytes,
        garmentBytes: garmentBytes,
        idempotencyKey: 'same-key-001',
      );
      expect(job1Dup.jobId, job1.jobId);

      // Poll until terminal
      JobModel latest = job1;
      for (var i = 0; i < 30 && latest.isActive; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        latest = await tryOnRepo.getJobStatus(job1.jobId);
      }
      expect(latest.status, JobStatus.succeeded);

      // Download all 3 images from local storage
      expect(await tryOnRepo.downloadResultImageBytes(job1.jobId), fakeOutput);
      expect(
        await tryOnRepo.downloadInputImageBytes(job1.jobId, kind: 'person'),
        personBytes,
      );
      expect(
        await tryOnRepo.downloadInputImageBytes(job1.jobId, kind: 'garment'),
        garmentBytes,
      );

      // Save idempotently & inspect history
      final saved1 = await historyRepo.saveJob(job1.jobId);
      final saved2 = await historyRepo.saveJob(job1.jobId);
      expect(saved1.isSaved, isTrue);
      expect(saved2.savedAt, saved1.savedAt);

      final historyList = await historyRepo.getHistoryList();
      expect(historyList.total, 1);
      final detail = await historyRepo.getHistoryDetail(job1.jobId);
      expect(detail.jobId, job1.jobId);

      // Delete and verify 404
      await historyRepo.deleteHistoryItem(job1.jobId);
      await expectLater(
        () => historyRepo.getHistoryDetail(job1.jobId),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'errorCode',
            ApiErrorCode.jobNotFound,
          ),
        ),
      );
    });

    test('Riverpod providers automatically switch to local implementations in standalone mode', () {
      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              baseUrl: 'http://localhost:8000',
              mode: AppMode.standalone,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(tryOnRepositoryProvider), isA<LocalTryOnRepository>());
      expect(
        container.read(historyRepositoryProvider),
        isA<LocalHistoryRepository>(),
      );
    });
  });
}
