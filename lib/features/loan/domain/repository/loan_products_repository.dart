import '../entities/loan_product_entity.dart';

abstract class LoanProductsRepository {
  /// Active loan products (public endpoint).
  Future<List<LoanProductEntity>> fetchProducts();
}