
import 'package:flowly_finance_app/core/utils/api_error.dart';
import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../loan/domain/repository/loan_management_repository.dart';
import '../../domain/entities/topup_entities.dart';
import '../datasource/emi_card_remote_datasource.dart';
import '../repository/wallet_topup_repository_impl.dart';
import 'stripe_payment_service.dart';

class EmiCardPaymentService {
  final Ref _ref;

  EmiCardPaymentService(this._ref);

  Future<LoanRepaymentOutcome> payInstallment({
    required String loanId,
    required int installmentNo,
  }) async {
    final remote = _ref.read(emiCardRemoteDataSourceProvider);

    return _payByCard(
      start: () => remote.initiate(
        loanId: loanId,
        installmentNo: installmentNo,
      ),
      confirm: (transactionId, amountDue) => remote.confirm(
        loanId: loanId,
        installmentNo: installmentNo,
        transactionId: transactionId,
      ),
      fallbackMessage: 'EMI #$installmentNo paid successfully.',
      isForeclosure: false,
    );
  }

  Future<LoanRepaymentOutcome> payAllDues({
    required String loanId,
    required double amount,
  }) async {
    if (amount <= 0) {
      throw const TopUpPaymentException('Invalid loan repayment amount.');
    }

    final remote = _ref.read(emiCardRemoteDataSourceProvider);

    return _payByCard(
      start: () => remote.initiateAll(loanId),
      confirm: (transactionId, amountDue) => remote.confirmAll(
        loanId: loanId,
        amount: amountDue > 0 ? amountDue : amount,
        transactionId: transactionId,
      ),
      fallbackAmount: amount,
      fallbackMessage: 'All remaining EMIs paid successfully.',
      isForeclosure: true,
    );
  }

  Future<LoanRepaymentOutcome> _payByCard({
    required Future<Map<String, dynamic>> Function() start,
    required Future<Map<String, dynamic>> Function(
      String transactionId,
      double amountDue,
    ) confirm,
    required String fallbackMessage,
    double fallbackAmount = 0,
    required bool isForeclosure,
  }) async {
    final startData = await start();
    final intent = TopUpIntentEntity.fromJson(startData);

    if (intent.clientSecret.isEmpty) {
      throw const TopUpPaymentException(
        'The server did not return a card payment session. Please try again.',
      );
    }

    final transactionId = intent.paymentIntentId.isNotEmpty
        ? intent.paymentIntentId
        : TopUpIntentEntity.paymentIntentIdFromSecret(intent.clientSecret);

    if (transactionId.isEmpty) {
      throw const TopUpPaymentException(
        'The server did not return a valid payment transaction ID.',
      );
    }

    final initiatedReceipt = toStr(startData['receiptNumber']);
    final initiatedAmount = toDouble(startData['amountDue'], fallbackAmount);

    var fallbackKey = '';

    if (StripePaymentService.resolveKey(
      fromBackend: intent.publishableKey,
    ).isEmpty) {
      try {
        fallbackKey = await _ref
            .read(walletTopUpRepositoryProvider)
            .fetchPublishableKey();
      } catch (_) {
        // Stripe service will report a missing publishable key.
      }
    }

    final result = await _ref.read(stripePaymentServiceProvider).pay(
          intent: intent,
          fallbackPublishableKey: fallbackKey,
        );

    if (result == TopUpSheetResult.cancelled) {
      throw const TopUpPaymentException(
        'Payment cancelled. You were not charged.',
      );
    }

    try {
      final confirmData = await confirm(transactionId, initiatedAmount);
      final receiptMap = asMap(confirmData['receipt']);
      final paymentMap = asMap(confirmData['payment']);
      final loanMap = asMap(confirmData['loan']);
      final methodMap = asMap(
        receiptMap['paymentMethod'] ?? paymentMap['paymentMethod'],
      );

      final receiptNo = toStr(
        pickFirst(receiptMap, const ['receiptNumber']) ??
            pickFirst(paymentMap, const ['receiptNumber']) ??
            initiatedReceipt,
      );
      final paidAmount = toDouble(
        pickFirst(receiptMap, const ['amount']) ??
            pickFirst(paymentMap, const ['amount']),
        initiatedAmount,
      );
      final status = toStr(loanMap['status']).toLowerCase();

      return LoanRepaymentOutcome(
        message: toStr(confirmData['message'], fallbackMessage),
        receiptNumber: receiptNo.isNotEmpty ? receiptNo : transactionId,
        transactionId: transactionId,
        amountPaid: paidAmount,
        paymentMethod: 'Card (Stripe)',
        cardBrand: toStr(methodMap['brand']),
        cardLast4: toStr(methodMap['last4']),
        loanClosed: isForeclosure || status == 'closed',
      );
    } catch (e) {
      throw TopUpPaymentException(
        'Your card payment went through, but the EMI could not be updated yet '
        '(${apiErrorMessage(e)}). Refresh your payment history. '
        'If it still shows as unpaid, contact support. Do not pay again.',
      );
    }
  }
}

final emiCardPaymentServiceProvider =
    Provider<EmiCardPaymentService>((ref) {
  return EmiCardPaymentService(ref);
});
