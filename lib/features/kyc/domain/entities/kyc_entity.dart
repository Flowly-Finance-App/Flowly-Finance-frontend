import 'dart:io';

enum IdentityDocType { aadhaar, pan, passport, drivingLicence }

extension IdentityDocTypeLabel on IdentityDocType {
  String get label {
    switch (this) {
      case IdentityDocType.aadhaar:
        return 'Aadhaar card';
      case IdentityDocType.pan:
        return 'PAN card';
      case IdentityDocType.passport:
        return 'Passport';
      case IdentityDocType.drivingLicence:
        return 'Driving licence';
    }
  }
}

class KycFormState {
  final String name;
  final String dob;
  final String gender;
  final String mobile;
  final String email;
  final String city;
  final String address;
  final String idNumber;
  final String panNumber;

  const KycFormState({
    this.name = '',
    this.dob = '',
    this.gender = '',
    this.mobile = '',
    this.email = '',
    this.city = '',
    this.address = '',
    this.idNumber = '',
    this.panNumber = '',
  });

  KycFormState copyWith({
    String? name,
    String? dob,
    String? gender,
    String? mobile,
    String? email,
    String? city,
    String? address,
    String? idNumber,
    String? panNumber,
  }) {
    return KycFormState(
      name: name ?? this.name,
      dob: dob ?? this.dob,
      gender: gender ?? this.gender,
      mobile: mobile ?? this.mobile,
      email: email ?? this.email,
      city: city ?? this.city,
      address: address ?? this.address,
      idNumber: idNumber ?? this.idNumber,
      panNumber: panNumber ?? this.panNumber,
    );
  }
}

class DocumentUploadState {
  final IdentityDocType docType;
  final File? frontImage;
  final File? backImage;
  final File? selfieImage;
  final File? panImage; // separate PAN card (needed when the chosen ID is not PAN)

  const DocumentUploadState({
    this.docType = IdentityDocType.aadhaar,
    this.frontImage,
    this.backImage,
    this.selfieImage,
    this.panImage,
  });

  /// Only the Aadhaar card has a back side to scan.
  bool get needsBackSide => docType == IdentityDocType.aadhaar;

  /// The backend only approves a KYC that has a PAN document.
  /// A PAN-type KYC already carries it; Aadhaar / Passport need a separate PAN card.
  bool get needsPanCard => docType != IdentityDocType.pan;

  DocumentUploadState copyWith({
    IdentityDocType? docType,
    File? frontImage,
    File? backImage,
    File? selfieImage,
    File? panImage,
    bool clearFrontImage = false,
    bool clearBackImage = false,
    bool clearSelfieImage = false,
    bool clearPanImage = false,
  }) {
    return DocumentUploadState(
      docType: docType ?? this.docType,
      frontImage: clearFrontImage ? null : (frontImage ?? this.frontImage),
      backImage: clearBackImage ? null : (backImage ?? this.backImage),
      selfieImage: clearSelfieImage ? null : (selfieImage ?? this.selfieImage),
      panImage: clearPanImage ? null : (panImage ?? this.panImage),
    );
  }
}