import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repository/transfer_repository_impl.dart';
import '../../domain/entities/transfer_entities.dart';

/// Transfer limits (GET /transfers/config).
final transferConfigProvider = FutureProvider.autoDispose<TransferConfigEntity>((ref) {
  return ref.watch(transferRepositoryProvider).fetchConfig();
});

/// The customer's transfers (GET /transfers/history), newest first.
final transferHistoryProvider =
    FutureProvider.autoDispose<List<TransferRecordEntity>>((ref) async {
  final records = await ref.watch(transferRepositoryProvider).fetchHistory();
  final sorted = [...records]..sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
  return sorted;
});