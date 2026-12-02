import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../domain/entities/media_permission_state.dart';

/// Camera + microphone permission handling for Video KYC.
class MediaPermissionController extends Notifier<MediaPermissionState> {
  @override
  MediaPermissionState build() => const MediaPermissionState();

  MediaAccess _map(PermissionStatus status) {
    if (status.isGranted || status.isLimited) return MediaAccess.granted;
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MediaAccess.permanentlyDenied;
    }
    return MediaAccess.denied;
  }

  /// Reads the current OS status WITHOUT showing a prompt.
  /// Call on screen open and when the app resumes from Settings.
  Future<MediaPermissionState> refresh() async {
    try {
      final cam = await Permission.camera.status;
      final mic = await Permission.microphone.status;
      state = state.copyWith(camera: _map(cam), microphone: _map(mic));
    } catch (_) {
      // Leave the previous state; the screen stays usable.
    }
    return state;
  }

  /// Shows the OS prompt(s). Returns true only when BOTH are granted.
  Future<bool> request() async {
    if (state.busy) return state.allGranted;
    state = state.copyWith(busy: true);
    try {
      final result =
          await [Permission.camera, Permission.microphone].request();
      state = state.copyWith(
        camera: _map(result[Permission.camera] ?? PermissionStatus.denied),
        microphone:
            _map(result[Permission.microphone] ?? PermissionStatus.denied),
        busy: false,
      );
    } catch (_) {
      state = state.copyWith(busy: false);
    }
    return state.allGranted;
  }

  /// Opens this app's page in the system Settings.
  Future<bool> openSettings() => openAppSettings();
}