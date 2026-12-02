import 'dart:io';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';

/// Largest single upload the app will send.
const int kMaxUploadBytes = 8 * 1024 * 1024;

final Random _random = Random();

String _slug(String text) {
  final cleaned = text
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return cleaned.isEmpty ? 'document' : cleaned;
}

/// A short value that is different for every call (time + random), e.g.
/// `1762683721123_a3f9`. Used so that no two uploads ever share a file name.
String _uniqueStamp() {
  final random = _random.nextInt(0x10000).toRadixString(16).padLeft(4, '0');
  return '${DateTime.now().millisecondsSinceEpoch}_$random';
}

/// png / webp / pdf are kept; everything else (jpg, jpeg, heic ...) is sent as jpg.
String _extensionOf(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.png')) return 'png';
  if (lower.endsWith('.webp')) return 'webp';
  if (lower.endsWith('.pdf')) return 'pdf';
  return 'jpg';
}

/// Copies a freshly picked file to a NEW path that has never been used before.
///
/// Why: the camera / gallery picker can hand back the same temporary path (or
/// the same file name) for different pictures. Anything keyed by that path -
/// Flutter's image cache for the preview, or a server that stores uploads by
/// file name - then shows the PREVIOUS picture. A unique copy per pick makes
/// that impossible. Falls back to the original path if the copy fails.
Future<String> makeUniqueCopy(String path, {required String label}) async {
  try {
    final source = File(path);
    final copyPath = '${source.parent.path}${Platform.pathSeparator}'
        '${_slug(label)}_${_uniqueStamp()}.${_extensionOf(path)}';
    final copy = await source.copy(copyPath);
    return copy.path;
  } catch (_) {
    return path;
  }
}

/// Builds a multipart file with the correct content type (JPG, PNG, WEBP, PDF).
///
/// The file name starts with [label] so staff can recognise it
/// (e.g. `salary_slips_last_3_months_1762683721123_a3f9.jpg`) and ends with a
/// unique stamp. The name must be unique: the server keeps uploads under the
/// file name it receives, so a fixed name per label made a new upload collide
/// with (and show) an older picture that had the same name.
Future<MultipartFile> toMultipartFile(String path, {required String label}) async {
  final file = File(path);
  if (!await file.exists()) {
    throw Exception('"$label" could not be found on this device. Please pick it again.');
  }
  if (await file.length() > kMaxUploadBytes) {
    throw Exception('"$label" is larger than 8 MB. Please choose a smaller file.');
  }

  final extension = _extensionOf(path);
  final MediaType mediaType;
  switch (extension) {
    case 'png':
      mediaType = MediaType('image', 'png');
      break;
    case 'webp':
      mediaType = MediaType('image', 'webp');
      break;
    case 'pdf':
      mediaType = MediaType('application', 'pdf');
      break;
    default:
      mediaType = MediaType('image', 'jpeg');
  }

  return MultipartFile.fromFile(
    path,
    filename: '${_slug(label)}_${_uniqueStamp()}.$extension',
    contentType: mediaType,
  );
}