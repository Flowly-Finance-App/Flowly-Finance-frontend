import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repository/video_kyc_repository_impl.dart';
import '../../domain/entities/video_kyc_session_entity.dart';

/// The worker-assigned Video KYC session of the logged-in customer.
class VideoKycController extends AsyncNotifier<VideoKycSessionEntity?> {
  @override
  FutureOr<VideoKycSessionEntity?> build() => _fetch();

  Future<VideoKycSessionEntity?> _fetch() {
    return ref.read(videoKycRepositoryProvider).getMySession();
  }

  Future<void> refresh({bool silent = true}) async {
    if (!silent) state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetch);
    if (next.hasError && state.hasValue) return;
    state = next;
  }

  /// Customer's reply to the recording-consent request. Throws on failure
  /// (the screen shows the message).
  Future<void> giveConsent(bool given) async {
    final session = state.value;
    if (session == null) return;

    await ref
        .read(videoKycRepositoryProvider)
        .submitConsent(sessionId: session.id, given: given);

    await refresh();
  }

  /// Validates the call window on the server and returns the WebRTC details.
  /// Throws (HTTP 409 message) if the call is not open yet.
  Future<VideoKycJoinEntity> join() async {
    final session = state.value;
    if (session == null) {
      throw StateError('No video KYC session available');
    }
    return ref.read(videoKycRepositoryProvider).joinSession(session.id);
  }
}
