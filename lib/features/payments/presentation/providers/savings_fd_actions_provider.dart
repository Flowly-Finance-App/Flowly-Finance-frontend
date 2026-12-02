import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/savings_fd_actions_controller.dart';

export '../controllers/savings_fd_actions_controller.dart'
    show SavingsFdActionResult;

/// `true` while an FD action (open FD, close FD...) is running.
final savingsFdActionsProvider =
    NotifierProvider<SavingsFdActionsController, bool>(
  SavingsFdActionsController.new,
);