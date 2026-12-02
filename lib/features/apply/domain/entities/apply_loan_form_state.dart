import 'loan_type.dart';
import 'loan_type_form_spec.dart';

class ApplyLoanFormState {
  final LoanType loanType;

  /// Exact backend product name when the customer picked a product from
  /// Loan Types. Empty when the type was chosen some other way.
  final String productName;
  final String productId;

  /// Limits of the chosen product (0 = backend did not say).
  final double minAmount;
  final double maxAmount;
  final int minTenure;
  final int maxTenure;

  /// Documents the chosen product asks for (empty = use the default list).
  final List<String> requiredDocuments;

  final String fullName;
  final String mobile;
  final String email;
  final String dob;
  final String panNumber;
  final String employmentType;
  final String monthlyIncome;
  final String companyName;
  final String workExperience;
  final double loanAmount;
  final int tenureMonths;
  final double interestRate;

  /// "Loan Details" step.
  final String purpose;
  final Map<String, String> extraDetails;

  /// Document label -> local file path.
  final Map<String, String> documents;

  final bool agreedToTerms;
  final bool consentToVerification;

  const ApplyLoanFormState({
    this.loanType = LoanType.personal,
    this.productName = '',
    this.productId = '',
    this.minAmount = 0,
    this.maxAmount = 0,
    this.minTenure = 0,
    this.maxTenure = 0,
    this.requiredDocuments = const <String>[],
    this.fullName = '',
    this.mobile = '',
    this.email = '',
    this.dob = '',
    this.panNumber = '',
    this.employmentType = '',
    this.monthlyIncome = '',
    this.companyName = '',
    this.workExperience = '',
    this.loanAmount = 200000,
    this.tenureMonths = 24,
    this.interestRate = 11.99,
    this.purpose = '',
    this.extraDetails = const <String, String>{},
    this.documents = const <String, String>{},
    this.agreedToTerms = false,
    this.consentToVerification = false,
  });

  double get estimatedEmi {
    final p = loanAmount;
    final r = interestRate / 12 / 100;
    final n = tenureMonths;
    if (p <= 0 || r <= 0 || n <= 0) return 0;
    final factor = _pow(1 + r, n);
    return (p * r * factor) / (factor - 1);
  }

  static double _pow(double base, int exponent) {
    double result = 1;
    for (var i = 0; i < exponent; i++) {
      result *= base;
    }
    return result;
  }

  // ---------- limits used by the Loan Details step ----------

  double get limitMinAmount => minAmount > 0 ? minAmount : 10000;

  double get limitMaxAmount {
    final hi = maxAmount > 0 ? maxAmount : 1000000.0;
    return hi > limitMinAmount ? hi : limitMinAmount;
  }

  int get limitMinTenure {
    if (minTenure > 0 && minTenure < maxTenure) return minTenure;
    if (maxTenure > 0) return maxTenure >= 6 ? 6 : 1;
    return 6;
  }

  int get limitMaxTenure {
    final hi = maxTenure > 0 ? maxTenure : 60;
    return hi > limitMinTenure ? hi : limitMinTenure;
  }

  // ---------- documents ----------

  List<String> get effectiveRequiredDocuments =>
      requiredDocuments.isNotEmpty ? requiredDocuments : kDefaultRequiredDocuments;

  List<String> get missingDocuments => effectiveRequiredDocuments
      .where((label) => (documents[label] ?? '').isEmpty)
      .toList();

  bool get hasAllRequiredDocuments => missingDocuments.isEmpty;

  // ---------- submit payload ----------

  /// Date of birth as yyyy-MM-dd (the screen stores dd/MM/yyyy).
  String get dobIso {
    final parts = dob.split('/');
    if (parts.length != 3) return dob;
    final d = parts[0].padLeft(2, '0');
    final m = parts[1].padLeft(2, '0');
    return '${parts[2]}-$m-$d';
  }

  /// Text fields of the multipart POST /loans/apply request. Empty values are
  /// left out. The customer's identity comes from the login token, so only the
  /// application data is sent.
  Map<String, String> toFields() {
    final fields = <String, String>{};
    void put(String key, String value) {
      if (value.trim().isNotEmpty) fields[key] = value.trim();
    }

    put('productName', productName.isNotEmpty ? productName : loanType.label);
    put('productId', productId);
    put('loanProductId', productId);
    put('loanType', loanType.name);
    put('requestedAmount', loanAmount.round().toString());
    put('tenureMonths', tenureMonths.toString());
    put('purpose', purpose.isNotEmpty ? purpose : loanType.label);

    put('fullName', fullName);
    put('mobile', mobile);
    put('email', email);
    put('dob', dobIso);
    put('dateOfBirth', dobIso);
    put('panNumber', panNumber);

    put('employmentType', employmentType);
    put('monthlyIncome', monthlyIncome);
    put('companyName', companyName);
    put('workExperience', workExperience);

    extraDetails.forEach(put);

    fields['consent'] = 'true';
    fields['declarationAccepted'] = 'true';
    return fields;
  }

  /// Kept for older callers: the small JSON body the app used to send.
  Map<String, dynamic> toJson() {
    return {
      'productName': productName.isNotEmpty ? productName : loanType.label,
      'requestedAmount': loanAmount,
      'tenureMonths': tenureMonths,
      'purpose': purpose.isNotEmpty ? purpose : loanType.label,
    };
  }

  ApplyLoanFormState copyWith({
    LoanType? loanType,
    String? productName,
    String? productId,
    double? minAmount,
    double? maxAmount,
    int? minTenure,
    int? maxTenure,
    List<String>? requiredDocuments,
    String? fullName,
    String? mobile,
    String? email,
    String? dob,
    String? panNumber,
    String? employmentType,
    String? monthlyIncome,
    String? companyName,
    String? workExperience,
    double? loanAmount,
    int? tenureMonths,
    double? interestRate,
    String? purpose,
    Map<String, String>? extraDetails,
    Map<String, String>? documents,
    bool? agreedToTerms,
    bool? consentToVerification,
  }) {
    return ApplyLoanFormState(
      loanType: loanType ?? this.loanType,
      productName: productName ?? this.productName,
      productId: productId ?? this.productId,
      minAmount: minAmount ?? this.minAmount,
      maxAmount: maxAmount ?? this.maxAmount,
      minTenure: minTenure ?? this.minTenure,
      maxTenure: maxTenure ?? this.maxTenure,
      requiredDocuments: requiredDocuments ?? this.requiredDocuments,
      fullName: fullName ?? this.fullName,
      mobile: mobile ?? this.mobile,
      email: email ?? this.email,
      dob: dob ?? this.dob,
      panNumber: panNumber ?? this.panNumber,
      employmentType: employmentType ?? this.employmentType,
      monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      companyName: companyName ?? this.companyName,
      workExperience: workExperience ?? this.workExperience,
      loanAmount: loanAmount ?? this.loanAmount,
      tenureMonths: tenureMonths ?? this.tenureMonths,
      interestRate: interestRate ?? this.interestRate,
      purpose: purpose ?? this.purpose,
      extraDetails: extraDetails ?? this.extraDetails,
      documents: documents ?? this.documents,
      agreedToTerms: agreedToTerms ?? this.agreedToTerms,
      consentToVerification: consentToVerification ?? this.consentToVerification,
    );
  }
}