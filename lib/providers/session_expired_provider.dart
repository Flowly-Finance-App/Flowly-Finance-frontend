import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Raised when the server rejects the saved login token (HTTP 401): the token
/// expired, was revoked, or the server's signing key changed.
///
/// The Dio client raises it ([signalExpired]); the app root listens and signs
/// the customer out cleanly (see `main.dart`). The value only counts events, so
/// every new event is a new state.
class SessionExpiredNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void signalExpired() => state = state + 1;
}

final sessionExpiredProvider =
    NotifierProvider<SessionExpiredNotifier, int>(SessionExpiredNotifier.new);