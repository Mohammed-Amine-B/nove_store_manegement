import '../../domain/product.dart';

sealed class ProductState {
  const ProductState();
}

class ProductInitial extends ProductState {
  const ProductInitial();
}

class ProductLoading extends ProductState {
  const ProductLoading();
}

class ProductLoaded extends ProductState {
  const ProductLoaded({required this.products, this.message});

  final List<Product> products;
  final String? message;
}

class ProductError extends ProductState {
  const ProductError({required this.message, this.products = const []});

  final String message;
  final List<Product> products;
}
