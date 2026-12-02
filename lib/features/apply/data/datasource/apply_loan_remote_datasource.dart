import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/utils/multipart_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Name of the multipart field that carries the uploaded documents in
/// POST /api/loans/apply. If your backend expects a different field name,
/// change it here (and only here).
const String kLoanDocumentsField = 'documents';

/// Name of the text field that lists what each uploaded file is, in the same
/// order as the files (one entry per file).
const String kLoanDocumentTypesField = 'documentTypes';

class ApplyLoanRemoteDataSource {
  final Dio _dio;

  ApplyLoanRemoteDataSource(this._dio);

  /// POST /api/loans/apply - multipart: the application fields plus the
  /// uploaded documents.
  Future<Map<String, dynamic>> submitApplication({
    required Map<String, String> fields,
    required Map<String, String> documents,
  }) async {
    try {
      final formData = FormData();
      fields.forEach((key, value) => formData.fields.add(MapEntry(key, value)));

      for (final entry in documents.entries) {
        if (entry.value.isEmpty) continue;
        formData.files.add(
          MapEntry(
            kLoanDocumentsField,
            await toMultipartFile(entry.value, label: entry.key),
          ),
        );
        formData.fields.add(MapEntry(kLoanDocumentTypesField, entry.key));
      }

      final response = await _dio.post(
        '/loans/apply',
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(seconds: 120),
          receiveTimeout: const Duration(seconds: 120),
        ),
      );

      final responseData = response.data;
      if (responseData is Map<String, dynamic>) {
        return responseData;
      }
      return {};
    } on DioException catch (e) {
      throw Exception(_serverMessage(e));
    }
  }

  Future<List<dynamic>> getMyApplications() async {
    final response = await _dio.get('/loans/my-applications');

    final data = response.data;
    if (data is Map<String, dynamic>) {
      final applications = data['applications'];
      if (applications is List) {
        return applications;
      }
    }
    return [];
  }

  Future<Map<String, dynamic>> resubmitDocuments({
    required String applicationId,
    required Map<String, dynamic> data,
  }) async {
    final response = await _dio.post(
      '/loans/applications/$applicationId/resubmit-documents',
      data: data,
    );
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> acceptSanction({
    required String applicationId,
  }) async {
    final response = await _dio.post(
      '/loans/applications/$applicationId/accept-sanction',
    );
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> esignLoan({
    required String applicationId,
    required String signatureHash,
  }) async {
    final response = await _dio.post(
      '/loans/applications/$applicationId/esign',
      data: {'signatureHash': signatureHash},
    );
    return Map<String, dynamic>.from(response.data);
  }

  String _serverMessage(DioException e) {
    final data = e.response?.data;
    if (data is Map) {
      final msg = data['message'] ?? data['error'];
      if (msg != null) return msg.toString();
    }
    if (data is String && data.isNotEmpty && data.length < 300) return data;
    return e.message ?? 'Something went wrong';
  }
}

final applyLoanRemoteDataSourceProvider =
    Provider<ApplyLoanRemoteDataSource>((ref) {
  final dio = ref.watch(dioProvider);
  return ApplyLoanRemoteDataSource(dio);
});