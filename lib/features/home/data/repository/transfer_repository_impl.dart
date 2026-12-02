import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/pdf_download_utils.dart';
import '../../domain/entities/transfer_entities.dart';
import '../../domain/repository/transfer_repository.dart';
import '../datasource/transfer_remote_datasource.dart';

class TransferRepositoryImpl implements TransferRepository {
  final TransferRemoteDataSource _remote;
  TransferRepositoryImpl(this._remote);

  @override
  Future<TransferConfigEntity> fetchConfig() async =>
      TransferConfigEntity.fromJson(await _remote.fetchConfig());

  @override
  Future<BeneficiaryEntity> validateBeneficiary(String accountNumber) async =>
      BeneficiaryEntity.fromResponse(
        await _remote.validateBeneficiary(accountNumber),
        accountNumber,
      );

  @override
  Future<String> requestOtp({
    required double amount,
    required String toAccountNumber,
  }) =>
      _remote.requestOtp(amount: amount, toAccountNumber: toAccountNumber);

  @override
  Future<Map<String, dynamic>> createStripeTransfer({
    required String toAccountNumber,
    required double amount,
    required String mpin,
    String otp = '',
    String remarks = '',
    String toAccountId = '',
  }) =>
      _remote.createStripeTransfer(
        toAccountNumber: toAccountNumber,
        amount: amount,
        mpin: mpin,
        otp: otp,
        remarks: remarks,
        toAccountId: toAccountId,
      );

  @override
  Future<TransferStatusEntity> fetchStripeStatus(String paymentIntentId) async =>
      TransferStatusEntity.fromJson(await _remote.fetchStripeStatus(paymentIntentId));

  @override
  Future<TransferStatusEntity> confirmStripeTransfer(String paymentIntentId) async =>
      TransferStatusEntity.fromJson(await _remote.confirmStripeTransfer(paymentIntentId));

  @override
  Future<List<TransferRecordEntity>> fetchHistory({int page = 1, int limit = 20}) async {
    final raw = await _remote.fetchHistory(page: page, limit: limit);
    return raw
        .whereType<Map>()
        .map((e) => TransferRecordEntity.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<Map<String, dynamic>> fetchReceipt(String receiptNumber) =>
      _remote.fetchReceipt(receiptNumber);

  @override
  Future<String> downloadReceiptPdf(String receiptNumber) async {
    final bytes = await _remote.downloadReceiptPdf(receiptNumber);
    return savePdf(bytes, pdfFileName('flowly_receipt_$receiptNumber'));
  }
}

final transferRepositoryProvider = Provider<TransferRepository>((ref) {
  return TransferRepositoryImpl(ref.watch(transferRemoteDataSourceProvider));
});