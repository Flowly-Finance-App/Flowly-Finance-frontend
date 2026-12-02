import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/loan_product_entity.dart';
import '../../domain/repository/loan_products_repository.dart';
import '../datasource/loan_products_remote_datasource.dart';

class LoanProductsRepositoryImpl implements LoanProductsRepository {
  final LoanProductsRemoteDataSource _remote;
  LoanProductsRepositoryImpl(this._remote);

  @override
  Future<List<LoanProductEntity>> fetchProducts() async {
    final raw = await _remote.fetchProducts();
    return raw.map(LoanProductEntity.fromJson).toList();
  }
}

final loanProductsRepositoryProvider = Provider<LoanProductsRepository>((ref) {
  return LoanProductsRepositoryImpl(ref.watch(loanProductsRemoteDataSourceProvider));
});