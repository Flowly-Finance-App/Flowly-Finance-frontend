import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/loan_product_entity.dart';
import '../controllers/loan_products_controller.dart';

final loanProductsProvider =
    AsyncNotifierProvider<LoanProductsController, List<LoanProductEntity>>(
  LoanProductsController.new,
);