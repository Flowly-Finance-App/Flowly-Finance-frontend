import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/video_kyc_session_entity.dart';
import '../controllers/video_kyc_controller.dart';

final videoKycProvider =
    AsyncNotifierProvider<VideoKycController, VideoKycSessionEntity?>(
  VideoKycController.new,
);
