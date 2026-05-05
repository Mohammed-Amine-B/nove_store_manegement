import 'product.dart';
import 'product_filters.dart';

abstract class ProductRepository {
  Future<List<Product>> getProducts({
    ProductFilters filters = const ProductFilters(),
  });

  Future<List<Product>> searchProducts(String query);

  Future<Product> getProductById(int productId);

  Future<Product> getProductDetailsData(int productId);

  Future<Product> createProduct(ProductInput input);

  Future<Product> updateProduct({
    required int productId,
    required ProductInput input,
  });

  Future<bool> canHardDeleteProduct(int productId);

  Future<bool> deleteProductIfSafe(int productId);

  Future<Product> deactivateProduct(int productId);
}

class ProductFailure implements Exception {
  const ProductFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
