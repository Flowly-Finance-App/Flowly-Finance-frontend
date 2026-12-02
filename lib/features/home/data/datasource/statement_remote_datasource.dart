import 'package:dio/dio.dart';
import 'package:flowly_finance_app/core/network/dio/api_client_provider.dart';
import 'package:flowly_finance_app/core/network/dio/request_options.dart';
import 'package:flowly_finance_app/core/utils/pdf_download_utils.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/statement_entity.dart';

/// Raw calls for the customer's statements:
///   GET  /statements/my-statements
///   GET  /statements/download      (the PDF)
///   POST /statements/email         (the PDF to the customer's e-mail)
///
/// Which statement is asked for is built in ONE place
/// ([StatementEntity.params]); with no statement, only the format is sent and
/// the backend decides what "the statement" is.
class StatementRemoteDataSource {
  final Dio _dio;
  StatementRemoteDataSource(this._dio);

  Future<List<StatementEntity>> fetchMy() async {
    final response = await _dio.get('/statements/my-statements');
    final data = response.data;

    List<dynamic> list = const [];
    if (data is List) {
      list = data;
    } else if (data is Map) {
      for (final source in [data, if (data['data'] is Map) data['data'] as Map]) {
        for (final key in const ['statements', 'data', 'items']) {
          final value = source[key];
          if (value is List) {
            list = value;
            break;
          }
        }
        if (list.isNotEmpty) break;
      }
    }

    return list
        .whereType<Map>()
        .map((e) => StatementEntity.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Map<String, dynamic> _params(StatementEntity? statement) =>
      statement?.params ?? const {'format': 'pdf'};

  /// Downloads the PDF, saves it and returns the file path.
  Future<String> downloadPdf(StatementEntity? statement) async {
    final params = _params(statement);
    if (kDebugMode) debugPrint('[Statement] GET /statements/download query=$params');
    final bytes = await downloadPdfBytes(_dio, '/statements/download', query: params);
    final name = pdfFileName('flowly_statement_${statement?.label ?? 'latest'}');
    return savePdf(bytes, name);
  }

  Future<String> emailStatement(StatementEntity? statement) async {
    final params = _params(statement);
    if (kDebugMode) debugPrint('[Statement] POST /statements/email body=$params');
    try {
      final response = await _dio.post(
        '/statements/email',
        data: params,
        options: noReplayOptions(),
      );
      if (kDebugMode) debugPrint('[Statement] <- ${response.statusCode} ${response.data}');
      final data = response.data;
      if (data is Map && data['message'] != null && '${data['message']}'.trim().isNotEmpty) {
        return '${data['message']}';
      }
      return 'The statement was sent to your registered e-mail.';
    } on DioException catch (e) {
      if (kDebugMode) debugPrint('[Statement] <- ${e.response?.statusCode} ${e.response?.data}');
      rethrow;
    }
  }
}

final statementRemoteDataSourceProvider = Provider<StatementRemoteDataSource>((ref) {
  return StatementRemoteDataSource(ref.watch(dioProvider));
});