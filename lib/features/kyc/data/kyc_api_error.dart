import 'package:dio/dio.dart';

/// Clean, user-readable error for every KYC / Video KYC / notification call.
/// `toString()` returns only the message so `${result.error}` in a SnackBar
/// shows the backend text (e.g. "Please provide address, idType, and idNumber").
class KycApiException implements Exception {
  final String message;
  final int? statusCode;

  const KycApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

KycApiException toKycApiException(Object error) {
  if (error is KycApiException) return error;

  if (error is DioException) {
    final data = error.response?.data;
    String? message;

    if (data is Map) {
      final msg = data['message']?.toString();
      final err = data['error']?.toString();
      if (msg != null && err != null && err.isNotEmpty && msg != err) {
        message = '$msg ($err)';
      } else {
        message = msg ?? err;
      }
    } else if (data is String &&
        data.trim().isNotEmpty &&
        !data.trimLeft().startsWith('<')) {
      message = data;
    }

    if (message == null || message.isEmpty) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          message = 'The server is taking too long to respond. Please try again.';
          break;
        case DioExceptionType.connectionError:
          message = 'No internet connection. Please check your network.';
          break;
        default:
          message = error.message ?? 'Something went wrong';
      }
    }

    return KycApiException(message, statusCode: error.response?.statusCode);
  }

  return KycApiException(error.toString().replaceFirst('Exception: ', ''));
}

Future<T> guardKycApi<T>(Future<T> Function() action) async {
  try {
    return await action();
  } catch (e) {
    throw toKycApiException(e);
  }
}
