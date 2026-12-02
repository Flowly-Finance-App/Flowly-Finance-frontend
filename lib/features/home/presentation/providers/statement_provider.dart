import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasource/statement_remote_datasource.dart';
import '../../domain/entities/statement_entity.dart';

/// The customer's statements (GET /statements/my-statements), newest first.
final statementsProvider =
    FutureProvider.autoDispose<List<StatementEntity>>((ref) async {
  final list = await ref.watch(statementRemoteDataSourceProvider).fetchMy();
  final sorted = [...list]..sort((a, b) {
      final aKey = (a.year ?? 0) * 100 + (a.month ?? 0);
      final bKey = (b.year ?? 0) * 100 + (b.month ?? 0);
      if (aKey != bKey) return bKey.compareTo(aKey);
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
  return sorted;
});