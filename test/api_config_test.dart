import 'package:community/core/network/api_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiConfig.resolveBaseUrl', () {
    test('dart-define override wins in every mode', () {
      expect(
        ApiConfig.resolveBaseUrl(
          definedBaseUrl: 'https://staging.example.com/',
          isRelease: true,
          isAndroid: true,
        ),
        'https://staging.example.com',
      );
      expect(
        ApiConfig.resolveBaseUrl(
          definedBaseUrl: 'http://192.168.1.10:5162',
          isRelease: false,
          isAndroid: false,
          useLocalApi: true,
        ),
        'http://192.168.1.10:5162',
      );
    });

    test('release without override uses production HTTPS host', () {
      expect(
        ApiConfig.resolveBaseUrl(
          definedBaseUrl: '',
          isRelease: true,
          isAndroid: true,
        ),
        ApiConfig.productionBaseUrl,
      );
      expect(
        ApiConfig.resolveBaseUrl(
          definedBaseUrl: '   ',
          isRelease: true,
          isAndroid: false,
          isWeb: true,
        ),
        'https://usama498.bsite.net',
      );
    });

    test('release never falls back to localhost or emulator loopback', () {
      final url = ApiConfig.resolveBaseUrl(
        definedBaseUrl: '',
        isRelease: true,
        isAndroid: true,
        isWeb: true,
      );
      expect(url.contains('localhost'), isFalse);
      expect(url.contains('127.0.0.1'), isFalse);
      expect(url.contains('10.0.2.2'), isFalse);
      expect(url.startsWith('https://'), isTrue);
    });

    test('debug without USE_LOCAL_API uses production on native', () {
      expect(
        ApiConfig.resolveBaseUrl(
          definedBaseUrl: '',
          isRelease: false,
          isAndroid: true,
          useLocalApi: false,
        ),
        ApiConfig.productionBaseUrl,
      );
      expect(
        ApiConfig.resolveBaseUrl(
          definedBaseUrl: '',
          isRelease: false,
          isAndroid: false,
          isWeb: false,
          useLocalApi: false,
        ),
        ApiConfig.productionBaseUrl,
      );
    });

    test('debug web defaults to local API for CORS', () {
      expect(
        ApiConfig.resolveBaseUrl(
          definedBaseUrl: '',
          isRelease: false,
          isAndroid: false,
          isWeb: true,
          useLocalApi: false,
        ),
        ApiConfig.webLocalDevBaseUrl,
      );
    });

    test('debug Android with USE_LOCAL_API uses host loopback', () {
      expect(
        ApiConfig.resolveBaseUrl(
          definedBaseUrl: '',
          isRelease: false,
          isAndroid: true,
          useLocalApi: true,
        ),
        ApiConfig.androidEmulatorBaseUrl,
      );
    });

    test('debug non-Android with USE_LOCAL_API uses localhost', () {
      expect(
        ApiConfig.resolveBaseUrl(
          definedBaseUrl: '',
          isRelease: false,
          isAndroid: false,
          useLocalApi: true,
        ),
        ApiConfig.localDevBaseUrl,
      );
    });
  });
}
