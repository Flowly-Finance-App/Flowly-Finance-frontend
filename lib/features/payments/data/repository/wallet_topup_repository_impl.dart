import 'package:flowly_finance_app/core/utils/json_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/topup_entities.dart';
import '../../domain/repository/wallet_topup_repository.dart';
import '../datasource/wallet_topup_remote_datasource.dart';

class WalletTopUpRepositoryImpl implements WalletTopUpRepository {
  final WalletTopUpRemoteDataSource _remote;
  WalletTopUpRepositoryImpl(this._remote);

  @override
  Future<TopUpIntentEntity> createIntent({required double amount}) async {
    final intent = TopUpIntentEntity.fromJson(await _remote.createIntent(amount: amount));
    if (intent.clientSecret.isEmpty) {
      throw Exception(
        'The server did not return a payment session. Please try again.',
      );
    }
    return intent;
  }

  @override
  Future<TopUpStatusEntity> fetchStatus(String paymentIntentId) async =>
      TopUpStatusEntity.fromJson(await _remote.fetchStatus(paymentIntentId));

  @override
  Future<String> fetchPublishableKey() async {
    final config = await _remote.fetchConfig();
    final lookup = <String, dynamic>{...config};
    for (final value in config.values) {
      if (value is Map) {
        asMap(value).forEach((k, v) => lookup.putIfAbsent(k, () => v));
      }
    }
    return toStr(pickFirst(
      lookup,
      const [
        'publishableKey', 'publishable_key', 'stripePublishableKey',
        'stripe_publishable_key', 'stripePublicKey', 'stripeKey', 'publicKey',
      ],
    ));
  }
}

final walletTopUpRepositoryProvider = Provider<WalletTopUpRepository>((ref) {
  return WalletTopUpRepositoryImpl(ref.watch(walletTopUpRemoteDataSourceProvider));
});