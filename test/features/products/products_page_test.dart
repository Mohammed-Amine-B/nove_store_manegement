import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/features/categories/domain/category.dart';
import 'package:nove_store_manegement/features/categories/domain/category_repository.dart';
import 'package:nove_store_manegement/features/products/domain/product.dart';
import 'package:nove_store_manegement/features/products/domain/product_filters.dart';
import 'package:nove_store_manegement/features/products/domain/product_repository.dart';
import 'package:nove_store_manegement/features/products/presentation/cubit/product_cubit.dart';
import 'package:nove_store_manegement/features/products/presentation/products_page.dart';

void main() {
  testWidgets('shows readable validation for empty name and invalid price', (
    tester,
  ) async {
    await tester.pumpProductsPage(_FakeProductRepository());

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();
    expect(find.text('Product name is required.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Coca Cola 1L'),
      'Milk Pack',
    );
    await tester.enterText(find.widgetWithText(TextField, '0 DA').at(1), 'bad');
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(
      find.text('Selling price must be a whole DA amount.'),
      findsOneWidget,
    );
  });

  testWidgets('rejects decimal product price input', (tester) async {
    await tester.pumpProductsPage(_FakeProductRepository());

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Coca Cola 1L'),
      'Milk Pack',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '0 DA').at(1),
      '12.5',
    );
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(
      find.text('Selling price must be a whole DA amount.'),
      findsOneWidget,
    );
  });

  testWidgets('creates product and refreshes visible list', (tester) async {
    final repository = _FakeProductRepository();
    await tester.pumpProductsPage(repository);

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Coca Cola 1L'),
      '  Bread  ',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '0000000000000'),
      '   ',
    );
    await tester.enterText(find.widgetWithText(TextField, '0 DA').at(1), '200');
    await tester.enterText(find.widgetWithText(TextField, '0'), '12');
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('200 DA'), findsOneWidget);
    expect(repository.products.single.name, 'Bread');
    expect(repository.products.single.sellingPriceMinor, 200);
    expect(repository.products.single.barcode, isNull);
  });

  testWidgets('sell action remains a clear mock message', (tester) async {
    await tester.pumpProductsPage(
      _FakeProductRepository([_product(id: 1, name: 'Bread')]),
    );

    await tester.tap(find.byIcon(Icons.point_of_sale).first);
    await tester.pumpAndSettle();

    expect(find.text('Sales feature is not implemented yet.'), findsOneWidget);
  });

  testWidgets('product with history shows deactivate flow', (tester) async {
    final repository = _FakeProductRepository(
      [_product(id: 1, name: 'Milk Pack')],
      {1},
    );
    await tester.pumpProductsPage(repository);

    await tester.tap(find.byIcon(Icons.block).first);
    await tester.pumpAndSettle();
    expect(find.text('Deactivate Product?'), findsOneWidget);

    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();

    expect(repository.products.single.isActive, isFalse);
    expect(find.text('INACTIVE'), findsOneWidget);
  });

  testWidgets('details dialog uses placeholder sales history copy', (
    tester,
  ) async {
    await tester.pumpProductsPage(
      _FakeProductRepository([_product(id: 1, name: 'Coca Cola 1L')]),
    );

    await tester.tap(find.byIcon(Icons.visibility_outlined).first);
    await tester.pumpAndSettle();

    expect(find.text('Product Details'), findsOneWidget);
    expect(
      find.text(
        'Sales summary and recent activity will be available after the Sales module is implemented.',
      ),
      findsOneWidget,
    );
  });
}

extension on WidgetTester {
  Future<void> pumpProductsPage(
    _FakeProductRepository productRepository,
  ) async {
    view.physicalSize = const Size(2400, 1100);
    view.devicePixelRatio = 1;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);

