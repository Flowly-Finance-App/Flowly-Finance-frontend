import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/more_actions_controller.dart';

export '../controllers/more_actions_controller.dart' show MoreActionResult;

/// `true` while a More page action (save profile, upload photo, send ticket
/// or reply) is running.
final moreActionsProvider = NotifierProvider<MoreActionsController, bool>(
  MoreActionsController.new,
);