import 'package:flowly_finance_app/core/config/stripe_config.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode, kIsWeb;
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import '../../domain/entities/topup_entities.dart';

/// How the PaymentSheet ended when it did not fail.
enum TopUpSheetResult { completed, cancelled }

/// A payment problem with a message that is safe to show the customer.
class TopUpPaymentException implements Exception {
  final String message;
  const TopUpPaymentException(this.message);

  @override
  String toString() => message;
}

/// Thin wrapper around the Stripe SDK. This is the ONLY file that imports
/// `flutter_stripe`, so the rest of the app stays free of SDK types.
class StripePaymentService {
  static const String merchantName = 'Flowly Finance';

  static String _appliedKey = '';

  /// The publishable key to use: a valid one sent by the backend wins,
  /// otherwise the one configured in the app ([StripeConfig]).
  /// Returns '' when there is none.
  static String resolveKey({String fromBackend = ''}) {
    final backend = fromBackend.trim();
    if (StripeConfig.isValid(backend)) return backend;
    return StripeConfig.publishableKey;
  }

  /// Sets the publishable key and starts the Stripe SDK. Called once from
  /// main() so Stripe is ready before the first payment; [pay] repeats it
  /// only if the key changed. Never throws: a problem is logged and [pay]
  /// reports it to the customer if it still exists then.
  static Future<void> initialize() async {
    if (kIsWeb) return;
    final key = resolveKey();
    if (!StripeConfig.isValid(key) || key == _appliedKey) return;
    try {
      Stripe.publishableKey = key;
      await Stripe.instance.applySettings();
      _appliedKey = key;
      debugPrint('[Stripe] initialised with ${key.substring(0, 12)}...');
    } catch (e) {
      debugPrint('[Stripe] initialisation failed: $e');
    }
  }

  /// Opens the Stripe PaymentSheet for [intent] and waits for the customer.
  ///
  /// Returns [TopUpSheetResult.cancelled] if they close the sheet, and
  /// throws [TopUpPaymentException] if the payment fails.
  Future<TopUpSheetResult> pay({
    required TopUpIntentEntity intent,
    String fallbackPublishableKey = '',
  }) async {
    if (kIsWeb) {
      throw const TopUpPaymentException(
        'Card payments are only available in the mobile app.',
      );
    }

    final key = resolveKey(
      fromBackend: intent.publishableKey.isNotEmpty
          ? intent.publishableKey
          : fallbackPublishableKey,
    );
    if (StripeConfig.looksLikeSecret(key)) {
      // A secret key inside an app can be stolen: refuse to use it.
      debugPrint('[Stripe] A SECRET key (sk_...) was configured. Use the '
          'publishable key (pk_...) instead.');
      throw TopUpPaymentException(
        kDebugMode
            ? 'A Stripe SECRET key (sk_...) is configured in the app. Use the '
                'publishable key (pk_test_...) instead.'
            : 'Card payments are not set up yet. Please try again later.',
      );
    }
    if (!StripeConfig.isValid(key)) {
      debugPrint('[Stripe] No publishable key. Run with '
          '--dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_... or set it in '
          'lib/core/config/stripe_config.dart');
      throw TopUpPaymentException(
        kDebugMode
            ? 'Stripe publishable key is missing. Run the app with '
                '--dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_... or paste the '
                'key into lib/core/config/stripe_config.dart.'
            : 'Card payments are not set up yet. Please try again later.',
      );
    }

    try {
      if (key != _appliedKey) {
        Stripe.publishableKey = key;
        await Stripe.instance.applySettings();
        _appliedKey = key;
      }

      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: intent.clientSecret,
          merchantDisplayName: merchantName,
          style: ThemeMode.light,
          // Saved cards are offered only if the backend sent both values.
          customerId: intent.canSaveCards ? intent.customerId : null,
          customerEphemeralKeySecret:
              intent.canSaveCards ? intent.ephemeralKeySecret : null,
        ),
      );

      await Stripe.instance.presentPaymentSheet();
      return TopUpSheetResult.completed;
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        return TopUpSheetResult.cancelled;
      }
      debugPrint('[Stripe] ${e.error.code}: ${e.error.message}');
      final message = e.error.localizedMessage ?? e.error.message;
      throw TopUpPaymentException(
        (message != null && message.trim().isNotEmpty)
            ? message
            : 'The payment could not be completed. Please try again.',
      );
    } on TopUpPaymentException {
      rethrow;
    } catch (e) {
      // Typical causes: MainActivity is not a FlutterFragmentActivity, the
      // Android theme is not an AppCompat theme, or the key/secret belong to
      // different Stripe accounts.
      debugPrint('[Stripe] PaymentSheet failed: $e');
      throw TopUpPaymentException(
        kDebugMode
            ? 'Could not open the payment screen: $e'
            : 'Could not open the payment screen. Please try again.',
      );
    }
  }
}

final stripePaymentServiceProvider = Provider<StripePaymentService>((ref) {
  return StripePaymentService();
});