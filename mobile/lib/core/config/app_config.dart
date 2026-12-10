import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Execution mode for the mobile application.
///
/// - [backend]: Connects to the FastAPI + Celery + PostgreSQL Backend over HTTP.
/// - [standalone]: Runs completely on-device without a Backend, calling
///   Hugging Face Space (`yisol/IDM-VTON`) directly and persisting images/history locally.
enum AppMode {
  backend('backend'),
  standalone('standalone');

  const AppMode(this.rawValue);

  final String rawValue;

  static AppMode fromRaw(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == standalone.rawValue) {
      return AppMode.standalone;
    }
    return AppMode.backend;
  }
}

/// Application-wide configuration for Backend API connectivity, Standalone mode,
/// and timeouts.
///
/// Supports compile-time injection via:
/// - `--dart-define=APP_MODE=standalone` (or `backend`, default: `backend`)
/// - `--dart-define=API_BASE_URL=http://<ip>:8000`
/// - `--dart-define=HF_SPACE_URL=https://yisol-idm-vton.hf.space`
/// - `--dart-define=HF_TOKEN=...` (optional read-only token for ZeroGPU quota)
@immutable
class AppConfig {
  const AppConfig({
    required this.baseUrl,
    this.mode = AppMode.backend,
    this.apiV1Prefix = '/api/v1',
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(seconds: 30),
    this.sendTimeout = const Duration(seconds: 30),
    this.pollingInterval = const Duration(seconds: 2),
    this.maxPollingDuration = const Duration(minutes: 5),
    this.hfSpaceUrl = defaultHfSpaceUrl,
    this.hfToken = '',
    this.hfGarmentDescription = 'Upper body garment',
    this.hfAutoMask = true,
    this.hfAutoCrop = false,
    this.hfDenoiseSteps = 30,
    this.hfSeed = 42,
    this.hfTimeout = const Duration(seconds: 180),
  });

  /// Default base URL for Android Emulator (maps to host loopback 127.0.0.1).
  static const String androidEmulatorDefaultBaseUrl = 'http://10.0.2.2:8000';

  /// Default base URL for iOS Simulator, Desktop, and Host test environments.
  static const String hostDefaultBaseUrl = 'http://localhost:8000';

  /// Default Hugging Face Space URL for Standalone mode (`yisol/IDM-VTON`).
  static const String defaultHfSpaceUrl = 'https://yisol-idm-vton.hf.space';

  /// Compile-time environment overrides via `--dart-define=...`.
  static const String _envAppMode = String.fromEnvironment('APP_MODE');
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envHfSpaceUrl = String.fromEnvironment('HF_SPACE_URL');
  static const String _envHfToken = String.fromEnvironment('HF_TOKEN');
  static const String _envHfDenoiseSteps = String.fromEnvironment(
    'HF_DENOISE_STEPS',
  );
  static const String _envHfSeed = String.fromEnvironment('HF_SEED');

  /// Execution mode (`backend` or `standalone`).
  final AppMode mode;

  /// True when running in on-device standalone mode without a Backend server.
  bool get isStandalone => mode == AppMode.standalone;

  /// Normalized base URL without trailing slash (e.g., `http://10.0.2.2:8000`).
  final String baseUrl;

  /// Versioned API prefix (default: `/api/v1`).
  final String apiV1Prefix;

  /// Connection timeout for HTTP requests.
  final Duration connectTimeout;

  /// Response receive timeout for HTTP requests.
  final Duration receiveTimeout;

  /// Request payload send timeout (e.g., multipart image upload).
  final Duration sendTimeout;

  /// Default polling interval for active try-on jobs.
  final Duration pollingInterval;

  /// Maximum duration to keep polling an active job before surfacing a client-side timeout.
  final Duration maxPollingDuration;

  /// Hugging Face Space URL used in Standalone mode.
  final String hfSpaceUrl;

  /// Optional Hugging Face token used in Standalone mode for ZeroGPU quota priority.
  final String hfToken;

  /// Garment description sent to IDM-VTON.
  final String hfGarmentDescription;

  /// Whether IDM-VTON auto-masking is enabled.
  final bool hfAutoMask;

  /// Whether IDM-VTON auto-cropping is enabled.
  final bool hfAutoCrop;

  /// Number of denoising steps for IDM-VTON.
  final int hfDenoiseSteps;

  /// Random seed for IDM-VTON.
  final int hfSeed;

  /// End-to-end timeout for a single Hugging Face Space prediction.
  final Duration hfTimeout;

