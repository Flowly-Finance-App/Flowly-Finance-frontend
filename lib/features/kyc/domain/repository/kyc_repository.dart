import 'dart:io';
import '../entities/kyc_status_entity.dart';

abstract class KycRepository {
  Future<void> submitKyc({
    required Map<String, String> fields,
    File? pan,
    File? aadhaar,
    File? selfie,
    File? document,
  });

  /// Raw backend `kycStatus`: pending | under_verification | verified | rejected
  Future<String> fetchKycStatus();

  /// Status + worker's rejection reason + video KYC state + bank account.
  Future<KycStatusEntity> fetchKycDetails();
}
