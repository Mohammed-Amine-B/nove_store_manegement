import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/product.dart';
import '../../domain/product_filters.dart';
import '../../domain/product_repository.dart';
import 'product_state.dart';

class ProductCubit extends Cubit<ProductState> {
  ProductCubit({required ProductRepository repository})
    : _repository = repository,
      super(const ProductInitial());

  final ProductRepository _repository;
  ProductFilters _filters = const ProductFilters();

  Future<void> loadProducts({ProductFilters? filters}) async {
    if (filters != null) {
      _filters = filters;
    }
    emit(const ProductLoading());
    await _loadWithFilters(_filters);
  }

  Future<void> searchProducts(String query) {
    return loadProducts(
      filters: ProductFilters(nameQuery: query, barcodeQuery: query),
    );
  }

  Future<void> createProduct(ProductInput input) async {
    await _runMutation(
      action: () async {
        await _repository.createProduct(input);
      },
      successMessage: 'Product created.',
    );
  }

  Future<void> updateProduct({
    required int productId,
    required ProductInput input,
  }) async {
    await _runMutation(
      action: () async {
        await _repository.updateProduct(productId: productId, input: input);
      },
      successMessage: 'Product updated.',
    );
  }

  Future<void> deleteProduct(int productId) async {
    await _runMutation(
      action: () async {
        final deleted = await _repository.deleteProductIfSafe(productId);
        if (!deleted) {
          throw const ProductFailure(
            'Product has sales history and cannot be deleted.',
          );
        }
      },
      successMessage: 'Product deleted.',
    );
  }

  Future<void> deactivateProduct(int productId) async {
    await _runMutation(
      action: () async {
        await _repository.deactivateProduct(productId);
      },
      successMessage: 'Product deactivated.',
    );
  }

  Future<bool> canHardDeleteProduct(int productId) {
    return _repository.canHardDeleteProduct(productId);
  }

  Future<void> _loadWithFilters(
    ProductFilters filters, {
    String? message,
  }) async {
    try {
      final products = await _repository.getProducts(filters: filters);
      emit(ProductLoaded(products: products, message: message));
    } on ProductFailure catch (error) {
      emit(ProductError(message: error.message));
    } catch (_) {
      emit(const ProductError(message: 'Could not load products.'));
    }
  }

  Future<void> _runMutation({
    required Future<void> Function() action,
    required String successMessage,
  }) async {
    final previousProducts = switch (state) {
      ProductLoaded(:final products) => products,
      ProductError(:final products) => products,
      _ => const <Product>[],
    };

    try {
      await action();
      await _loadWithFilters(_filters, message: successMessage);
    } on ProductFailure catch (error) {
      emit(ProductError(message: error.message, products: previousProducts));
    } catch (_) {
      emit(
        ProductError(
          message: 'Product operation failed.',
          products: previousProducts,
        ),
      );
    }
  }
}
