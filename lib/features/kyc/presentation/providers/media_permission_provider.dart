import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/media_permission_state.dart';
import '../controllers/media_permission_controller.dart';

final mediaPermissionProvider =
    NotifierProvider<MediaPermissionController, MediaPermissionState>(
  MediaPermissionController.new,
);