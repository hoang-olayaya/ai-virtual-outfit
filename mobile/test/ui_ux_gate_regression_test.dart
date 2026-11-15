import 'dart:convert';
import 'dart:typed_data';

import 'package:ai_virtual_outfit/app.dart';
import 'package:ai_virtual_outfit/core/config/app_config.dart';
import 'package:ai_virtual_outfit/core/network/dio_client.dart';
import 'package:ai_virtual_outfit/core/router/app_router.dart';
import 'package:ai_virtual_outfit/core/services/image_picker_service.dart';
import 'package:ai_virtual_outfit/core/theme/app_colors.dart';
import 'package:ai_virtual_outfit/core/theme/app_theme.dart';
import 'package:ai_virtual_outfit/core/widgets/app_status_banner.dart';
import 'package:ai_virtual_outfit/core/widgets/app_step_header.dart';
import 'package:ai_virtual_outfit/core/widgets/app_sticky_bottom_bar.dart';
import 'package:ai_virtual_outfit/core/widgets/fashion_badge.dart';
import 'package:ai_virtual_outfit/features/try_on/application/try_on_draft_controller.dart';
import 'package:ai_virtual_outfit/features/try_on/application/try_on_result_controller.dart';
import 'package:ai_virtual_outfit/features/try_on/presentation/widgets/try_on_comparison_view.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

/// Minimal valid 1x1 transparent PNG bytes for deterministic widget tests.
final Uint8List _kSamplePngBytes = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, //
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, //
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, //
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, //
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, //
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, //
  0x42, 0x60, 0x82,
]);

SelectedDraftImage _makeDraftImage(String name, {int seed = 1}) {
  final bytes = Uint8List.fromList(<int>[..._kSamplePngBytes, seed]);
  return SelectedDraftImage(
    file: XFile.fromData(
      bytes,
      name: name,
      path: '/mock/$name',
      mimeType: 'image/png',
    ),
    bytes: bytes,
    fileName: name,
    sizeBytes: bytes.length,
  );
}

