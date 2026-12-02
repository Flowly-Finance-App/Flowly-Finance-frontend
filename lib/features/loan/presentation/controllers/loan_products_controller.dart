import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../apply/domain/entities/loan_type.dart';
import '../../data/repository/loan_products_repository_impl.dart';
import '../../domain/entities/loan_product_entity.dart';

/// The loan types shown in the customer app.
class LoanProductsController extends AsyncNotifier<List<LoanProductEntity>> {
  static const _shown = [
    LoanType.personal,
    LoanType.vehicle,
    LoanType.business,
    LoanType.education,
    LoanType.emergency,
  ];

  @override
  FutureOr<List<LoanProductEntity>> build() => _load();

  Future<List<LoanProductEntity>> _load() async {
    final all = await ref.read(loanProductsRepositoryProvider).fetchProducts();
    final products = all
        .where((p) => p.isActive && p.type != null && _shown.contains(p.type))
        .toList();
    products.sort(
      (a, b) => _shown.indexOf(a.loanType).compareTo(_shown.indexOf(b.loanType)),
    );
    return products;
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(_load);
  }
}