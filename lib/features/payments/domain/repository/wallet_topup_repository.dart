import '../entities/topup_entities.dart';

/// Wallet top-up through Stripe (/api/wallet/topup/intent,
/// /api/wallet/topups/:paymentIntentId/status, /api/wallet/config).
abstract class WalletTopUpRepository {
  /// Starts a top-up of [amount] rupees and returns the PaymentIntent details.
  Future<TopUpIntentEntity> createIntent({required double amount});

  /// Current status of one top-up payment.
  Future<TopUpStatusEntity> fetchStatus(String paymentIntentId);

  /// Stripe publishable key from the wallet config, if the backend sends one.
  Future<String> fetchPublishableKey();
}