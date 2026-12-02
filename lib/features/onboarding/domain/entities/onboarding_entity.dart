class OnboardingState {
  final String fullName;
  final String email;
  final String phone;
  final String password;
  final String otp;
  final String dob;
  final String gender;
  final String address;
  final String idType;
  final String idNumber;
  final String panNumber;
  final String documentUrl;
  final String mpin;

  const OnboardingState({
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.password = '',
    this.otp = '',
    this.dob = '',
    this.gender = '',
    this.address = '',
    this.idType = '',
    this.idNumber = '',
    this.panNumber = '',
    this.documentUrl = '',
    this.mpin = '',
  });

  OnboardingState copyWith({
    String? fullName,
    String? email,
    String? phone,
    String? password,
    String? otp,
    String? dob,
    String? gender,
    String? address,
    String? idType,
    String? idNumber,
    String? panNumber,
    String? documentUrl,
    String? mpin,
  }) {
    return OnboardingState(
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      password: password ?? this.password,
      otp: otp ?? this.otp,
      dob: dob ?? this.dob,
      gender: gender ?? this.gender,
      address: address ?? this.address,
      idType: idType ?? this.idType,
      idNumber: idNumber ?? this.idNumber,
      panNumber: panNumber ?? this.panNumber,
      documentUrl: documentUrl ?? this.documentUrl,
      mpin: mpin ?? this.mpin,
    );
  }

  Map<String, dynamic> toRegisterJson() {
    return {
      'fullName': fullName.trim(),
      'name': fullName.trim(),
      'email': email.trim().toLowerCase(),
      'phone': phone.trim(),
      'mobile': phone.trim(),
      if (password.isNotEmpty) 'password': password,
      if (mpin.isNotEmpty) 'mpin': mpin.trim(),
      'otp': otp.trim(),
    };
  }

  Map<String, dynamic> toKycJson() {
    return {
      'dob': dob,
      'gender': gender,
      'address': address,
      'idType': idType,
      'idNumber': idNumber,
      if (panNumber.isNotEmpty) 'panNumber': panNumber,
      'documentUrl': documentUrl,
    };
  }
}

typedef OnboardingEntity = OnboardingState;
