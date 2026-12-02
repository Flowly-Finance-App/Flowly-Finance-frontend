import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/video_kyc_session_entity.dart';
import '../../domain/repository/video_kyc_repository.dart';
import '../datasource/video_kyc_remote_datasource.dart';

class VideoKycRepositoryImpl implements VideoKycRepository {
  final VideoKycRemoteDataSource _remote;
  VideoKycRepositoryImpl(this._remote);

  @override
  Future<VideoKycSessionEntity?> getMySession() async {
    final json = await _remote.getMySession();
    return _session(json['data']);
  }

  @override
  Future<VideoKycSessionEntity?> getSession(String sessionId) async {
    final json = await _remote.getSession(sessionId);
    return _session(json['data']);
  }

  @override
  Future<VideoKycJoinEntity> joinSession(String sessionId) async {
    final json = await _remote.joinSession(sessionId);
    final join = VideoKycJoinEntity.fromJson(json);
    // The join response carries the id too; fall back to the one we asked for.
    return VideoKycJoinEntity(
      sessionId: join.sessionId.isEmpty ? sessionId : join.sessionId,
      role: join.role,
      iceServers: join.iceServers,
      recordingConsentGiven: join.recordingConsentGiven,
    );
  }

  @override
  Future<bool> submitConsent({
    required String sessionId,
    required bool given,
  }) async {
    final json = await _remote.submitConsent(sessionId: sessionId, given: given);
    return json['recordingConsentGiven'] == true;
  }

  VideoKycSessionEntity? _session(dynamic data) {
    if (data is Map) {
      return VideoKycSessionEntity.fromJson(Map<String, dynamic>.from(data));
    }
    return null;
  }
}

final videoKycRepositoryProvider = Provider<VideoKycRepository>((ref) {
  final remote = ref.watch(videoKycRemoteDataSourceProvider);
  return VideoKycRepositoryImpl(remote);
});
