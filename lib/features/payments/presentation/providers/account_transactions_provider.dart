import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../home/data/datasource/dashboard_remote_datasource.dart';
import '../../../home/domain/entities/dashboard_entity.dart';
import '../../../home/presentation/providers/dashboard_provider.dart';

/// The loaded pages of the customer's account transactions.
class AccountTransactions {
  final List<RecentActivityItemEntity> items;
  final int page;
  final bool hasMore;

  /// True while the next page is being fetched.
  final bool loadingMore;

  const AccountTransactions({
    required this.items,
    required this.page,
    required this.hasMore,
    this.loadingMore = false,
  });

  AccountTransactions copyWith({
    List<RecentActivityItemEntity>? items,
    int? page,
    bool? hasMore,
    bool? loadingMore,
  }) {
    return AccountTransactions(
      items: items ?? this.items,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
    );
  }
}

/// Full account transaction history, loaded page by page from
/// GET /customer/dashboard/recent-transactions?page=&limit=
///
/// It re-loads by itself whenever the account balance changes (Add Money,
/// EMI from balance...), so the list is never stale.
class AccountTransactionsController extends AsyncNotifier<AccountTransactions> {
  static const int pageSize = 10;

  @override
  Future<AccountTransactions> build() {
    ref.watch(dashboardProvider.select((s) => s.value?.accountBalance));
    return _load(1);
  }

  Future<AccountTransactions> _load(int page) async {
    final raw = await ref
        .read(dashboardRemoteDataSourceProvider)
        .fetchRecentTransactions(page: page, limit: pageSize);
    final items = raw.map(RecentActivityItemEntity.fromJson).toList();
    return AccountTransactions(
      items: items,
      page: page,
      hasMore: raw.length >= pageSize,
    );
  }

  String _key(RecentActivityItemEntity e) => e.id.isNotEmpty
      ? e.id
      : '${e.receiptNumber}|${e.date}|${e.amount}|${e.title}';

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final next = await _load(current.page + 1);
      final seen = current.items.map(_key).toSet();
      final fresh = next.items.where((e) => !seen.contains(_key(e))).toList();
      state = AsyncData(AccountTransactions(
        items: [...current.items, ...fresh],
        page: next.page,
        // A page with nothing new means the server has no more to give.
        hasMore: next.hasMore && fresh.isNotEmpty,
      ));
    } catch (_) {
      // Keep what is already shown; the customer can tap "Load more" again.
      state = AsyncData(current.copyWith(loadingMore: false));
    }
  }
}

final accountTransactionsProvider =
    AsyncNotifierProvider<AccountTransactionsController, AccountTransactions>(
  AccountTransactionsController.new,
);