    await pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider(
            create: (_) =>
                ProductCubit(repository: productRepository)..loadProducts(),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ProductsPage(
                categoryRepository: _FakeCategoryRepository(),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpAndSettle();
  }
}

Category _category({required int id, required String name}) {
  return Category(
    id: id,
    name: name,
    createdAtMs: 1,
    updatedAtMs: 1,
    productsCount: 0,
  );
}

Product _product({
  required int id,
  required String name,
  String? barcode,
  bool isActive = true,
  int purchasePriceMinor = 12,
  int sellingPriceMinor = 15,
  int quantity = 12,
}) {
  return Product(
    id: id,
    name: name,
    categoryId: 1,
    categoryName: 'Bakery',
    barcode: barcode,
    purchasePriceMinor: purchasePriceMinor,
    sellingPriceMinor: sellingPriceMinor,
    quantity: quantity,
    isActive: isActive,
    createdAtMs: 1,
    updatedAtMs: 1,
    stockStatus: ProductStockStatus.inStock,
  );
}

class _FakeCategoryRepository implements CategoryRepository {
  final _categories = [_category(id: 1, name: 'Bakery')];

  @override
  Future<bool> canDeleteCategory(int categoryId) async => false;

  @override
  Future<Category> createCategory(CategoryInput input) {
    throw UnimplementedError();
  }

  @override
  Future<bool> deleteCategoryIfUnused(int categoryId) async => false;

  @override
  Future<List<Category>> getCategories() async => _categories;

  @override
  Future<int> getProductsCountForCategory(int categoryId) async => 1;

  @override
  Future<List<Category>> searchCategories(String query) async => _categories;

  @override
  Future<Category> updateCategory({
    required int categoryId,
    required CategoryInput input,
  }) {
    throw UnimplementedError();
  }
}

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository([List<Product>? products, Set<int>? blockedDeleteIds])
    : products = [...?products],
      blockedDeleteIds = blockedDeleteIds ?? const {};

  final List<Product> products;
  final Set<int> blockedDeleteIds;
  int _nextId = 1;

  @override
  Future<bool> canHardDeleteProduct(int productId) async {
    return !blockedDeleteIds.contains(productId);
  }

  @override
  Future<Product> createProduct(ProductInput input) async {
    final name = input.trimmedName;
    if (name.isEmpty) throw const ProductFailure('Product name is required.');
    final barcode = input.normalizedBarcode;
    if (barcode != null &&
        products.any((product) => product.barcode == barcode)) {
      throw const ProductFailure('Product barcode already exists.');
    }
    final product = _product(
      id: _nextId++,
      name: name,
      barcode: barcode,
      isActive: input.isActive,
      purchasePriceMinor: input.purchasePriceMinor ?? 0,
      sellingPriceMinor: input.sellingPriceMinor,
      quantity: input.quantity,
    );
    products.add(product);
    return product;
  }

  @override
  Future<Product> deactivateProduct(int productId) async {
    final index = products.indexWhere((product) => product.id == productId);
    final product = products[index];
    final deactivated = _product(
      id: product.id,
      name: product.name,
      barcode: product.barcode,
      isActive: false,
      purchasePriceMinor: product.purchasePriceMinor ?? 0,
      sellingPriceMinor: product.sellingPriceMinor,
      quantity: product.quantity,
    );
    products[index] = deactivated;
    return deactivated;
  }

  @override
  Future<bool> deleteProductIfSafe(int productId) async {
    if (!await canHardDeleteProduct(productId)) return false;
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
  Future<List<Product>> searchProducts(String query) async => products;

  @override
  Future<Product> updateProduct({
    required int productId,
    required ProductInput input,
  }) async {
    final index = products.indexWhere((product) => product.id == productId);
    final updated = _product(
      id: productId,
      name: input.trimmedName,
      barcode: input.normalizedBarcode,
      isActive: input.isActive,
      purchasePriceMinor: input.purchasePriceMinor ?? 0,
      sellingPriceMinor: input.sellingPriceMinor,
      quantity: input.quantity,
    );
    products[index] = updated;
    return updated;
  }
}
