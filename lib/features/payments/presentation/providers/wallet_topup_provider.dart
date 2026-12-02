import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/wallet_topup_controller.dart';

export '../controllers/wallet_topup_controller.dart'
    show TopUpFlowState, TopUpPhase;

/// State of the Add Money (Stripe top-up) flow.
final walletTopUpProvider =
    NotifierProvider<WalletTopUpController, TopUpFlowState>(
  WalletTopUpController.new,
);