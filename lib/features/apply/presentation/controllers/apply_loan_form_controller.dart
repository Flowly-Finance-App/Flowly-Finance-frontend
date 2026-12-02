import 'package:flowly_finance_app/features/apply/domain/entities/apply_loan_form_state.dart';
import 'package:flowly_finance_app/features/apply/domain/entities/loan_type.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ApplyLoanFormController extends Notifier<ApplyLoanFormState> {
  @override
  ApplyLoanFormState build() => const ApplyLoanFormState();

  /// Picking a type by hand (not from a backend product) clears product data.
  void updateLoanType(LoanType type) => state = state.copyWith(
        loanType: type,
        productName: '',
        productId: '',
        minAmount: 0,
        maxAmount: 0,
        minTenure: 0,
        maxTenure: 0,
        requiredDocuments: const <String>[],
        purpose: '',
        extraDetails: const <String, String>{},
        documents: const <String, String>{},
      );

  /// Used by Loan Types: pre-fills the product, amount, tenure and rate, and
  /// remembers the product's limits and required documents for later steps.
  void selectProduct({
    required LoanType type,
    required String productName,
    required double amount,
    required int tenureMonths,
    required double interestRate,
    String productId = '',
    double minAmount = 0,
    double maxAmount = 0,
    int minTenure = 0,
    int maxTenure = 0,
    List<String> requiredDocuments = const <String>[],
  }) {
    state = state.copyWith(
      loanType: type,
      productName: productName,
      productId: productId,
      loanAmount: amount,
      tenureMonths: tenureMonths,
      interestRate: interestRate,
      minAmount: minAmount,
      maxAmount: maxAmount,
      minTenure: minTenure,
      maxTenure: maxTenure,
      requiredDocuments: requiredDocuments,
      purpose: '',
      extraDetails: const <String, String>{},
      documents: const <String, String>{},
    );
  }

  void updatePersonalDetails({
    required String fullName,
    required String mobile,
    required String email,
    required String dob,
    required String panNumber,
  }) {
    state = state.copyWith(
      fullName: fullName,
      mobile: mobile,
      email: email,
      dob: dob,
      panNumber: panNumber,
    );
  }

  void updateEmploymentDetails({
    required String employmentType,
    required String monthlyIncome,
    required String companyName,
    required String workExperience,
  }) {
    state = state.copyWith(
      employmentType: employmentType,
      monthlyIncome: monthlyIncome,
      companyName: companyName,
      workExperience: workExperience,
    );
  }

  void updateLoanAmount(double amount) =>
      state = state.copyWith(loanAmount: amount);

  /// "Loan Details" step: amount, tenure, purpose and the type-specific answers.
  void updateLoanDetails({
    required double amount,
    required int tenureMonths,
    required String purpose,
    required Map<String, String> extraDetails,
  }) {
    state = state.copyWith(
      loanAmount: amount,
      tenureMonths: tenureMonths,
      purpose: purpose,
      extraDetails: extraDetails,
    );
  }

  void setDocument(String label, String path) {
    state = state.copyWith(documents: {...state.documents, label: path});
  }

  void removeDocument(String label) {
    final next = Map<String, String>.from(state.documents)..remove(label);
    state = state.copyWith(documents: next);
  }

  void updateAgreedToTerms(bool value) =>
      state = state.copyWith(agreedToTerms: value);

  void updateConsent(bool value) =>
      state = state.copyWith(consentToVerification: value);

  void reset() => state = const ApplyLoanFormState();
}