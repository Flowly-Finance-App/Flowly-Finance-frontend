import '../entities/video_kyc_session_entity.dart';

abstract class VideoKycRepository {
  /// null when the worker has not scheduled a session yet.
  Future<VideoKycSessionEntity?> getMySession();

  Future<VideoKycSessionEntity?> getSession(String sessionId);

  Future<VideoKycJoinEntity> joinSession(String sessionId);

  Future<bool> submitConsent({required String sessionId, required bool given});
}
