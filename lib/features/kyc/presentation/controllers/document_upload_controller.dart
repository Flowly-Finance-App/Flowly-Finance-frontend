import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/kyc_entity.dart';

/// Holds the KYC document images. [DocumentUploadState] lives in
/// domain/entities/kyc_entity.dart (single definition for the whole feature).
class DocumentUploadController
    extends Notifier<AsyncValue<DocumentUploadState>> {
  @override
  AsyncValue<DocumentUploadState> build() {
    return const AsyncData(DocumentUploadState());
  }

  DocumentUploadState get _current =>
      state.asData?.value ?? const DocumentUploadState();

  Future<File> _saveImage(File image, String name) async {
    if (!await image.exists()) {
      throw Exception('Image file not found. Please select it again.');
    }

    final directory = await getApplicationDocumentsDirectory();
    final uploadDirectory = Directory('${directory.path}/kyc_uploads');

    if (!await uploadDirectory.exists()) {
      await uploadDirectory.create(recursive: true);
    }

    final dotIndex = image.path.lastIndexOf('.');
    final extension = dotIndex >= 0 ? image.path.substring(dotIndex) : '.jpg';

    final savedFile = File(
      '${uploadDirectory.path}/${name}_${DateTime.now().microsecondsSinceEpoch}$extension',
    );

    return image.copy(savedFile.path);
  }

  Future<void> setFrontImage(File image) async {
    try {
      final saved = await _saveImage(image, 'kyc_front');
      state = AsyncData(_current.copyWith(frontImage: saved));
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }

  Future<void> setBackImage(File image) async {
    try {
      final saved = await _saveImage(image, 'kyc_back');
      state = AsyncData(_current.copyWith(backImage: saved));
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }

  Future<void> setSelfieImage(File image) async {
    try {
      final saved = await _saveImage(image, 'kyc_selfie');
      state = AsyncData(_current.copyWith(selfieImage: saved));
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }

  Future<void> setPanImage(File image) async {
    try {
      final saved = await _saveImage(image, 'kyc_pan');
      state = AsyncData(_current.copyWith(panImage: saved));
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
    }
  }

  void setDocType(IdentityDocType type) {
    state = AsyncData(DocumentUploadState(docType: type));
  }

  void removeFrontImage() {
    state = AsyncData(_current.copyWith(clearFrontImage: true));
  }

  void removeBackImage() {
    state = AsyncData(_current.copyWith(clearBackImage: true));
  }

  void removeSelfieImage() {
    state = AsyncData(_current.copyWith(clearSelfieImage: true));
  }

  void removePanImage() {
    state = AsyncData(_current.copyWith(clearPanImage: true));
  }

  void clearAll() {
    state = AsyncData(DocumentUploadState(docType: _current.docType));
  }
}