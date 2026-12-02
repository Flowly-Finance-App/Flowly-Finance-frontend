import '../entities/transfer_entities.dart';

abstract class TransferRepository {
  Future<TransferConfigEntity> fetchConfig();

  Future<BeneficiaryEntity> validateBeneficiary(String accountNumber);

  Future<String> requestOtp({required double amount, required String toAccountNumber});

  /// Starts the transfer. Returns the raw response (the Stripe client secret
  /// for the card step, or the finished transfer).
  Future<Map<String, dynamic>> createStripeTransfer({
    required String toAccountNumber,
    required double amount,
    required String mpin,
    String otp = '',
    String remarks = '',
    String toAccountId = '',
  });

  Future<TransferStatusEntity> fetchStripeStatus(String paymentIntentId);

  Future<TransferStatusEntity> confirmStripeTransfer(String paymentIntentId);

  Future<List<TransferRecordEntity>> fetchHistory({int page = 1, int limit = 20});

  Future<Map<String, dynamic>> fetchReceipt(String receiptNumber);

  /// Downloads the receipt PDF and saves it. Returns the file path (to open or share).
  Future<String> downloadReceiptPdf(String receiptNumber);
}