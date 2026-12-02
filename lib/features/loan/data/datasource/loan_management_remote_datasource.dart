import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flowly_finance_app/core/utils/multipart_utils.dart';
import 'package:flowly_finance_app/core/utils/pdf_download_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/loan_document_upload.dart';

/// Raw calls for the customer-side loan endpoints:
///   /loans/my-applications, /loans/applications/:id/{accept-sanction,esign,
///   documents,resubmit-documents}, /repayments/{schedule,history,
///   pay-auto-debit,pay-auto-debit-all,noc}/:loanId
class LoanManagementRemoteDataSource {
  final Dio _dio;
  LoanManagementRemoteDataSource(this._dio);

  static const int maxFileBytes = 8 * 1024 * 1024;

  String _enc(String value) => Uri.encodeComponent(value);

  // ---------- Applications ----------

  Future<List<dynamic>> fetchMyApplications() async {
    final response = await _dio.get('/loans/my-applications');
    return extractList(response.data, const ['applications', 'loans', 'data']);
  }

  Future<String> acceptSanction(String applicationId) async {
    final response = await _dio.post(
      '/loans/applications/${_enc(applicationId)}/accept-sanction',
    );
    return _message(response.data, 'Sanction letter accepted.');
  }

  Future<String> esign({
    required String applicationId,
    required String signatureHash,
  }) async {
    final response = await _dio.post(
      '/loans/applications/${_enc(applicationId)}/esign',
      data: {'signatureHash': signatureHash},
    );
    return _message(response.data, 'Loan agreement signed.');
  }

  Future<String> uploadDocuments({
    required String applicationId,
    required List<LoanDocumentUpload> files,
    required bool isResubmission,
  }) async {
    final formData = FormData();
    for (final upload in files) {
      final file = File(upload.filePath);
      if (!await file.exists()) continue;
      final length = await file.length();
      if (length > maxFileBytes) {
        throw Exception(
          '"${upload.label}" is larger than 8 MB. Please choose a smaller file.',
        );
      }
      formData.files.add(
        // Unique file name per upload (see toMultipartFile).
        MapEntry('documents', await toMultipartFile(file.path, label: upload.label)),
      );
    }
    if (formData.files.isEmpty) {
      throw Exception('Please choose at least one document.');
    }

    final path = isResubmission
        ? '/loans/applications/${_enc(applicationId)}/resubmit-documents'
        : '/loans/applications/${_enc(applicationId)}/documents';

    final options = Options(
      contentType: 'multipart/form-data',
      sendTimeout: const Duration(seconds: 120),
      receiveTimeout: const Duration(seconds: 120),
    );

    final response = isResubmission
        ? await _dio.post(path, data: formData, options: options)
        : await _dio.put(path, data: formData, options: options);

    return _message(response.data, 'Documents uploaded.');
  }

  // ---------- Repayments & NOC ----------

  Future<Map<String, dynamic>> fetchSchedulePayload(String loanId) async {
    final response = await _dio.get('/repayments/schedule/${_enc(loanId)}');
    final data = asMap(response.data);
    final loan = asMap(data['loan']);
    return loan.isNotEmpty ? loan : data;
  }

  Future<List<dynamic>> fetchSchedule(String loanId) async {
    final response = await _dio.get('/repayments/schedule/${_enc(loanId)}');
    return extractList(
      response.data,
      const ['schedule', 'installments', 'repaymentSchedule', 'emis', 'data'],
    );
  }

  Future<List<dynamic>> fetchHistory(String loanId) async {
    final response = await _dio.get('/repayments/history/${_enc(loanId)}');
    return extractList(
      response.data,
      const ['history', 'payments', 'repayments', 'transactions', 'data'],
    );
  }

  Future<Map<String, dynamic>> payInstallmentFromBalance({
    required String loanId,
    required int installmentNo,
  }) async {
    final response = await _dio.post(
      '/repayments/pay-auto-debit/${_enc(loanId)}/$installmentNo',
      options: Options(extra: const {'retried_fallback': true}),
    );
    return asMap(response.data);
  }

  Future<Map<String, dynamic>> payAllDuesFromBalance(String loanId) async {
    final response = await _dio.post(
      '/repayments/pay-auto-debit-all/${_enc(loanId)}',
      options: Options(extra: const {'retried_fallback': true}),
    );
    return asMap(response.data);
  }

  Future<Map<String, dynamic>> fetchNocDetails(String loanId) async {
    final response = await _dio.get('/repayments/noc/${_enc(loanId)}');
    return asMap(response.data);
  }

  Future<String> applyForNoc(String loanId, {String? requestNote}) async {
    final note = requestNote?.trim() ?? '';
    final response = await _dio.post(
      '/repayments/noc/${_enc(loanId)}/apply',
      data: note.isNotEmpty ? {'requestNote': note} : const <String, dynamic>{},
    );
    return _message(response.data, 'NOC request submitted.');
  }

  Future<String> downloadNocPdf(String loanId, {String? certificateNumber}) async {
    final bytes = await downloadPdfBytes(
      _dio,
      '/repayments/noc/${_enc(loanId)}',
      query: const {'format': 'pdf'},
    );
    final name = certificateNumber != null && certificateNumber.trim().isNotEmpty
        ? 'noc_$certificateNumber'
        : 'noc_$loanId';
    return savePdf(bytes, pdfFileName(name));
  }

  // ---------- helpers ----------

  String _message(dynamic data, String fallback) {
    if (data is Map) {
      final msg = data['message'];
      if (msg != null && msg.toString().trim().isNotEmpty) return msg.toString();
    }
    return fallback;
  }
}

final loanManagementRemoteDataSourceProvider =
    Provider<LoanManagementRemoteDataSource>((ref) {
  return LoanManagementRemoteDataSource(ref.watch(dioProvider));
});