import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../apply/presentation/providers/apply_loan_form_provider.dart';
import '../../../apply/presentation/screens/personal_details_apply_screen.dart';
import '../../domain/entities/loan_product_entity.dart';

/// Starts the existing Apply Loan flow with this product already chosen.
///
/// The form is reset, the product (type, name, amount, tenure, rate) is stored
/// in [applyLoanFormProvider], and the customer continues at "Personal Details"
/// - the "Select Loan Type" step is skipped because the type is already known.
void startLoanApplication(
  BuildContext context,
  WidgetRef ref,
  LoanProductEntity product, {
  double? amount,
  int? tenureMonths,
  double? interestRate,
}) {
  final form = ref.read(applyLoanFormProvider.notifier);
  form.reset();
  form.selectProduct(
    type: product.loanType,
    productName: product.name,
    amount: amount ?? product.suggestedAmount,
    tenureMonths: tenureMonths ?? product.suggestedTenure,
    interestRate: interestRate ?? product.suggestedRate,
    productId: product.id,
    minAmount: product.minAmount,
    maxAmount: product.maxAmount,
    minTenure: product.effectiveMinTenure,
    maxTenure: product.maxTenure,
    requiredDocuments: product.requiredDocuments,
  );

  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const PersonalDetailsApplyScreen()),
  );
}