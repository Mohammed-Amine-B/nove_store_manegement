import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/features/products/domain/product.dart';
import 'package:nove_store_manegement/features/products/domain/product_filters.dart';
import 'package:nove_store_manegement/features/products/domain/product_repository.dart';
import 'package:nove_store_manegement/features/products/presentation/cubit/product_cubit.dart';
import 'package:nove_store_manegement/features/products/presentation/cubit/product_state.dart';

void main() {
  test('loads products', () async {
    final repository = _FakeProductRepository([_product(id: 1, name: 'Bread')]);
    final cubit = ProductCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadProducts();

    final state = cubit.state;
    expect(state, isA<ProductLoaded>());
    expect((state as ProductLoaded).products.single.name, 'Bread');
  });

  test('emits readable error when delete is blocked', () async {
    final repository = _FakeProductRepository(
      [_product(id: 1, name: 'Milk Pack')],
      blockedDeleteIds: {1},
    );
    final cubit = ProductCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadProducts();
    await cubit.deleteProduct(1);

    final state = cubit.state;
    expect(state, isA<ProductError>());
    expect(
      (state as ProductError).message,
      'Product has sales history and cannot be deleted.',
    );
    expect(state.products.single.name, 'Milk Pack');
  });

  test('deactivates product and reloads list', () async {
    final repository = _FakeProductRepository([
      _product(id: 1, name: 'Milk Pack'),
    ]);
    final cubit = ProductCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadProducts();
    await cubit.deactivateProduct(1);

    final state = cubit.state;
    expect(state, isA<ProductLoaded>());
    expect((state as ProductLoaded).message, 'Product deactivated.');
    expect(state.products.single.isActive, isFalse);
  });
}

Product _product({
  required int id,
  required String name,
  bool isActive = true,
}) {
  return Product(
    id: id,
    name: name,
    categoryId: 1,
    categoryName: 'Bakery',
    sellingPriceMinor: 1500,
    quantity: 12,
    isActive: isActive,
    createdAtMs: 1,
    updatedAtMs: 1,
    stockStatus: ProductStockStatus.inStock,
  );
}

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository(this.products, {this.blockedDeleteIds = const {}});

  final List<Product> products;
  final Set<int> blockedDeleteIds;

  @override
  Future<bool> canHardDeleteProduct(int productId) async {
    return !blockedDeleteIds.contains(productId);
  }

  @override
  Future<Product> createProduct(ProductInput input) {
    throw UnimplementedError();
  }

  @override
  Future<Product> deactivateProduct(int productId) async {
    final index = products.indexWhere((product) => product.id == productId);
    final product = products[index];
    final deactivated = _product(
      id: product.id,
      name: product.name,
      isActive: false,
    );
    products[index] = deactivated;
    return deactivated;
  }

  @override
  Future<bool> deleteProductIfSafe(int productId) async {
    if (!await canHardDeleteProduct(productId)) {
      return false;
    }
    products.removeWhere((product) => product.id == productId);
    return true;
  }

  @override
  Future<Product> getProductById(int productId) async {
    return products.firstWhere((product) => product.id == productId);
  }

  @override
  Future<Product> getProductDetailsData(int productId) {
    return getProductById(productId);
  }

  @override
  Future<List<Product>> getProducts({
    ProductFilters filters = const ProductFilters(),
  }) async {
    return products;
  }

  @override
  Future<List<Product>> searchProducts(String query) async {
    return products
        .where(
          (product) => product.name.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
  }

  @override
  Future<Product> updateProduct({
    required int productId,
    required ProductInput input,
  }) {
    throw UnimplementedError();
  }
}
