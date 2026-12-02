import 'package:flutter/foundation.dart';

/// Central NeighborHub API host configuration.
///
/// Resolution order:
/// 1. `--dart-define=API_BASE_URL=...` (any build / platform)
/// 2. Production host for release builds
/// 3. Production host for debug/profile **unless** `--dart-define=USE_LOCAL_API=true`
/// 4. When [useLocalApi] is true: Android emulator loopback or localhost
///
/// Physical Android devices cannot reach `10.0.2.2` (emulator-only). Debug
/// therefore defaults to the live host so Admin Login works on real phones.
///
/// Local API examples:
/// ```bash
/// flutter run --dart-define=USE_LOCAL_API=true
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5162
/// ```
abstract final class ApiConfig {
  /// Deployed Somee host used by Play Store / release / website / default debug.
  static const String productionBaseUrl = 'https://usama498.bsite.net';

  /// Local API when running on an Android emulator against the host machine.
  static const String androidEmulatorBaseUrl = 'http://10.0.2.2:5162';

  /// Local API for desktop, iOS simulator, and web debug sessions.
  static const String localDevBaseUrl = 'http://localhost:5162';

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
