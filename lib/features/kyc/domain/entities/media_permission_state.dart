/// Access level of a single OS permission (kept free of any plugin types so the
/// domain/presentation layers don't depend on permission_handler).
enum MediaAccess { unknown, granted, denied, permanentlyDenied }

/// What the permission screen should currently show.
enum MediaPermissionPhase { checking, granted, denied, permanentlyDenied }

class MediaPermissionState {
  final MediaAccess camera;
  final MediaAccess microphone;
  final bool busy;

  const MediaPermissionState({
    this.camera = MediaAccess.unknown,
    this.microphone = MediaAccess.unknown,
    this.busy = false,
  });

  bool get checked =>
      camera != MediaAccess.unknown && microphone != MediaAccess.unknown;

  bool get allGranted =>
      camera == MediaAccess.granted && microphone == MediaAccess.granted;

  bool get anyPermanentlyDenied =>
      camera == MediaAccess.permanentlyDenied ||
      microphone == MediaAccess.permanentlyDenied;

  MediaPermissionPhase get phase {
    if (!checked) return MediaPermissionPhase.checking;
    if (allGranted) return MediaPermissionPhase.granted;
    if (anyPermanentlyDenied) return MediaPermissionPhase.permanentlyDenied;
    return MediaPermissionPhase.denied;
  }

  MediaPermissionState copyWith({
    MediaAccess? camera,
    MediaAccess? microphone,
    bool? busy,
  }) {
    return MediaPermissionState(
      camera: camera ?? this.camera,
      microphone: microphone ?? this.microphone,
      busy: busy ?? this.busy,
    );
  }
}