import 'package:community/core/network/api_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const environment = String.fromEnvironment('NEIGHBORHUB_ENV');
  const override = String.fromEnvironment('API_BASE_URL');

  test('explicit build environments select only their own API host', () {
    switch (environment) {
      case 'development':
        expect(
          ApiConfig.baseUrl,
          kIsWeb ? 'http://localhost:5162' : 'http://127.0.0.1:5162',
        );
      case 'staging':
        expect(ApiConfig.baseUrl, 'https://snhub.runasp.net');
      case 'production':
        expect(ApiConfig.baseUrl, 'https://nhub.runasp.net');
      case '':
        if (override == 'https://example.test/') {
          expect(ApiConfig.baseUrl, 'https://example.test');
        } else if (override.isEmpty) {
          const local = bool.fromEnvironment('USE_LOCAL_API');
          expect(
            ApiConfig.baseUrl,
            kIsWeb
                ? 'http://localhost:5162'
                : local
                ? 'http://127.0.0.1:5162'
                : 'https://nhub.runasp.net',
          );
        }
      default:
        expect(() => ApiConfig.baseUrl, throwsStateError);
    }
  });
}
