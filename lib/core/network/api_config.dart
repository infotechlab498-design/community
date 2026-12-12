import 'package:flutter/foundation.dart';

/// Central NeighborHub API host configuration.
///
/// Set `--dart-define=NEIGHBORHUB_ENV=development|staging|production`
/// to select an environment explicitly. When unset, the existing rules apply:
/// 1. `--dart-define=API_BASE_URL=...` (any build / platform)
/// 2. Production host for release builds
/// 3. Debug **Flutter Web** → local API (browser requires CORS; production
///    Somee host currently omits CORS headers, which breaks Chrome/Edge)
/// 4. Debug native with `--dart-define=USE_LOCAL_API=true` → local loopback
/// 5. Debug native otherwise → production (phones work without CORS)
///
/// Local API examples:
/// ```bash
/// # Chrome / Edge website (auto-uses local API in debug)
/// flutter run -d chrome
///
/// # Physical Android against local API
/// adb reverse tcp:5162 tcp:5162
/// flutter run --dart-define=USE_LOCAL_API=true
/// ```
abstract final class ApiConfig {
  /// The selected environment is fixed when the app is built.
  static const String buildEnvironment = String.fromEnvironment(
    'NEIGHBORHUB_ENV',
  );

  static const String stagingBaseUrl = 'https://snhub.runasp.net';

  /// Deployed MonsterASP host used by release builds.
  static const String productionBaseUrl = 'https://nhub.runasp.net';

  /// Local API via host loopback. Use with `adb reverse tcp:5162 tcp:5162`
  /// on physical devices (and optionally emulators).
  static const String androidEmulatorBaseUrl = 'http://127.0.0.1:5162';

  /// Local API for desktop / native local sessions.
  static const String localDevBaseUrl = 'http://127.0.0.1:5162';

  /// Same local API, hostname form preferred by Flutter Web on Chrome.
  static const String webLocalDevBaseUrl = 'http://localhost:5162';

  /// Compile-time override from `--dart-define=API_BASE_URL=...`.
  static const String definedBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Opt into localhost / emulator loopback for local API development.
  static const bool useLocalApi = bool.fromEnvironment(
    'USE_LOCAL_API',
    defaultValue: false,
  );

  /// Resolved base URL for the current build (no trailing slash).
  static String get baseUrl {
    // Keep explicit environment selection separate from legacy overrides so
    // an isolated staging build never compiles in the production fallback.
    if (buildEnvironment == 'staging') return stagingBaseUrl;
    if (buildEnvironment == 'production') return productionBaseUrl;
    if (buildEnvironment == 'development') {
      return kIsWeb ? webLocalDevBaseUrl : localDevBaseUrl;
    }
    if (buildEnvironment.isNotEmpty) {
      throw StateError('Invalid NEIGHBORHUB_ENV: $buildEnvironment');
    }

    // Hard gate: debug Flutter Web must never call production Somee — that
    // host omits CORS headers, so Chrome blocks every fetch (admin-login,
    // water-schedule, societies, shuttle, push-token, …).
    if (kIsWeb && !kReleaseMode && definedBaseUrl.trim().isEmpty) {
      return webLocalDevBaseUrl;
    }
    return resolveBaseUrl(
      definedBaseUrl: definedBaseUrl,
      isRelease: kReleaseMode,
      isAndroid: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
      isWeb: kIsWeb,
      useLocalApi: useLocalApi,
    );
  }

  /// Pure resolver used by [baseUrl] and unit tests.
  static String resolveBaseUrl({
    required String definedBaseUrl,
    required bool isRelease,
    required bool isAndroid,
    bool isWeb = false,
    bool useLocalApi = false,
  }) {
    final override = definedBaseUrl.trim();
    if (override.isNotEmpty) {
      return normalizeBaseUrl(override);
    }
    if (isRelease) {
      return productionBaseUrl;
    }
    // Debug web must hit a CORS-enabled host. Prefer the local API which
    // includes Oleander/Lilly + AllowAnyOrigin; production Somee currently
    // strips/omits CORS and browsers report a generic connection failure.
    if (useLocalApi || isWeb) {
      if (isAndroid) {
        return androidEmulatorBaseUrl;
      }
      return isWeb ? webLocalDevBaseUrl : localDevBaseUrl;
    }
    return productionBaseUrl;
  }

  static String normalizeBaseUrl(String url) {
    var value = url.trim();
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }
}
