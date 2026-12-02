import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Dio URI normalization check', () {
    void normalize(RequestOptions options) {
      final base = options.baseUrl.trim();
      final hasApiInBase = base.endsWith('/api') || base.endsWith('/api/');
      if (hasApiInBase && options.path.startsWith('/api/')) {
        options.path = options.path.substring(4);
      } else if (!hasApiInBase && !options.path.startsWith('/api/') && !options.path.startsWith('http')) {
        options.path = '/api${options.path.startsWith('/') ? options.path : '/${options.path}'}';
      }
    }

    // Case 1: BaseUrl has /api, path has /api/...
    final ro1 = RequestOptions(baseUrl: 'http://16.178.31.55/api', path: '/api/kyc/submit');
    normalize(ro1);
    expect(ro1.uri.toString(), 'http://16.178.31.55/api/kyc/submit');

    // Case 2: BaseUrl has /api, path does NOT have /api/...
    final ro2 = RequestOptions(baseUrl: 'http://16.178.31.55/api', path: '/kyc/status');
    normalize(ro2);
    expect(ro2.uri.toString(), 'http://16.178.31.55/api/kyc/status');

    // Case 3: BaseUrl has /api/, path has /api/...
    final ro3 = RequestOptions(baseUrl: 'http://16.178.31.55/api/', path: '/api/video-kyc/my-session');
    normalize(ro3);
    expect(ro3.uri.toString(), 'http://16.178.31.55/api/video-kyc/my-session');

    // Case 4: BaseUrl does NOT have /api, path has /kyc/status
    final ro4 = RequestOptions(baseUrl: 'http://16.178.31.55', path: '/kyc/status');
    normalize(ro4);
    expect(ro4.uri.toString(), 'http://16.178.31.55/api/kyc/status');

    // Case 5: BaseUrl does NOT have /api, path has /api/kyc/status
    final ro5 = RequestOptions(baseUrl: 'http://16.178.31.55', path: '/api/kyc/status');
    normalize(ro5);
    expect(ro5.uri.toString(), 'http://16.178.31.55/api/kyc/status');

    // Case 6: Video KYC join
    final ro6 = RequestOptions(baseUrl: 'http://16.178.31.55/api', path: '/api/video-kyc/sessions/123/join');
    normalize(ro6);
    expect(ro6.uri.toString(), 'http://16.178.31.55/api/video-kyc/sessions/123/join');
  });
}
