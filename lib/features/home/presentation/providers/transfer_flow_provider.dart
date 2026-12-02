import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/transfer_controller.dart';

export '../controllers/transfer_controller.dart' show TransferFlowState, TransferPhase;

/// The transfer being made right now (progress, result, receipt number).
final transferFlowProvider =
    NotifierProvider<TransferController, TransferFlowState>(TransferController.new);