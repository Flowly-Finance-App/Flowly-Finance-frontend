import 'package:flowly_finance_app/core/utils/json_utils.dart';

/// What the backend returns from POST /api/wallet/topup/intent: everything the
/// Stripe PaymentSheet needs to collect the card payment.
class TopUpIntentEntity {
  /// Secret of the Stripe PaymentIntent. Never log or store this.
  final String clientSecret;

  /// Id of the PaymentIntent ("pi_..."), used to poll the top-up status.
  final String paymentIntentId;

  /// Stripe publishable key, when the backend sends it (optional).
  final String publishableKey;

  /// Only set when the backend wants saved cards in the sheet.
  final String customerId;
  final String ephemeralKeySecret;

  const TopUpIntentEntity({
    required this.clientSecret,
    required this.paymentIntentId,
    this.publishableKey = '',
    this.customerId = '',
    this.ephemeralKeySecret = '',
  });

  bool get canSaveCards => customerId.isNotEmpty && ephemeralKeySecret.isNotEmpty;

  /// A PaymentIntent client secret looks like `pi_123_secret_456`; the part
  /// before `_secret_` is the PaymentIntent id.
  static String paymentIntentIdFromSecret(String secret) {
    final index = secret.indexOf('_secret_');
    return index > 0 ? secret.substring(0, index) : '';
  }

  /// The response may be flat, wrapped in `data`, or hold a nested
  /// `paymentIntent` object, so lookups also search one level of nesting.
  factory TopUpIntentEntity.fromJson(Map<String, dynamic> json) {
    final lookup = <String, dynamic>{...json};
    for (final value in json.values) {
      if (value is Map) {
        asMap(value).forEach((k, v) => lookup.putIfAbsent(k, () => v));
      }
    }

    final secret = toStr(pickFirst(
      lookup,
      const ['clientSecret', 'client_secret', 'paymentIntentClientSecret'],
    ));

    var intentId = toStr(pickFirst(
      lookup,
      const ['paymentIntentId', 'payment_intent_id', 'paymentIntent'],
    ));
    if (!intentId.startsWith('pi_')) {
      // A bare "id" is only trusted when it really is a PaymentIntent id.
      final id = toStr(lookup['id']);
      intentId = id.startsWith('pi_') ? id : paymentIntentIdFromSecret(secret);
    }

    return TopUpIntentEntity(
      clientSecret: secret,
      paymentIntentId: intentId,
      publishableKey: toStr(pickFirst(
        lookup,
        const ['publishableKey', 'publishable_key', 'stripePublishableKey'],
      )),
      customerId: toStr(pickFirst(lookup, const ['customerId', 'customer'])),
      ephemeralKeySecret: toStr(pickFirst(
        lookup,
        const ['ephemeralKey', 'ephemeralKeySecret', 'customerEphemeralKeySecret'],
      )),
    );
  }
}

/// Where a top-up payment stands, from the customer's point of view.
enum TopUpOutcome { succeeded, pending, failed }

/// GET /api/wallet/topups/:paymentIntentId/status
class TopUpStatusEntity {
  final String status;
  const TopUpStatusEntity(this.status);

  TopUpOutcome get outcome {
    final s = status.toLowerCase();
    if (s.contains('succe') || s.contains('paid') || s.contains('complet') || s.contains('credit')) {
      return TopUpOutcome.succeeded;
    }
    if (s.contains('fail') ||
        s.contains('cancel') ||
        s.contains('declin') ||
        s.contains('expire') ||
        s.contains('requires_payment_method')) {
      return TopUpOutcome.failed;
    }
    return TopUpOutcome.pending;
  }

  factory TopUpStatusEntity.fromJson(Map<String, dynamic> json) {
    final nested = <String, dynamic>{...json};
    for (final value in json.values) {
      if (value is Map) {
        asMap(value).forEach((k, v) => nested.putIfAbsent(k, () => v));
      }
    }
    return TopUpStatusEntity(
      toStr(pickFirst(nested, const ['status', 'paymentStatus', 'state'])),
    );
  }
}