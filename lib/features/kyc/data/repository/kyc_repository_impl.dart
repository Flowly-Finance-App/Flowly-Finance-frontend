import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/kyc_status_entity.dart';
import '../../domain/repository/kyc_repository.dart';
import '../datasource/kyc_remote_datasource.dart';

class KycRepositoryImpl implements KycRepository {
  final KycRemoteDataSource _remote;
  KycRepositoryImpl(this._remote);

  @override
  Future<void> submitKyc({
    required Map<String, String> fields,
    File? pan,
    File? aadhaar,
    File? selfie,
    File? document,
  }) {
    return _remote.submitKyc(
      fields: fields,
      pan: pan,
      aadhaar: aadhaar,
      selfie: selfie,
      document: document,
    );
  }

  @override
  Future<String> fetchKycStatus() async {
    final json = await _remote.fetchKycStatusRaw();
    return (json['kycStatus'] ?? json['status'] ?? KycStatusEntity.pending).toString();
  }

  @override
  Future<KycStatusEntity> fetchKycDetails() async {
    final json = await _remote.fetchKycStatusRaw();
    return KycStatusEntity.fromJson(json);
  }
}

final kycRepositoryProvider = Provider<KycRepository>((ref) {
  final remote = ref.watch(kycRemoteDataSourceProvider);
  return KycRepositoryImpl(remote);
});
