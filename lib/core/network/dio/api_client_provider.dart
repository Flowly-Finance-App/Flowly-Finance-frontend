import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/storage/secure_session_storage.dart';
import 'package:flowly_finance_app/providers/session_expired_provider.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String defaultBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://16.178.31.55/api',
);

List<String> getCandidateBaseUrls() {
  const envUrl = String.fromEnvironment('API_BASE_URL');
  if (envUrl.isNotEmpty) {
    return [
      envUrl,
      'http://16.178.31.55/api',
      'http://localhost:5000/api',
    ];
  }

  return [
    'http://16.178.31.55/api',
    'http://localhost:5000/api',
    if (kIsWeb)
      'http://localhost:5000/api'
    else if (Platform.isAndroid) ...[
      'http://10.0.2.2:5000/api',
      'http://127.0.0.1:5000/api',
    ],
  ];
}

/// Public sign-in / OTP routes: a 401 there means a wrong code or credential,
/// never an expired session.
const List<String> _publicAuthPrefixes = [
  '/auth/user/login',
  '/auth/worker/login',
  '/auth/user/register',
  '/auth/otp',
  '/auth/mpin',
  '/auth/password',
  '/auth/google',
];

final RegExp _credentialWords =
    RegExp(r'\b(mpin|pin|password|otp|credentials?)\b', caseSensitive: false);

/// True when [err] is the server refusing the saved LOGIN TOKEN (as opposed to
/// a wrong MPIN / password / OTP typed by the customer, which can also be a 401).
bool _isSessionExpired(DioException err) {
  if (err.response?.statusCode != 401) return false;
  // Only a request that actually carried a token can have an expired one.
  if (err.requestOptions.headers['Authorization'] == null) return false;
  if (err.requestOptions.extra['skipSessionExpiry'] == true) return false;

  final path = err.requestOptions.path;
  final isPublic = _publicAuthPrefixes.any(
    (prefix) => path.startsWith(prefix) || path.startsWith('/api$prefix'),
  );
  if (isPublic) return false;

  final data = err.response?.data;
  final message = data is Map ? '${data['message'] ?? data['error'] ?? ''}' : '';
  return !_credentialWords.hasMatch(message);
}

final dioProvider = Provider<Dio>((ref) {
  final candidateUrls = getCandidateBaseUrls();
  final initialUrl = defaultBaseUrl;

  final dio = Dio(
    BaseOptions(
      baseUrl: initialUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      validateStatus: (status) {
        return status != null && status >= 200 && status < 300;
      },
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Read at the moment of every request, so a token saved by a login
        // that just finished is used straight away. A storage problem must
        // never break the request itself.
        String? token;
        try {
          token = (await ref.read(secureSessionStorageProvider).readToken())?.trim();
        } catch (e) {
          debugPrint('[ApiClient] Could not read the saved token: $e');
        }

        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }

        // Ensure path consistently has /api without double /api
        final base = options.baseUrl.trim();
        final hasApiInBase = base.endsWith('/api') || base.endsWith('/api/');
        if (hasApiInBase && options.path.startsWith('/api/')) {
          options.path = options.path.substring(4);
        } else if (!hasApiInBase && !options.path.startsWith('/api/') && !options.path.startsWith('http')) {
          options.path = '/api${options.path.startsWith('/') ? options.path : '/${options.path}'}';
        }

        handler.next(options);
      },
      onError: (err, handler) {
        if (_isSessionExpired(err)) {
          debugPrint('[ApiClient] 401 on ${err.requestOptions.path}: the saved '
              'login is no longer valid, signing out.');
          ref.read(sessionExpiredProvider.notifier).signalExpired();
        }
        handler.next(err);
      },
    ),
  );

  dio.interceptors.add(
    ApiFallbackInterceptor(
      dio: dio,
      fallbackUrls: candidateUrls,
    ),
  );

  return dio;
});

class ApiFallbackInterceptor extends Interceptor {
  final Dio dio;
  final List<String> fallbackUrls;

  ApiFallbackInterceptor({
    required this.dio,
    required this.fallbackUrls,
  });

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final shouldFallback = _isRecoverable(err);
    final isRetried = err.requestOptions.extra['retried_fallback'] == true;

    if (shouldFallback && !isRetried) {
      final currentBaseUrl = dio.options.baseUrl;
      for (final candidate in fallbackUrls) {
        if (candidate.trim().toLowerCase() == currentBaseUrl.trim().toLowerCase()) {
          continue;
        }

        try {
          debugPrint('[ApiClient] Fallback attempt to $candidate for ${err.requestOptions.path}');

          final options = Options(
            method: err.requestOptions.method,
            headers: Map<String, dynamic>.from(err.requestOptions.headers),
            responseType: err.requestOptions.responseType,
            contentType: err.requestOptions.contentType,
            extra: {
              ...err.requestOptions.extra,
              'retried_fallback': true,
            },
          );

          final fallbackDio = Dio(
            BaseOptions(
              baseUrl: candidate,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
              sendTimeout: const Duration(seconds: 10),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              validateStatus: (status) => status != null && status >= 200 && status < 300,
            ),
          );

          final authHeader = err.requestOptions.headers['Authorization'];
          if (authHeader != null) {
            options.headers!['Authorization'] = authHeader;
          }

          var requestPath = err.requestOptions.path;
          if (requestPath.startsWith('/api/') && candidate.endsWith('/api')) {
            requestPath = requestPath.substring(4);
          }

          final response = await fallbackDio.request(
            requestPath,
            data: err.requestOptions.data,
            queryParameters: err.requestOptions.queryParameters,
            options: options,
          );

          debugPrint('[ApiClient] Successfully switched active baseUrl to $candidate');
          dio.options.baseUrl = candidate;
          return handler.resolve(response);
        } catch (fallbackError) {
          debugPrint('[ApiClient] Candidate $candidate failed: $fallbackError');
        }
      }
    }

    return handler.next(err);
  }

  bool _isRecoverable(DioException err) {
    if (err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout) {
      return true;
    }
    final status = err.response?.statusCode;
    if (status != null && status >= 500) {
      return true;
    }
    return false;
  }
}