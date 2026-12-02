/// Stripe settings for the card payments in the app (Add Money, EMI by card).
///
/// WHY THIS FILE EXISTS: the Stripe PaymentSheet cannot open without the
/// *publishable* key (`pk_test_...` / `pk_live_...`). The backend does not send
/// it (neither POST /wallet/topup/intent nor GET /wallet/config contain one),
/// so the app has to carry it itself. Without it the app showed
/// "Card payments are not set up yet. Please try again later."
///
/// Give the app the key in ONE of these ways:
///   1. Build flag (recommended):
///        flutter run --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_xxxxxxxx
///   2. Paste it into [_embedded] below.
///
/// IMPORTANT
///  * Use the publishable key of the SAME Stripe account whose SECRET key the
///    backend uses (Stripe Dashboard > Developers > API keys). A key from a
///    different account makes Stripe answer "No such payment_intent".
///  * NEVER put a secret key (`sk_...`) in the app. Publishable keys are meant
///    to be public; secret keys are not.
class StripeConfig {
  const StripeConfig._();

  static const String _fromBuild = String.fromEnvironment('STRIPE_PUBLISHABLE_KEY');

  /// The app's Stripe PUBLISHABLE test key (safe to ship in the app; it can only
  /// start payments, never read or move money). A key passed with
  /// --dart-define=STRIPE_PUBLISHABLE_KEY=... overrides it.
  static const String _embedded =
      'pk_test_51UJyO4DuIcZgJCzWbS7C5ufGCOofhWOxIqDa2xz14WcTnEVg3KflZpV10ikqRWBebmtCCBVku0exdzbDQ1Rlqi1e00lssNkToY';

  /// The key the app should use ('' when none was configured).
  static String get publishableKey {
    final fromBuild = _fromBuild.trim();
    return fromBuild.isNotEmpty ? fromBuild : _embedded.trim();
  }

  /// True for a real publishable key.
  static bool isValid(String key) {
    final k = key.trim();
    return k.startsWith('pk_test_') || k.startsWith('pk_live_');
  }

  /// True for a secret / restricted key, which must never be inside the app.
  static bool looksLikeSecret(String key) {
    final k = key.trim();
    return k.startsWith('sk_') || k.startsWith('rk_');
  }
}