import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/json_utils.dart';
import '../../domain/entities/emi_installment_entity.dart';
import '../../domain/entities/loan_application_entity.dart';
import '../../domain/entities/loan_document_upload.dart';
import '../../domain/entities/repayment_record_entity.dart';
import '../../domain/repository/loan_management_repository.dart';
import '../datasource/loan_management_remote_datasource.dart';

class LoanManagementRepositoryImpl implements LoanManagementRepository {
  final LoanManagementRemoteDataSource _remote;
  LoanManagementRepositoryImpl(this._remote);

  @override
  Future<List<LoanApplicationEntity>> fetchMyApplications() async {
    final raw = await _remote.fetchMyApplications();
    final apps = raw
        .whereType<Map>()
        .map((item) => LoanApplicationEntity.fromJson(Map<String, dynamic>.from(item)))
        .toList();
    // Newest first.
    apps.sort((a, b) {
      final da = a.appliedOn;
      final db = b.appliedOn;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
    return apps;
  }

  @override
  Future<String> acceptSanction(String applicationId) =>
      _remote.acceptSanction(applicationId);

  @override
  Future<String> esign({
    required String applicationId,
    required String signatureHash,
  }) =>
      _remote.esign(applicationId: applicationId, signatureHash: signatureHash);

  @override
  Future<String> uploadDocuments({
    required String applicationId,
    required List<LoanDocumentUpload> files,
    required bool isResubmission,
  }) =>
      _remote.uploadDocuments(
        applicationId: applicationId,
        files: files,
        isResubmission: isResubmission,
      );

  @override
  Future<List<EmiInstallmentEntity>> fetchSchedule(String loanId) async {
    final details = await fetchScheduleDetails(loanId);
    return details.schedule;
  }

  @override
  Future<LoanScheduleDetails> fetchScheduleDetails(String loanId) async {
    final payload = await _remote.fetchSchedulePayload(loanId);
    final raw = extractList(
      payload,
      const ['repayments', 'schedule', 'installments', 'repaymentSchedule', 'emis', 'data'],
    );
    final list = raw
        .whereType<Map>()
        .map((item) => EmiInstallmentEntity.fromJson(Map<String, dynamic>.from(item)))
        .toList()
      ..sort((a, b) => a.installmentNo.compareTo(b.installmentNo));

    final nocMap = asMap(payload['nocCertificate']);
    return LoanScheduleDetails(
      schedule: list,
      nocCertificate: nocMap.isEmpty
          ? const NocCertificateEntity()
          : NocCertificateEntity.fromJson(nocMap),
      interestType: toStr(payload['interestType'], 'diminishing'),
      status: toStr(payload['status']),
    );
  }

  @override
  Future<List<RepaymentRecordEntity>> fetchHistory(String loanId) async {
    final raw = await _remote.fetchHistory(loanId);
    final list = raw
        .whereType<Map>()
        .map((item) => RepaymentRecordEntity.fromJson(Map<String, dynamic>.from(item)))
        .toList();
    list.sort((a, b) {
      final da = a.paidOn;
      final db = b.paidOn;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
    return list;
  }

  @override
  Future<LoanRepaymentOutcome> payInstallmentFromBalance({
    required String loanId,
    required int installmentNo,
  }) async {
    final data = await _remote.payInstallmentFromBalance(
      loanId: loanId,
      installmentNo: installmentNo,
    );
    return _outcomeFromBalanceResponse(
      data,
      fallbackMessage: 'EMI #$installmentNo paid successfully.',
      installmentNo: installmentNo,
    );
  }

  @override
  Future<LoanRepaymentOutcome> payAllDuesFromBalance(String loanId) async {
    final data = await _remote.payAllDuesFromBalance(loanId);
    return _outcomeFromBalanceResponse(
      data,
      fallbackMessage: 'All dues paid successfully.',
      foreclosure: true,
    );
  }

  LoanRepaymentOutcome _outcomeFromBalanceResponse(
    Map<String, dynamic> data, {
    required String fallbackMessage,
    int? installmentNo,
    bool foreclosure = false,
  }) {
    final loanMap = asMap(data['loan']);
    final status = toStr(loanMap['status']).toLowerCase();
    final repayments = extractList(loanMap, const ['repayments']);
    String txId = '';
    double paid = 0;

    if (installmentNo != null) {
      for (final r in repayments.whereType<Map>()) {
        if (toInt(r['installmentNo']) == installmentNo) {
          final gw = asMap(r['gateway']);
          txId = toStr(gw['transactionId']);
          paid = toDouble(r['paidAmount'] ?? r['emiAmount']);
          break;
        }
      }
    } else if (foreclosure) {
      for (final r in repayments.whereType<Map>()) {
        paid += toDouble(r['paidAmount'] ?? r['emiAmount']);
        if (txId.isEmpty) {
          txId = toStr(asMap(r['gateway'])['transactionId']);
        }
      }
    }

    return LoanRepaymentOutcome(
      message: toStr(data['message'], fallbackMessage),
      receiptNumber: txId,
      transactionId: txId,
      amountPaid: paid,
      paymentMethod: 'Auto-Debit (Account Balance)',
      loanClosed: foreclosure || status == 'closed',
      accountBalance: data['accountBalance'] is num
          ? (data['accountBalance'] as num).toDouble()
          : null,
    );
  }

  @override
  Future<NocCertificateEntity> fetchNocDetails(String loanId) async {
    final data = await _remote.fetchNocDetails(loanId);
    final nocMap = asMap(data['noc']);
    final loanMap = asMap(data['loan']);
    final merged = nocMap.isNotEmpty ? nocMap : asMap(loanMap['nocCertificate']);
    if (merged.isEmpty) return const NocCertificateEntity();
    return NocCertificateEntity.fromJson(merged);
  }

  @override
  Future<String> applyForNoc(String loanId, {String? requestNote}) =>
      _remote.applyForNoc(loanId, requestNote: requestNote);

  @override
  Future<String> downloadNocPdf(String loanId, {String? certificateNumber}) =>
      _remote.downloadNocPdf(loanId, certificateNumber: certificateNumber);
}

final loanManagementRepositoryProvider = Provider<LoanManagementRepository>((ref) {
  return LoanManagementRepositoryImpl(ref.watch(loanManagementRemoteDataSourceProvider));
});