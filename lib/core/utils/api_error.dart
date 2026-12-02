import 'package:dio/dio.dart';

/// Turns any thrown object into a message that is safe to show the user.
String apiErrorMessage(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map) {
      final msg = data['message'] ?? data['error'];
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString();
      }
    }
    if (data is String && data.trim().isNotEmpty && data.length < 200) {
      return data;
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'The server took too long to respond. Please try again.';
      case DioExceptionType.connectionError:
        return 'Cannot reach the server. Check your internet connection.';
      default:
        break;
    }
    final status = error.response?.statusCode;
    if (status == 401) return 'Your session expired. Please log in again.';
    if (status == 403) return 'You do not have permission to do this.';
    if (status == 404) return 'Not found.';
    return error.message ?? 'Something went wrong.';
  }
  final text = error.toString();
  return text.startsWith('Exception: ') ? text.substring(11) : text;
}