ResponseBody _jsonResponse(
  Map<String, dynamic> body, {
  int statusCode = 200,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

ResponseBody _bytesResponse(Uint8List bytes) {
  return ResponseBody.fromBytes(
    bytes,
    200,
    headers: {
      Headers.contentTypeHeader: ['image/png'],
      'cache-control': ['private, no-cache, no-store, must-revalidate'],
    },
  );
}

class _ProgrammableAdapter implements HttpClientAdapter {
  _ProgrammableAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _FakePickerService extends ImagePickerService {
  int _counter = 0;

  @override
  Future<XFile?> pickImage({
    ImageSource source = ImageSource.gallery,
    double? maxWidth = ImagePickerService.defaultMaxDimension,
    double? maxHeight = ImagePickerService.defaultMaxDimension,
    int? imageQuality = ImagePickerService.defaultImageQuality,
  }) async {
    _counter++;
    final name = 'picked_$_counter.png';
    return XFile.fromData(
      _kSamplePngBytes,
      name: name,
      path: '/mock/$name',
      mimeType: 'image/png',
    );
  }
}

Dio _buildMockStudioDio({
  required String baseUrl,
  required String jobId,
  String jobStatus = 'succeeded',
}) {
  final dio = Dio(BaseOptions(baseUrl: baseUrl));
  dio.httpClientAdapter = _ProgrammableAdapter((options) async {
    final path = options.path;
    final method = options.method;

    if (method == 'GET' && path == '/health') {
      return _jsonResponse({
        'status': 'ok',
        'app': 'AI Virtual Outfit Preview',
      });
    }
    if (method == 'GET' && path == '/api/v1/health/ready') {
      return _jsonResponse({
        'status': 'ready',
        'checks': {
          'database': 'connected',
          'redis': 'connected',
          'storage': 'writable',
        },
      });
    }
    if (method == 'GET' && path == '/api/v1/try-ons/$jobId') {
      return _jsonResponse({
        'job_id': jobId,
        'status': jobStatus,
        'result_image_url': jobStatus == 'succeeded'
            ? '/api/v1/try-ons/$jobId/image'
            : null,
        'person_image_url': '/api/v1/try-ons/$jobId/inputs/person',
        'garment_image_url': '/api/v1/try-ons/$jobId/inputs/garment',
        'error': null,
        'is_saved': true,
        'saved_at': '2026-11-15T10:00:00Z',
        'created_at': '2026-11-15T09:59:00Z',
        'updated_at': '2026-11-15T10:00:00Z',
        'completed_at':
            jobStatus == 'succeeded' ? '2026-11-15T09:59:30Z' : null,
      });
    }
    if (method == 'GET' &&
        (path == '/api/v1/try-ons/$jobId/image' ||
            path == '/api/v1/try-ons/$jobId/inputs/person' ||
            path == '/api/v1/try-ons/$jobId/inputs/garment')) {
      return _bytesResponse(_kSamplePngBytes);
    }
    if (method == 'GET' && path == '/api/v1/history') {
      return _jsonResponse({
        'items': [
          {
            'job_id': jobId,
            'status': 'succeeded',
            'person_image_url': '/api/v1/try-ons/$jobId/inputs/person',
            'garment_image_url': '/api/v1/try-ons/$jobId/inputs/garment',
            'result_image_url': '/api/v1/try-ons/$jobId/image',
            'is_saved': true,
            'saved_at': '2026-11-15T10:00:00Z',
            'created_at': '2026-11-15T09:59:00Z',
            'completed_at': '2026-11-15T09:59:30Z',
          },
        ],
        'total': 1,
        'limit': 20,
        'offset': 0,
      });
    }
    if (method == 'GET' && path == '/api/v1/history/$jobId') {
      return _jsonResponse({
        'job_id': jobId,
        'status': 'succeeded',
        'person_image_url': '/api/v1/try-ons/$jobId/inputs/person',
        'garment_image_url': '/api/v1/try-ons/$jobId/inputs/garment',
        'result_image_url': '/api/v1/try-ons/$jobId/image',
        'is_saved': true,
        'saved_at': '2026-11-15T10:00:00Z',
        'created_at': '2026-11-15T09:59:00Z',
        'completed_at': '2026-11-15T09:59:30Z',
      });
    }
    return _jsonResponse({}, statusCode: 404);
  });
  return dio;
}

void main() {
  const testConfig = AppConfig(
    baseUrl: 'http://10.0.2.2:8000',
    pollingInterval: Duration(seconds: 30),
  );

  group('PHASE UI-06 — UI/UX Upgrade Regression & Gate Suite', () {
    testWidgets(
      'UI06-01: Interactive Split-Screen Before/After Slider updates split fraction on drag/tap, clamps bounds [0.05..0.95], and PreviewScreen supports fullscreen Lightbox zoom',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(600, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var currentMode = ResultComparisonMode.beforeAfter;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SizedBox(
                width: 500,
                height: 600,
                child: StatefulBuilder(
                  builder: (context, setModalState) {
                    return TryOnComparisonView(
                      comparisonMode: currentMode,
                      onModeChanged: (nextMode) {
                        setModalState(() {
                          currentMode = nextMode;
                        });
                      },
                      personImageBytes: _kSamplePngBytes,
                      garmentImageBytes: _kSamplePngBytes,
                      resultImageBytes: _kSamplePngBytes,
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Default sub-mode is Side-by-Side ("Cạnh nhau")
        expect(find.byKey(const Key('ui04_split_slider_stage')), findsNothing);
        expect(
          find.byKey(const Key('result_before_person_image')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('result_after_image')), findsOneWidget);

        // 2. Switch to Split Slider ("Trượt so sánh")
        await tester.tap(
          find.byKey(const Key('ui04_before_after_split_slider_button')),
        );
        await tester.pumpAndSettle();

        final stageFinder = find.byKey(const Key('ui04_split_slider_stage'));
        final handleFinder = find.byKey(const Key('ui04_split_slider_handle'));
        expect(stageFinder, findsOneWidget);
        expect(handleFinder, findsOneWidget);
        // Both contract image keys MUST still be present in Split Slider mode
        expect(
          find.byKey(const Key('result_before_person_image')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('result_after_image')), findsOneWidget);

        final stageRect = tester.getRect(stageFinder);
        final initialHandleCenter = tester.getCenter(handleFinder);
        // Initially at 50% of stage width
        expect(
          initialHandleCenter.dx,
          closeTo(stageRect.left + stageRect.width * 0.5, 2.0),
        );

        // 3. Drag handle to the left by 120px -> handle center moves left
        await tester.drag(stageFinder, const Offset(-120, 0));
        await tester.pumpAndSettle();
        final draggedLeftCenter = tester.getCenter(handleFinder);
        expect(draggedLeftCenter.dx, lessThan(initialHandleCenter.dx - 50));

        // 4. Tap near the extreme right edge -> clamps safely at 0.95 of stage width
        await tester.tapAt(Offset(stageRect.right - 1, stageRect.center.dy));
        await tester.pumpAndSettle();
        final clampedRightCenter = tester.getCenter(handleFinder);
        expect(
          clampedRightCenter.dx,
          closeTo(stageRect.left + stageRect.width * 0.95, 3.0),
        );

        // 5. Tap near the extreme left edge -> clamps safely at 0.05 of stage width
        await tester.tapAt(Offset(stageRect.left + 1, stageRect.center.dy));
        await tester.pumpAndSettle();
        final clampedLeftCenter = tester.getCenter(handleFinder);
        expect(
          clampedLeftCenter.dx,
          closeTo(stageRect.left + stageRect.width * 0.05, 3.0),
        );

        // 6. Verify PreviewScreen fullscreen Lightbox dialog opens & closes cleanly
        const jobId = 'ui06-lightbox-job';
        final dio = _buildMockStudioDio(
          baseUrl: testConfig.baseUrl,
          jobId: jobId,
        );
        final router = createAppRouter(initialLocation: AppRoutes.preview);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appConfigProvider.overrideWithValue(testConfig),
              dioProvider.overrideWithValue(dio),
              imagePickerServiceProvider.overrideWithValue(_FakePickerService()),
              appRouterProvider.overrideWithValue(router),
            ],
            child: const VirtualOutfitApp(),
          ),
        );

        final element = tester.element(find.byType(VirtualOutfitApp));
        final container = ProviderScope.containerOf(element);
        container
            .read(tryOnDraftControllerProvider.notifier)
            .setDraftImage(
              TryOnImageSlot.person,
              _makeDraftImage('studio_person.png', seed: 1),
            );
        container
            .read(tryOnDraftControllerProvider.notifier)
            .setDraftImage(
              TryOnImageSlot.garment,
              _makeDraftImage('studio_garment.png', seed: 2),
            );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('ui02_pair_badge')), findsOneWidget);
        await tester.tap(find.byKey(const Key('ui02_preview_zoom_person')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('ui02_lightbox_viewer')), findsOneWidget);
        await tester.tap(find.byKey(const Key('ui02_lightbox_close_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ui02_lightbox_viewer')), findsNothing);
      },
    );

    testWidgets(
      'UI06-02: Responsive Viewport Matrix (Small 360x640 & Large 800x1200) across all 6 screens in Light & Dark themes with ZERO RenderFlex overflow',
      (WidgetTester tester) async {
        const jobId = 'ui06-responsive-job-001';
        final viewports = <Size>[
          const Size(360, 640), // Small mobile viewport
          const Size(800, 1200), // Large tablet / desktop studio viewport
        ];
        final brightnessModes = <Brightness>[
          Brightness.light,
          Brightness.dark,
        ];

        addTearDown(() {
          tester.binding.setSurfaceSize(null);
          tester.platformDispatcher.clearPlatformBrightnessTestValue();
        });

        for (final brightness in brightnessModes) {
          tester.platformDispatcher.platformBrightnessTestValue = brightness;

          for (final viewport in viewports) {
            await tester.binding.setSurfaceSize(viewport);

            // --- A. UploadScreen -> PreviewScreen -> HistoryScreen -> HistoryDetailScreen ---
            final dio = _buildMockStudioDio(
              baseUrl: testConfig.baseUrl,
              jobId: jobId,
              jobStatus: 'succeeded',
            );
            final router = createAppRouter(initialLocation: AppRoutes.upload);

            await tester.pumpWidget(
              ProviderScope(
                key: ValueKey('scope_${brightness.name}_${viewport.width}'),
                overrides: [
                  appConfigProvider.overrideWithValue(testConfig),
                  dioProvider.overrideWithValue(dio),
                  imagePickerServiceProvider.overrideWithValue(
                    _FakePickerService(),
                  ),
                  appRouterProvider.overrideWithValue(router),
                ],
                child: const VirtualOutfitApp(),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Verify UploadScreen responsive slot layout:
            // On 360x640 (< 680px), slots stack vertically (Column).
            // On 800x1200 (>= 680px), slots sit side-by-side (Row) at the same top Y offset.
            final personSlotTopLeft = tester.getTopLeft(
              find.byKey(const Key('person_image_slot')),
            );
            final garmentSlotTopLeft = tester.getTopLeft(
              find.byKey(const Key('garment_image_slot')),
            );
            if (viewport.width >= 680) {
              expect(
                (personSlotTopLeft.dy - garmentSlotTopLeft.dy).abs(),
                lessThan(1.0),
              );
              expect(garmentSlotTopLeft.dx, greaterThan(personSlotTopLeft.dx));
            } else {
              expect(garmentSlotTopLeft.dy, greaterThan(personSlotTopLeft.dy));
            }

            // Populate both draft images on UploadScreen
            final element = tester.element(find.byType(VirtualOutfitApp));
            final container = ProviderScope.containerOf(element);
            container
                .read(tryOnDraftControllerProvider.notifier)
                .setDraftImage(
                  TryOnImageSlot.person,
                  _makeDraftImage('resp_person.png', seed: 10),
                );
            container
                .read(tryOnDraftControllerProvider.notifier)
                .setDraftImage(
                  TryOnImageSlot.garment,
                  _makeDraftImage('resp_garment.png', seed: 20),
                );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // 2. Navigate to PreviewScreen (/preview)
            router.go(AppRoutes.preview);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.byKey(const Key('preview_person_panel')), findsOneWidget);
            expect(
              find.byKey(const Key('preview_garment_panel')),
              findsOneWidget,
            );

            // 3. Navigate to ResultScreen (/result/:jobId) & test all 3 modes + Split Slider
            router.go(AppRoutes.resultPath(jobId));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('comparison_before_after_view')),
              findsOneWidget,
            );

            // Switch to Split Slider on ResultScreen
            await tester.tap(
              find.byKey(const Key('ui04_before_after_split_slider_button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('ui04_split_slider_stage')),
              findsOneWidget,
            );

            // Switch to Result Only mode
            await tester.tap(
              find.byKey(const Key('compare_mode_result_only_button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('comparison_result_only_view')),
              findsOneWidget,
            );

            // Switch to All Three (3-panel) mode
            await tester.tap(
              find.byKey(const Key('compare_mode_all_three_button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('comparison_all_three_view')),
              findsOneWidget,
            );

            // 4. Navigate to HistoryScreen (/history)
            router.go(AppRoutes.history);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('history_item_card_$jobId')),
              findsOneWidget,
            );

            // 5. Navigate to HistoryDetailScreen (/history/:jobId) & test Split Slider reuse
            router.go(AppRoutes.historyDetailPath(jobId));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('history_detail_job_id_text')),
              findsOneWidget,
            );

            await tester.tap(
              find.byKey(const Key('ui04_before_after_split_slider_button')),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('ui04_split_slider_stage')),
              findsOneWidget,
            );

            // 6. Navigate to ProcessingScreen (/processing/:jobId) in active `processing` state
            const procJobId = 'ui06-processing-active-job';
            final procDio = _buildMockStudioDio(
              baseUrl: testConfig.baseUrl,
              jobId: procJobId,
              jobStatus: 'processing',
            );
            final procRouter = createAppRouter(
              initialLocation: AppRoutes.processingPath(procJobId),
            );

            await tester.pumpWidget(
              ProviderScope(
                key: ValueKey(
                  'proc_scope_${brightness.name}_${viewport.width}',
                ),
                overrides: [
                  appConfigProvider.overrideWithValue(testConfig),
                  dioProvider.overrideWithValue(procDio),
                  appRouterProvider.overrideWithValue(procRouter),
                ],
                child: const VirtualOutfitApp(),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 50));
            await tester.pump(const Duration(milliseconds: 350));
            expect(tester.takeException(), isNull);
            expect(find.byKey(const Key('ui03_progress_card')), findsOneWidget);
            expect(
              find.byKey(const Key('processing_steps_card')),
              findsOneWidget,
            );
          }
        }
      },
    );

    testWidgets(
      'UI06-03: Design System Theme Tokens & Core Reusable Widgets render accurately in Light and Dark mode',
      (WidgetTester tester) async {
        final lightTheme = AppTheme.light;
        final darkTheme = AppTheme.dark;

        expect(lightTheme.useMaterial3, isTrue);
        expect(lightTheme.colorScheme.brightness, Brightness.light);
        expect(lightTheme.scaffoldBackgroundColor, AppColors.canvasLight);
        expect(lightTheme.cardTheme.color, AppColors.surfaceLight);

        expect(darkTheme.useMaterial3, isTrue);
        expect(darkTheme.colorScheme.brightness, Brightness.dark);
        expect(darkTheme.scaffoldBackgroundColor, AppColors.canvasDark);
        expect(darkTheme.cardTheme.color, AppColors.surfaceDark);

        var dismissed = false;
        for (final theme in <ThemeData>[lightTheme, darkTheme]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: AppStepHeader(currentStep: 2),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: AppStatusBanner(
                        message: 'Kiểm tra hiển thị cảnh báo mạng và lỗi',
                        type: AppBannerType.warning,
                        textKey: const Key('ui06_banner_text'),
                        dismissButtonKey: const Key('ui06_banner_dismiss'),
                        onDismiss: () => dismissed = true,
                      ),
                    ),
                    const FashionBadge(
                      key: Key('ui06_fashion_badge'),
                      label: 'Sẵn sàng thử đồ Studio',
                      color: AppColors.success,
                      icon: Icons.check_circle_rounded,
                    ),
                    const Spacer(),
                    AppStickyBottomBar(
                      child: FilledButton(
                        onPressed: () {},
                        child: const Text('Hành động chính'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('app_step_header')), findsOneWidget);
          expect(find.byKey(const Key('ui06_banner_text')), findsOneWidget);
          expect(find.byKey(const Key('ui06_fashion_badge')), findsOneWidget);
        }

        await tester.tap(find.byKey(const Key('ui06_banner_dismiss')));
        await tester.pump();
        expect(dismissed, isTrue);
      },
    );
  });
}
