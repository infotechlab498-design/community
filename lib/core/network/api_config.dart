import 'package:flutter/foundation.dart';

/// Central NeighborHub API host configuration.
///
/// Resolution order:
/// 1. `--dart-define=API_BASE_URL=...` (any build / platform)
/// 2. Production host for release builds
/// 3. Production host for debug/profile **unless** `--dart-define=USE_LOCAL_API=true`
/// 4. When [useLocalApi] is true: `http://127.0.0.1:5162`
///    (physical Android needs `adb reverse tcp:5162 tcp:5162`)
///
/// Debug defaults to the live host so Admin Login works on real phones without
/// a local API. For Oleander/Lilly + Notification Center, run against local:
/// ```bash
/// adb reverse tcp:5162 tcp:5162
/// flutter run --dart-define=USE_LOCAL_API=true
/// ```
abstract final class ApiConfig {
  /// Deployed Somee host used by Play Store / release / website / default debug.
  static const String productionBaseUrl = 'https://usama498.bsite.net';

  /// Local API via host loopback. Use with `adb reverse tcp:5162 tcp:5162`
  /// on physical devices (and optionally emulators).
  static const String androidEmulatorBaseUrl = 'http://127.0.0.1:5162';

  /// Local API for desktop, iOS simulator, and web debug sessions.
  static const String localDevBaseUrl = 'http://127.0.0.1:5162';

  /// Compile-time override from `--dart-define=API_BASE_URL=...`.
  static const String definedBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Opt into localhost / emulator loopback for local API development.
  static const bool useLocalApi = bool.fromEnvironment(
    'USE_LOCAL_API',
    defaultValue: false,
  );

  /// Resolved base URL for the current build (no trailing slash).
  static String get baseUrl => resolveBaseUrl(
        definedBaseUrl: definedBaseUrl,
        isRelease: kReleaseMode,
        isAndroid: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
        useLocalApi: useLocalApi,
      );

  /// Pure resolver used by [baseUrl] and unit tests.
  static String resolveBaseUrl({
    required String definedBaseUrl,
    required bool isRelease,
    required bool isAndroid,
    bool useLocalApi = false,
  }) {
    final override = definedBaseUrl.trim();
    if (override.isNotEmpty) {
      return normalizeBaseUrl(override);
    }
    if (isRelease || !useLocalApi) {
      return productionBaseUrl;
    }
    if (isAndroid) {
      return androidEmulatorBaseUrl;
    }
    return localDevBaseUrl;
  }

  static String normalizeBaseUrl(String url) {
    var value = url.trim();
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }
}
