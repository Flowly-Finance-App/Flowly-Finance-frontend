import 'dart:collection';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A file downloaded from the backend (a profile photo, for example).
class SecureFile {
  final Uint8List bytes;
  final String? contentType;
  final String sourceUrl;

  const SecureFile({
    required this.bytes,
    required this.contentType,
    required this.sourceUrl,
  });
}

class SecureFileException implements Exception {
  final String message;
  final int? statusCode;
  const SecureFileException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class _BaseInfo {
  final String origin;
  final String apiPrefix;
  final String host;
  const _BaseInfo({
    required this.origin,
    required this.apiPrefix,
    required this.host,
  });
}

/// Downloads uploaded files from the backend.
///
/// The backend serves uploads through GET /uploads/:filename and
/// GET /api/documents/:filename and both need a logged-in user, so a plain
/// `Image.network(url)` (no Authorization header) gets 401/403. This loader
/// fetches the bytes through the app's own Dio client (which adds the Bearer
/// token) and turns the different address shapes the backend may return
/// (`uploads/a.jpg`, `/uploads/a.jpg`, a bare file name, a full URL, a
/// `localhost` URL) into addresses the phone can reach.
class SecureFileLoader {
  SecureFileLoader(this._dio);

  final Dio _dio;

  static const int _maxCacheEntries = 40;
  static final LinkedHashMap<String, SecureFile> _cache =
      LinkedHashMap<String, SecureFile>();

  /// Forget every downloaded file (call after a file was replaced or removed).
  static void clearCache() => _cache.clear();

  static const Set<String> _loopbackHosts = {
    'localhost',
    '127.0.0.1',
    '0.0.0.0',
    '10.0.2.2',
  };

  _BaseInfo _base() {
    final uri = Uri.parse(_dio.options.baseUrl.trim());
    final port = uri.hasPort ? ':${uri.port}' : '';
    final prefix = uri.path.replaceAll(RegExp(r'/+$'), '');
    return _BaseInfo(
      origin: '${uri.scheme}://${uri.host}$port',
      apiPrefix: prefix.isEmpty ? '/api' : prefix,
      host: uri.host,
    );
  }

  /// All addresses worth trying for [raw], best guess first.
  List<String> candidateUrls(String raw) {
    final base = _base();
    final text = raw.trim().replaceAll('\\', '/');
    if (text.isEmpty) return const [];

    final urls = <String>[];
    void add(String url) {
      final encoded = Uri.encodeFull(url);
      if (!urls.contains(encoded)) urls.add(encoded);
    }

    String? relativeName; // name below /uploads/

    final lower = text.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      final uri = Uri.tryParse(text);
      if (uri == null) {
        add(text);
      } else {
        final query = uri.hasQuery ? '?${uri.query}' : '';
        if (_loopbackHosts.contains(uri.host) && uri.host != base.host) {
          // The server built the link with its own "localhost".
          add('${base.origin}${uri.path}$query');
        }
        add(text);
        final idx = uri.path.toLowerCase().lastIndexOf('/uploads/');
        if (idx >= 0 &&
            (uri.host == base.host || _loopbackHosts.contains(uri.host))) {
          relativeName = uri.path.substring(idx + '/uploads/'.length);
        }
      }
    } else {
      final idx = lower.lastIndexOf('uploads/');
      if (idx >= 0) {
        relativeName = text.substring(idx + 'uploads/'.length);
      } else if (lower.startsWith('/api/') || lower.startsWith('api/')) {
        add('${base.origin}/${text.replaceFirst(RegExp(r'^/+'), '')}');
      } else {
        relativeName = text.replaceFirst(RegExp(r'^/+'), '');
      }
    }

    if (relativeName != null && relativeName.isNotEmpty) {
      add('${base.origin}/uploads/$relativeName');
      add('${base.origin}${base.apiPrefix}/documents/$relativeName');
    }
    return urls;
  }

  /// Downloads [raw] (a path or URL from the API) and returns the bytes.
  Future<SecureFile> load(String raw) async {
    final cached = _cache.remove(raw);
    if (cached != null) {
      _cache[raw] = cached; // mark as recently used
      return cached;
    }

    final base = _base();
    final candidates = candidateUrls(raw);
    if (candidates.isEmpty) {
      throw const SecureFileException('No file address was provided.');
    }

    int? lastStatus;
    String? lastReason;

    for (final url in candidates) {
      try {
        final sameHost = Uri.tryParse(url)?.host == base.host;
        // Our own server needs the login token. Any other host (a cloud
        // storage link, for example) must NOT receive it.
        final client = sameHost
            ? _dio
            : Dio(
                BaseOptions(
                  connectTimeout: const Duration(seconds: 20),
                  receiveTimeout: const Duration(seconds: 30),
                  validateStatus: (s) => s != null && s >= 200 && s < 300,
                ),
              );

        final response = await client.get<List<int>>(
          url,
          options: Options(
            responseType: ResponseType.bytes,
            headers: {'Accept': '*/*'},
          ),
        );

        final data = response.data;
        final type = response.headers.value('content-type');
        final lowerType = type?.toLowerCase() ?? '';
        final looksLikeError =
            lowerType.contains('json') || lowerType.contains('html');

        if (data == null || data.isEmpty || looksLikeError) {
          lastReason = 'The server returned no image (${type ?? 'unknown type'}).';
          debugPrint('[SecureFile] $url -> unusable response ($type)');
          continue;
        }

        final file = SecureFile(
          bytes: Uint8List.fromList(data),
          contentType: type,
          sourceUrl: url,
        );
        _cache[raw] = file;
        while (_cache.length > _maxCacheEntries) {
          _cache.remove(_cache.keys.first);
        }
        return file;
      } on DioException catch (e) {
        lastStatus = e.response?.statusCode ?? lastStatus;
        debugPrint('[SecureFile] $url -> ${e.response?.statusCode ?? e.type.name}');
      } catch (e) {
        lastReason = e.toString();
        debugPrint('[SecureFile] $url -> $e');
      }
    }

    if (lastStatus == 401 || lastStatus == 403) {
      throw SecureFileException(
        'You are not allowed to view this file ($lastStatus).',
        statusCode: lastStatus,
      );
    }
    if (lastStatus == 404) {
      throw const SecureFileException(
        'File not found on the server (404).',
        statusCode: 404,
      );
    }
    throw SecureFileException(
      lastReason ??
          (lastStatus != null
              ? 'Could not load this file ($lastStatus).'
              : 'Could not load this file. Check your connection.'),
      statusCode: lastStatus,
    );
  }
}

final secureFileLoaderProvider = Provider<SecureFileLoader>((ref) {
  return SecureFileLoader(ref.watch(dioProvider));
});