  /// Builds [AppConfig] using `--dart-define` values when provided,
  /// or selects the platform-appropriate local development default.
  factory AppConfig.fromEnvironment({
    String? overrideMode,
    String? overrideBaseUrl,
    String? overrideHfSpaceUrl,
    String? overrideHfToken,
    TargetPlatform? platformOverride,
    bool? isWebOverride,
  }) {
    final mode = AppMode.fromRaw(overrideMode ?? _envAppMode);
    final rawHfUrl = (overrideHfSpaceUrl ?? _envHfSpaceUrl).trim();
    final effectiveHfUrl = rawHfUrl.isNotEmpty
        ? normalizeBaseUrl(rawHfUrl)
        : defaultHfSpaceUrl;
    final effectiveHfToken = (overrideHfToken ?? _envHfToken).trim();
    final parsedSteps = int.tryParse(_envHfDenoiseSteps.trim());
    final effectiveSteps = (parsedSteps != null && parsedSteps >= 1)
        ? parsedSteps
        : 30;
    final effectiveSeed = int.tryParse(_envHfSeed.trim()) ?? 42;

    final rawDefinedUrl = (overrideBaseUrl ?? _envBaseUrl).trim();
    String resolvedBaseUrl;
    if (rawDefinedUrl.isNotEmpty) {
      resolvedBaseUrl = normalizeBaseUrl(rawDefinedUrl);
    } else if (isWebOverride ?? kIsWeb) {
      resolvedBaseUrl = hostDefaultBaseUrl;
    } else {
      final targetPlatform = platformOverride ?? defaultTargetPlatform;
      resolvedBaseUrl = targetPlatform == TargetPlatform.android
          ? androidEmulatorDefaultBaseUrl
          : hostDefaultBaseUrl;
    }

    return AppConfig(
      baseUrl: resolvedBaseUrl,
      mode: mode,
      hfSpaceUrl: effectiveHfUrl,
      hfToken: effectiveHfToken,
      hfDenoiseSteps: effectiveSteps,
      hfSeed: effectiveSeed,
    );
  }

  /// Strips trailing slashes so path concatenation is always deterministic.
  static String normalizeBaseUrl(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Full base URL for versioned API endpoints (e.g., `http://10.0.2.2:8000/api/v1`).
  String get apiV1BaseUrl {
    final normalizedPrefix = apiV1Prefix.startsWith('/')
        ? apiV1Prefix
        : '/$apiV1Prefix';
    return '${normalizeBaseUrl(baseUrl)}$normalizedPrefix';
  }

  /// Resolves a relative API path (such as `/api/v1/try-ons/{id}/image` or `/health`)
  /// into a complete absolute URL against [baseUrl].
  /// If [pathOrUrl] is already an absolute `http://` or `https://` URL, returns it as-is.
  String resolveUrl(String pathOrUrl) {
    final trimmed = pathOrUrl.trim();
    if (trimmed.isEmpty) {
      return normalizeBaseUrl(baseUrl);
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final normalizedBase = normalizeBaseUrl(baseUrl);
    final normalizedPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$normalizedBase$normalizedPath';
  }

  AppConfig copyWith({
    String? baseUrl,
    AppMode? mode,
    String? apiV1Prefix,
    Duration? connectTimeout,
    Duration? receiveTimeout,
    Duration? sendTimeout,
    Duration? pollingInterval,
    Duration? maxPollingDuration,
    String? hfSpaceUrl,
    String? hfToken,
    String? hfGarmentDescription,
    bool? hfAutoMask,
    bool? hfAutoCrop,
    int? hfDenoiseSteps,
    int? hfSeed,
    Duration? hfTimeout,
  }) {
    return AppConfig(
      baseUrl: baseUrl != null ? normalizeBaseUrl(baseUrl) : this.baseUrl,
      mode: mode ?? this.mode,
      apiV1Prefix: apiV1Prefix ?? this.apiV1Prefix,
      connectTimeout: connectTimeout ?? this.connectTimeout,
      receiveTimeout: receiveTimeout ?? this.receiveTimeout,
      sendTimeout: sendTimeout ?? this.sendTimeout,
      pollingInterval: pollingInterval ?? this.pollingInterval,
      maxPollingDuration: maxPollingDuration ?? this.maxPollingDuration,
      hfSpaceUrl: hfSpaceUrl != null
          ? normalizeBaseUrl(hfSpaceUrl)
          : this.hfSpaceUrl,
      hfToken: hfToken ?? this.hfToken,
      hfGarmentDescription: hfGarmentDescription ?? this.hfGarmentDescription,
      hfAutoMask: hfAutoMask ?? this.hfAutoMask,
      hfAutoCrop: hfAutoCrop ?? this.hfAutoCrop,
      hfDenoiseSteps: hfDenoiseSteps ?? this.hfDenoiseSteps,
      hfSeed: hfSeed ?? this.hfSeed,
      hfTimeout: hfTimeout ?? this.hfTimeout,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppConfig &&
        other.baseUrl == baseUrl &&
        other.mode == mode &&
        other.apiV1Prefix == apiV1Prefix &&
        other.connectTimeout == connectTimeout &&
        other.receiveTimeout == receiveTimeout &&
        other.sendTimeout == sendTimeout &&
        other.pollingInterval == pollingInterval &&
        other.maxPollingDuration == maxPollingDuration &&
        other.hfSpaceUrl == hfSpaceUrl &&
        other.hfToken == hfToken &&
        other.hfGarmentDescription == hfGarmentDescription &&
        other.hfAutoMask == hfAutoMask &&
        other.hfAutoCrop == hfAutoCrop &&
        other.hfDenoiseSteps == hfDenoiseSteps &&
        other.hfSeed == hfSeed &&
        other.hfTimeout == hfTimeout;
  }

  @override
  int get hashCode => Object.hash(
    baseUrl,
    mode,
    apiV1Prefix,
    connectTimeout,
    receiveTimeout,
    sendTimeout,
    pollingInterval,
    maxPollingDuration,
    hfSpaceUrl,
    hfToken,
    hfGarmentDescription,
    hfAutoMask,
    hfAutoCrop,
    hfDenoiseSteps,
    hfSeed,
    hfTimeout,
  );
}

/// Global Riverpod provider for [AppConfig].
/// Can be overridden in tests or custom environments via `ProviderScope(overrides: [...])`.
final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

