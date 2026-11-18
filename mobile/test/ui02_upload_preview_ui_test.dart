import 'dart:convert';
import 'dart:typed_data';

import 'package:ai_virtual_outfit/app.dart';
import 'package:ai_virtual_outfit/core/config/app_config.dart';
import 'package:ai_virtual_outfit/core/network/dio_client.dart';
import 'package:ai_virtual_outfit/core/services/image_picker_service.dart';
import 'package:ai_virtual_outfit/features/try_on/application/try_on_draft_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

final Uint8List _kPng = Uint8List.fromList(<int>[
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

SelectedDraftImage _draftImage(String name, int seed) {
  final bytes = Uint8List.fromList([..._kPng, seed]);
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

class _HealthyAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final headers = {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    };
    if (options.path == '/health') {
      return ResponseBody.fromString(
        jsonEncode({'status': 'ok', 'app': 'AI Virtual Outfit Preview'}),
        200,
        headers: headers,
      );
    }
    if (options.path == '/api/v1/health/ready') {
      return ResponseBody.fromString(
        jsonEncode({'status': 'ready', 'checks': <String, dynamic>{}}),
        200,
        headers: headers,
      );
    }
    return ResponseBody.fromString('{}', 404);
  }

  @override
  void close({bool force = false}) {}
}

class _CountingPicker extends ImagePickerService {
  int callCount = 0;

  @override
  Future<XFile?> pickImage({
    ImageSource source = ImageSource.gallery,
    double? maxWidth = ImagePickerService.defaultMaxDimension,
    double? maxHeight = ImagePickerService.defaultMaxDimension,
    int? imageQuality = ImagePickerService.defaultImageQuality,
  }) async {
    callCount++;
    return null;
  }
}

void main() {
  const config = AppConfig(baseUrl: 'http://10.0.2.2:8000');

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Size size = const Size(800, 1200),
    Brightness brightness = Brightness.light,
    ImagePickerService? picker,
    bool withImages = false,
  }) async {
    await tester.binding.setSurfaceSize(size);
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      tester.platformDispatcher.clearAllTestValues();
    });

    final dio = Dio(BaseOptions(baseUrl: config.baseUrl))
      ..httpClientAdapter = _HealthyAdapter();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          dioProvider.overrideWithValue(dio),
          if (picker != null) imagePickerServiceProvider.overrideWithValue(picker),
        ],
        child: const VirtualOutfitApp(),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(VirtualOutfitApp)),
    );
    if (withImages) {
      final notifier = container.read(tryOnDraftControllerProvider.notifier);
      notifier.setDraftImage(TryOnImageSlot.person, _draftImage('person.png', 1));
      notifier.setDraftImage(
        TryOnImageSlot.garment,
        _draftImage('garment.png', 2),
      );
      await tester.pumpAndSettle();
    }
    return container;
  }

  group('UI-02 Upload & Preview visual upgrade', () {
    testWidgets('Upload and Preview show the step header', (tester) async {
      await pumpApp(tester, withImages: true);
      expect(find.byKey(const Key('app_step_header')), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_preview_button')));
      await tester.pumpAndSettle();
      expect(find.text('Kiểm Tra'), findsOneWidget);
      expect(find.byKey(const Key('app_step_header')), findsOneWidget);
    });

    testWidgets('sticky CTA is tappable on a 360x640 phone without scrolling', (
      tester,
    ) async {
      await pumpApp(tester, size: const Size(360, 640), withImages: true);
      await tester.tap(find.byKey(const Key('nav_preview_button')));
      await tester.pumpAndSettle();
      expect(find.text('Kiểm Tra'), findsOneWidget);
    });

    for (final brightness in Brightness.values) {
      for (final size in const [Size(360, 640), Size(800, 1200)]) {
        testWidgets(
          'no layout overflow on $size in $brightness mode',
          (tester) async {
            await pumpApp(
              tester,
              size: size,
              brightness: brightness,
              withImages: true,
            );
            expect(tester.takeException(), isNull);

            await tester.tap(find.byKey(const Key('nav_preview_button')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('slot cards are side by side on wide screens', (tester) async {
      await pumpApp(tester, size: const Size(800, 1200));
      final person = tester.getTopLeft(find.byKey(const Key('person_image_slot')));
      final garment = tester.getTopLeft(
        find.byKey(const Key('garment_image_slot')),
      );
      expect(garment.dy, person.dy);
      expect(garment.dx, greaterThan(person.dx));
    });

    testWidgets(
      'slot cards are side by side on 360x640 mobile screens (D04) and stacked on ultra-narrow (<320px) screens',
      (tester) async {
        await pumpApp(tester, size: const Size(360, 640));
        final personMobile = tester.getTopLeft(
          find.byKey(const Key('person_image_slot')),
        );
        final garmentMobile = tester.getTopLeft(
          find.byKey(const Key('garment_image_slot')),
          warnIfMissed: false,
        );
        expect(garmentMobile.dy, personMobile.dy);
        expect(garmentMobile.dx, greaterThan(personMobile.dx));

        await pumpApp(tester, size: const Size(300, 640));
        final personNarrow = tester.getTopLeft(
          find.byKey(const Key('person_image_slot')),
        );
        final garmentNarrow = tester.getTopLeft(
          find.byKey(const Key('garment_image_slot')),
          warnIfMissed: false,
        );
        expect(garmentNarrow.dy, greaterThan(personNarrow.dy));
      },
    );

    testWidgets('connectivity card is compact and reveals endpoint on tap', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.byKey(const Key('backend_status_ok_text')), findsOneWidget);
      expect(find.textContaining('Endpoint:'), findsNothing);

      await tester.tap(find.byKey(const Key('backend_status_ok_text')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Endpoint: http://10.0.2.2:8000'), findsOneWidget);
    });

    testWidgets('tapping the empty dropzone opens the picker once', (
      tester,
    ) async {
      final picker = _CountingPicker();
      await pumpApp(tester, picker: picker);
      await tester.tap(find.byKey(const Key('ui02_empty_dropzone')).first);
      await tester.pumpAndSettle();
      expect(picker.callCount, 1);
    });

    testWidgets('Preview lightbox opens, keeps file names unique, and closes', (
      tester,
    ) async {
      await pumpApp(tester, withImages: true);
      await tester.tap(find.byKey(const Key('nav_preview_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ui02_pair_badge')), findsOneWidget);

      await tester.tap(find.byKey(const Key('ui02_preview_zoom_person')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ui02_lightbox_viewer')), findsOneWidget);
      expect(find.textContaining('person.png'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ui02_lightbox_close_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ui02_lightbox_viewer')), findsNothing);
    });
  });
}
