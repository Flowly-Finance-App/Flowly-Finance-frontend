import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Downloads a PDF from the backend (the shared Dio client adds the login
/// token) and returns its bytes.
///
/// A real PDF starts with "%PDF". Anything else (an error page, a JSON error
/// message) is turned into a readable error instead of being saved as a broken
/// "PDF". With `ResponseType.bytes` the server's JSON error arrives as bytes,
/// so it is decoded here to keep the server's own message.
Future<List<int>> downloadPdfBytes(
  Dio dio,
  String path, {
  Map<String, dynamic>? query,
}) async {
  try {
    final response = await dio.get<List<int>>(
      path,
      queryParameters: query,
      options: Options(
        responseType: ResponseType.bytes,
        headers: {'Accept': 'application/pdf'},
      ),
    );
    final bytes = response.data ?? const <int>[];
    if (!_looksLikePdf(bytes)) {
      throw Exception(_messageFrom(bytes) ?? 'The server did not return a PDF file.');
    }
    return bytes;
  } on DioException catch (e) {
    final message = _messageFrom(e.response?.data);
    if (message != null) throw Exception(message);
    rethrow;
  }
}

bool _looksLikePdf(List<int> bytes) =>
    bytes.length > 4 &&
    bytes[0] == 0x25 && // %
    bytes[1] == 0x50 && // P
    bytes[2] == 0x44 && // D
    bytes[3] == 0x46; // F

/// The `message` of a JSON error body (given as bytes, text or a map).
String? _messageFrom(dynamic data) {
  try {
    dynamic decoded = data;
    if (data is List<int>) decoded = jsonDecode(utf8.decode(data));
    if (data is String) decoded = jsonDecode(data);
    if (decoded is Map) {
      final message = decoded['message'] ?? decoded['error'];
      if (message != null && message.toString().trim().isNotEmpty) {
        return message.toString();
      }
    }
  } catch (_) {
    // Not JSON.
  }
  return null;
}

/// A file name that is safe on every phone: letters, digits and underscores.
String pdfFileName(String name) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return '${slug.isEmpty ? 'document' : slug}.pdf';
}

/// Saves [bytes] in the app's documents folder and returns the file path.
Future<String> savePdf(List<int> bytes, String fileName) async {
  final dir = await getApplicationDocumentsDirectory();
  final folder = Directory('${dir.path}${Platform.pathSeparator}downloads');
  if (!await folder.exists()) await folder.create(recursive: true);
  final file = File('${folder.path}${Platform.pathSeparator}$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

/// Opens a saved PDF in the phone's PDF viewer (where it can also be shared
/// or saved elsewhere).
Future<void> openPdf(String path) async {
  final result = await OpenFilex.open(path, type: 'application/pdf');
  if (result.type == ResultType.done) return;
  if (result.type == ResultType.noAppToOpen) {
    throw Exception(
      'No PDF viewer app was found on this phone. The file is saved at $path',
    );
  }
  throw Exception(
    result.message.isNotEmpty ? result.message : 'Could not open the PDF.',
  );
}

/// Opens the phone's share sheet for a saved PDF (WhatsApp, e-mail, Drive...).
Future<void> sharePdf(String path, {String? text, String? subject}) async {
  if (!await File(path).exists()) {
    throw Exception('The file is no longer on this phone. Please download it again.');
  }
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(path, mimeType: 'application/pdf')],
      text: text,
      subject: subject,
    ),
  );
}