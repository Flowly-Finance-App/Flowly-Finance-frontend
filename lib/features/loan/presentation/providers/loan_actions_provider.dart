import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/loan_actions_controller.dart';

export '../controllers/loan_actions_controller.dart' show LoanActionResult;

/// `true` while a loan action (pay EMI, e-sign, upload...) is running.
final loanActionsProvider = NotifierProvider<LoanActionsController, bool>(
  LoanActionsController.new,
);