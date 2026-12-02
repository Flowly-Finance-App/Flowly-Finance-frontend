import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/kyc_api_error.dart';
import '../../data/repository/kyc_repository_impl.dart';
import '../../domain/entities/kyc_entity.dart';
import '../providers/document_upload_provider.dart';
import '../providers/kyc_form_provider.dart';
import '../providers/kyc_status_provider.dart';

/// Submits (or RE-submits after a worker rejection) the KYC application.
///
/// POST /kyc/submit  (multipart/form-data, Bearer token, customer role)
///   required fields : address, idType, idNumber
///   optional fields : dob (YYYY-MM-DD), gender (Male|Female|Other), panNumber
///   files           : pan, aadhaar, selfie, document   (jpg/png/webp/pdf, <= 8 MB each)
///
/// idType = aadhaar -> file field `aadhaar`   (+ `pan` PAN card)
/// idType = pan     -> file field `pan`
/// idType = passport-> file field `document`  (+ `pan` PAN card)
/// The backend only approves a KYC that contains a PAN document and a selfie.
class KycSubmitController extends AsyncNotifier<void> {
  static const int maxFileBytes = 8 * 1024 * 1024;

  @override
  FutureOr<void> build() {}

  Future<void> submit() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final form = ref.read(kycFormProvider);
      final doc = ref.read(documentUploadProvider).value;

      if (doc == null || doc.frontImage == null || doc.selfieImage == null) {
        throw const KycApiException('Please upload all required documents');
      }

      if (doc.docType == IdentityDocType.drivingLicence) {
        throw const KycApiException(
          'Driving licence is not supported yet. Please choose Aadhaar, PAN or Passport.',
        );
      }

      if (doc.needsPanCard && doc.panImage == null) {
        throw const KycApiException('Please upload your PAN card');
      }

      final idNumber = form.idNumber.trim();
      if (idNumber.isEmpty) {
        throw const KycApiException('Please enter your ID number');
      }

      final address = form.address.trim();
      if (address.isEmpty) {
        throw const KycApiException('Please enter your address');
      }

      final fullAddress = form.city.trim().isEmpty
          ? address
          : '$address, ${form.city.trim()}';

      final fields = <String, String>{
        'address': fullAddress,
        'idType': doc.docType.name, // aadhaar | pan | passport
        'idNumber': idNumber,
        if (_apiDob(form.dob).isNotEmpty) 'dob': _apiDob(form.dob),
        if (form.gender.trim().isNotEmpty) 'gender': form.gender.trim(),
        if (doc.docType == IdentityDocType.pan)
          'panNumber': idNumber
        else if (form.panNumber.trim().isNotEmpty)
          'panNumber': form.panNumber.trim(),
      };

      File? pan;
      File? aadhaar;
      File? document;

      switch (doc.docType) {
        case IdentityDocType.pan:
          pan = doc.frontImage;
          document = doc.frontImage;
          break;
        case IdentityDocType.aadhaar:
          aadhaar = doc.frontImage; 
          pan = doc.panImage;
          document = doc.frontImage;
          break;
        case IdentityDocType.passport:
          document = doc.frontImage;
          pan = doc.panImage;
          break;
        case IdentityDocType.drivingLicence:
          break;
      }

      for (final file in [pan, aadhaar, document, doc.selfieImage]) {
        if (file != null && await file.length() > maxFileBytes) {
          throw const KycApiException('Each file must be 8 MB or smaller');
        }
      }

      final repo = ref.read(kycRepositoryProvider);
      await repo.submitKyc(
        fields: fields,
        pan: pan,
        aadhaar: aadhaar,
        selfie: doc.selfieImage,
        document: document,
      );

      // The server flips kycStatus to "under_verification" — reload it.
      ref.invalidate(kycDetailsProvider);
      ref.invalidate(kycStatusProvider);
    });
  }

  /// The form shows DD/MM/YYYY; the backend (and its OCR check) wants YYYY-MM-DD.
  String _apiDob(String value) {
    final text = value.trim();
    final parts = text.split('/');
    if (parts.length == 3) {
      final dd = parts[0].padLeft(2, '0');
      final mm = parts[1].padLeft(2, '0');
      return '${parts[2]}-$mm-$dd';
    }
    return text;
  }
}